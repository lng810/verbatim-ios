import UIKit
import WebKit

/// Captures microphone audio directly inside the keyboard extension by running
/// `getUserMedia` in a tiny invisible `WKWebView`. WebKit performs media capture
/// in its own WebContent/GPU processes, avoiding the keyboard-process audio limits
/// that kill `AVAudioEngine` and removing the need to switch back to the main app.
///
/// Adapted from stephancill/ios-keyboard-dictation (MIT).
/// Emits 16 kHz mono Int16 PCM chunks plus RMS level through `onAudio`.
final class WebAudioCapture: NSObject {
    static let sampleRate: Double = 16_000

    var onReady: (() -> Void)?
    var onStarted: (() -> Void)?
    var onAudio: ((Data, Float) -> Void)?
    var onEnded: ((String) -> Void)?

    private(set) var isReady = false
    private(set) var isCapturing = false
    private let webView: WKWebView
    private var heartbeat: Timer?
    private var didAttach = false

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.websiteDataStore = .nonPersistent()
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 1, height: 1), configuration: configuration)
        super.init()
        configuration.userContentController.add(WeakCaptureMessageHandler(self), name: "capture")
        webView.uiDelegate = self
        webView.navigationDelegate = self
        webView.alpha = 0.01
        webView.isUserInteractionEnabled = false
        webView.accessibilityElementsHidden = true
    }

    /// The web view must stay inside the keyboard's window hierarchy so WebKit doesn't throttle it.
    func attach(to view: UIView) {
        guard !didAttach else { return }
        didAttach = true
        view.addSubview(webView)
        view.sendSubviewToBack(webView)
        // https base URL provides a secure context, which getUserMedia requires.
        webView.loadHTMLString(Self.page, baseURL: URL(string: "https://keyboard-dictation.invalid/"))
    }

    func start() {
        guard isReady, !isCapturing else { return }
        isCapturing = true
        heartbeat = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            DispatchQueue.main.async { [weak self] in
                self?.webView.evaluateJavaScript("captureHeartbeat()")
            }
        }
        webView.evaluateJavaScript("startCapture(); 0") { [weak self] _, error in
            if let error {
                DispatchQueue.main.async { [weak self] in
                    self?.finish(reason: "failed: \(error.localizedDescription)")
                }
            }
        }
    }

    func stop() {
        guard isCapturing else { return }
        webView.evaluateJavaScript("stopCapture(); 0")
        finish(reason: "stopped")
    }

    func tearDown() {
        stop()
        webView.stopLoading()
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "capture")
        webView.removeFromSuperview()
    }

    private func finish(reason: String) {
        heartbeat?.invalidate()
        heartbeat = nil
        guard isCapturing else { return }
        isCapturing = false
        onEnded?(reason)
    }

    fileprivate func handle(_ body: Any) {
        guard let message = body as? [String: Any], let type = message["type"] as? String else { return }
        switch type {
        case "ready":
            isReady = true
            onReady?()
        case "started":
            onStarted?()
        case "audio":
            guard isCapturing,
                  let base64 = message["data"] as? String,
                  let data = Data(base64Encoded: base64) else { return }
            let rms = (message["rms"] as? NSNumber)?.floatValue ?? 0
            onAudio?(data, rms)
        case "interrupted", "failed":
            let detail = message["reason"] as? String ?? "unknown"
            finish(reason: "\(type): \(detail)")
        default:
            break
        }
    }

    private static let page = """
    <!doctype html><html><body><script>
    const targetRate = \(Int(sampleRate));
    const post = message => window.webkit.messageHandlers.capture.postMessage(message);
    const encode = samples => {
      const bytes = new Uint8Array(samples.buffer, 0, samples.length * 2);
      let binary = '';
      for (let i = 0; i < bytes.length; i += 0x8000) {
        binary += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
      }
      return btoa(binary);
    };
    let lastHeartbeat = performance.now();
    window.captureHeartbeat = () => { lastHeartbeat = performance.now(); };
    let stopCapture = () => {};
    window.stopCapture = () => stopCapture();
    window.startCapture = async () => {
      let stopping = false, stream, context, source, processor, sink, watchdog;
      const audioSession = navigator.audioSession;
      const previousType = audioSession?.type ?? 'auto';
      const cleanup = () => {
        if (stopping) return;
        stopping = true;
        clearInterval(watchdog);
        if (processor) { processor.onaudioprocess = null; processor.disconnect(); }
        source?.disconnect();
        sink?.disconnect();
        stream?.getTracks().forEach(track => track.stop());
        context?.close().catch(() => {});
        try { if (audioSession) audioSession.type = previousType; } catch (_) {}
      };
      const interrupted = reason => {
        if (!stopping) { cleanup(); post({ type: 'interrupted', reason }); }
      };
      stopCapture = cleanup;
      try {
        try { if (audioSession) audioSession.type = 'play-and-record'; } catch (_) {}
        stream = await navigator.mediaDevices.getUserMedia({
          audio: {
            echoCancellation: false,
            noiseSuppression: false,
            autoGainControl: true,
            channelCount: 1,
          },
        });
        if (stopping) { stream.getTracks().forEach(track => track.stop()); return; }
        const track = stream.getAudioTracks()[0];
        track.onended = () => interrupted('track-ended');
        context = new AudioContext({ latencyHint: 'interactive' });
        await context.resume();
        processor = context.createScriptProcessor(1024, 1, 1);
        sink = context.createGain();
        sink.gain.value = 0;
        processor.connect(sink);
        sink.connect(context.destination);
        source = context.createMediaStreamSource(stream);
        source.connect(processor);
        context.onstatechange = () => {
          if (context.state !== 'running') interrupted('context-' + context.state);
        };
        if (audioSession) {
          audioSession.onstatechange = () => {
            if (audioSession.state === 'interrupted') interrupted('audio-session-interrupted');
          };
        }
        lastHeartbeat = performance.now();
        watchdog = setInterval(() => {
          if (performance.now() - lastHeartbeat > 3000) interrupted('native-heartbeat-expired');
        }, 500);
        const step = context.sampleRate / targetRate;
        // 2nd-order Butterworth low-pass anti-aliasing filter (0.45 * targetRate = 7.2 kHz)
        // so sharp consonants (s/sh/t/th/k) do not alias back onto speech when downsampling.
        const useLowPass = context.sampleRate > targetRate;
        const fc = targetRate * 0.45;
        const w0 = 2 * Math.PI * fc / context.sampleRate;
        const cosW0 = Math.cos(w0);
        const alpha = Math.sin(w0) / Math.SQRT2;
        const a0 = 1 + alpha;
        const b0 = ((1 - cosW0) * 0.5) / a0;
        const b1 = (1 - cosW0) / a0;
        const b2 = b0;
        const a1 = (-2 * cosW0) / a0;
        const a2 = (1 - alpha) / a0;
        let lpZ1 = 0, lpZ2 = 0;
        let position = 0, sentStarted = false, prevSample = 0;
        processor.onaudioprocess = event => {
          if (!sentStarted) {
            sentStarted = true;
            post({ type: 'started', sampleRate: context.sampleRate });
          }
          const input = event.inputBuffer.getChannelData(0);
          const output = new Int16Array(Math.ceil(input.length / step) + 2);
          let written = 0, energy = 0;
          for (let i = 0; i < input.length; i++) {
            const raw = input[i];
            energy += raw * raw;
            let sample = raw;
            if (useLowPass) {
              sample = b0 * raw + lpZ1;
              lpZ1 = b1 * raw - a1 * sample + lpZ2;
              lpZ2 = b2 * raw - a2 * sample;
            }
            while (position < 1 && written < output.length) {
              const interp = prevSample + (sample - prevSample) * position;
              output[written++] = Math.max(-1, Math.min(1, interp)) * 32767;
              position += step;
            }
            position -= 1;
            prevSample = sample;
          }
          if (written > 0) {
            post({
              type: 'audio',
              data: encode(output.subarray(0, written)),
              rms: Math.sqrt(energy / input.length),
            });
          }
        };
      } catch (error) {
        if (stopping) return;
        cleanup();
        post({ type: 'failed', reason: (error?.name || 'Error') + ': ' + (error?.message || String(error)) });
      }
    };
    post({ type: 'ready' });
    </script></body></html>
    """
}

extension WebAudioCapture: WKUIDelegate, WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        decisionHandler(type == .microphone ? .grant : .deny)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        isReady = false
        finish(reason: "web content process terminated")
        webView.loadHTMLString(Self.page, baseURL: URL(string: "https://keyboard-dictation.invalid/"))
    }
}

private final class WeakCaptureMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WebAudioCapture?
    init(_ target: WebAudioCapture) { self.target = target }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        let body = message.body
        DispatchQueue.main.async { [weak self] in
            self?.target?.handle(body)
        }
    }
}
