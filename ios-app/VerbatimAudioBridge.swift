import Foundation
import UIKit
import AVFoundation

private enum BridgeConfig {
    static let keyTranslateLanguage = "kb_translate_language"
    static let appGroup = "group.5c5429a7b5380beb.1"
    static let workerURL = "https://spokenly-gemini-search.nglucas810.workers.dev/v1/dictate"

    static let keyToken = "session_token"
    static let keyDeviceId = "device_id"
    static let keyManualTerms = "manual_terms_json"
    static let keyIsDark = "is_dark"
    static let keyTrailingSpace = "trailing_space_enabled"
    static let keyHapticsEnabled = "kb_haptics_enabled"

    static let keyMicWarm = "mic_session_warm"
    static let keyHeartbeat = "mic_session_heartbeat"
    static let keyState = "dictate_state"
    static let keyStartedAt = "dictate_started_at"
    static let keyLevel = "dictate_level"
    static let keyResult = "dictate_result"
    static let keyError = "dictate_error"
    static let keyWakeRequested = "wake_requested"
    static let keyReturnAppName = "return_app_name"
    static let keyReturnAppURL = "return_app_url"

    static let notifyStart = "app.tryverbatim.mobile.dictate.start" as CFString
    static let notifyStop = "app.tryverbatim.mobile.dictate.stop" as CFString
    static let notifyCancel = "app.tryverbatim.mobile.dictate.cancel" as CFString
    static let notifyUpdated = "app.tryverbatim.mobile.dictate.updated" as CFString

    static let idleTimeoutSec: TimeInterval = 600 // 10 minutes
    static let maxDurationSec: TimeInterval = 300 // 5 minutes
}

// MARK: - Verbatim Mark for Full-Screen Overlay

private final class OverlayMarkView: UIView {
    var tint: UIColor = .white { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let sx = rect.width / 38.0
        let sy = rect.height / 34.0
        ctx.saveGState()
        ctx.scaleBy(x: sx, y: sy)
        ctx.translateBy(x: -13.0, y: -15.0)
        ctx.setFillColor(tint.cgColor)

        let left = UIBezierPath()
        left.move(to: CGPoint(x: 27.5, y: 15.0))
        left.addCurve(to: CGPoint(x: 13.0, y: 29.2), controlPoint1: CGPoint(x: 18.5, y: 15.0), controlPoint2: CGPoint(x: 13.0, y: 20.5))
        left.addCurve(to: CGPoint(x: 21.7, y: 38.8), controlPoint1: CGPoint(x: 13.0, y: 35.3), controlPoint2: CGPoint(x: 17.0, y: 38.8))
        left.addCurve(to: CGPoint(x: 28.8, y: 31.5), controlPoint1: CGPoint(x: 25.9, y: 38.8), controlPoint2: CGPoint(x: 28.8, y: 35.7))
        left.addCurve(to: CGPoint(x: 22.0, y: 24.5), controlPoint1: CGPoint(x: 28.8, y: 27.3), controlPoint2: CGPoint(x: 25.9, y: 24.5))
        left.addCurve(to: CGPoint(x: 18.8, y: 25.2), controlPoint1: CGPoint(x: 20.7, y: 24.5), controlPoint2: CGPoint(x: 19.6, y: 24.8))
        left.addCurve(to: CGPoint(x: 27.5, y: 19.6), controlPoint1: CGPoint(x: 19.6, y: 21.7), controlPoint2: CGPoint(x: 22.3, y: 19.6))
        left.close()
        ctx.addPath(left.cgPath)
        ctx.fillPath()

        let right = UIBezierPath()
        right.move(to: CGPoint(x: 36.5, y: 49.0))
        right.addCurve(to: CGPoint(x: 51.0, y: 34.8), controlPoint1: CGPoint(x: 45.5, y: 49.0), controlPoint2: CGPoint(x: 51.0, y: 43.5))
        right.addCurve(to: CGPoint(x: 42.3, y: 25.2), controlPoint1: CGPoint(x: 51.0, y: 28.7), controlPoint2: CGPoint(x: 47.0, y: 25.2))
        right.addCurve(to: CGPoint(x: 35.2, y: 32.5), controlPoint1: CGPoint(x: 38.1, y: 25.2), controlPoint2: CGPoint(x: 35.2, y: 28.3))
        right.addCurve(to: CGPoint(x: 42.0, y: 39.5), controlPoint1: CGPoint(x: 35.2, y: 36.7), controlPoint2: CGPoint(x: 38.1, y: 39.5))
        right.addCurve(to: CGPoint(x: 45.2, y: 38.8), controlPoint1: CGPoint(x: 43.3, y: 39.5), controlPoint2: CGPoint(x: 44.4, y: 39.2))
        right.addCurve(to: CGPoint(x: 36.5, y: 44.4), controlPoint1: CGPoint(x: 44.4, y: 42.3), controlPoint2: CGPoint(x: 41.7, y: 44.4))
        right.close()
        ctx.addPath(right.cgPath)
        ctx.fillPath()

        ctx.restoreGState()
    }
}

// MARK: - Persistent Background Audio Engine (AVAudioEngine)

@objc final class VerbatimAudioBridge: NSObject {
    @objc static let shared = VerbatimAudioBridge()

    private let sharedDefaults = UserDefaults(suiteName: BridgeConfig.appGroup)
    private let engine = AVAudioEngine()
    private var converter: AVAudioConverter?
    private let targetFormat = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: 16000.0,
        channels: 1,
        interleaved: true
    )!

    private let bufferLock = NSLock()
    private var pcmData = Data()
    private var isCapturing = false
    private var engineRunning = false
    private var tapInstalled = false
    private var lastLevelPush: TimeInterval = 0

    private var heartbeatTimer: Timer?
    private var idleTimer: Timer?
    private var maxTimer: Timer?
    private var wakeOverlay: UIView?

    private override init() {
        super.init()
        registerObservers()
    }

    @objc func bootstrap() {
        if sharedDefaults?.bool(forKey: BridgeConfig.keyWakeRequested) == true {
            sharedDefaults?.set(false, forKey: BridgeConfig.keyWakeRequested)
            sharedDefaults?.synchronize()
            startWarmSessionOnly()
        }
    }

    private func registerObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWillTerminate),
            name: UIApplication.willTerminateNotification,
            object: nil
        )

        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let observer = Unmanaged.passUnretained(self).toOpaque()

        CFNotificationCenterAddObserver(center, observer, { _, obs, _, _, _ in
            guard let obs = obs else { return }
            let bridge = Unmanaged<VerbatimAudioBridge>.fromOpaque(obs).takeUnretainedValue()
            DispatchQueue.main.async { bridge.startCapturing() }
        }, BridgeConfig.notifyStart, nil, .deliverImmediately)

        CFNotificationCenterAddObserver(center, observer, { _, obs, _, _, _ in
            guard let obs = obs else { return }
            let bridge = Unmanaged<VerbatimAudioBridge>.fromOpaque(obs).takeUnretainedValue()
            DispatchQueue.main.async { bridge.stopAndTranscribe() }
        }, BridgeConfig.notifyStop, nil, .deliverImmediately)

        CFNotificationCenterAddObserver(center, observer, { _, obs, _, _, _ in
            guard let obs = obs else { return }
            let bridge = Unmanaged<VerbatimAudioBridge>.fromOpaque(obs).takeUnretainedValue()
            DispatchQueue.main.async { bridge.cancelCapturing() }
        }, BridgeConfig.notifyCancel, nil, .deliverImmediately)
    }

    @objc private func handleDidBecomeActive() {
        bootstrap()
    }

    @objc private func handleDidEnterBackground() {
        hideWakeOverlay()
    }

    @objc private func handleWillTerminate() {
        stopEngine()
        sharedDefaults?.set(false, forKey: BridgeConfig.keyMicWarm)
        sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
        sharedDefaults?.set(0, forKey: BridgeConfig.keyHeartbeat)
        sharedDefaults?.synchronize()
        notifyKeyboard()
    }

    private func notifyKeyboard() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(BridgeConfig.notifyUpdated),
            nil,
            nil,
            true
        )
    }

    // Start AVAudioEngine once in the foreground so background capture never fails with "Could not start mic"
    private func startEngineIfNeeded() -> Bool {
        if engineRunning && engine.isRunning {
            startHeartbeat()
            resetIdleTimer()
            return true
        }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetooth]
            )
            try session.setActive(true, options: [])

            let input = engine.inputNode
            let inputFormat = input.outputFormat(forBus: 0)
            guard inputFormat.sampleRate > 0 && inputFormat.channelCount > 0 else {
                sharedDefaults?.set("Mic input unavailable", forKey: BridgeConfig.keyError)
                sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
                sharedDefaults?.synchronize()
                notifyKeyboard()
                return false
            }

            if tapInstalled {
                input.removeTap(onBus: 0)
                tapInstalled = false
            }
            converter = AVAudioConverter(from: inputFormat, to: targetFormat)

            input.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
                self?.processIncomingBuffer(buffer)
            }
            tapInstalled = true

            engine.prepare()
            try engine.start()
            engineRunning = true
            startHeartbeat()
            resetIdleTimer()
            return true
        } catch {
            sharedDefaults?.set("Mic start error: \(error.localizedDescription)", forKey: BridgeConfig.keyError)
            sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
            sharedDefaults?.synchronize()
            notifyKeyboard()
            return false
        }
    }

    private func stopEngine() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        idleTimer?.invalidate()
        idleTimer = nil
        maxTimer?.invalidate()
        maxTimer = nil

        bufferLock.lock()
        isCapturing = false
        pcmData.removeAll(keepingCapacity: false)
        bufferLock.unlock()

        if tapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        if engine.isRunning {
            engine.stop()
        }
        engineRunning = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func processIncomingBuffer(_ buffer: AVAudioPCMBuffer) {
        bufferLock.lock()
        let capturing = isCapturing
        bufferLock.unlock()
        guard capturing, let converter = converter else { return }

        let ratio = targetFormat.sampleRate / max(buffer.format.sampleRate, 1.0)
        let outFrames = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outFrames) else { return }

        var error: NSError?
        var provided = false
        let status = converter.convert(to: outBuffer, error: &error) { _, outStatus in
            if provided {
                outStatus.pointee = .noDataNow
                return nil
            }
            provided = true
            outStatus.pointee = .haveData
            return buffer
        }

        guard status != .error, error == nil, let channelData = outBuffer.int16ChannelData else { return }
        let frameCount = Int(outBuffer.frameLength)
        guard frameCount > 0 else { return }
        let samples = channelData[0]

        // Compute normalized RMS level for the keyboard's live waveform
        var sumSq: Float = 0
        for i in 0..<frameCount {
            let s = Float(samples[i]) / 32768.0
            sumSq += s * s
        }
        let rms = sqrt(sumSq / Float(frameCount))
        let level = max(0.0, min(1.0, (rms - 0.01) * 8.0))

        let byteCount = frameCount * MemoryLayout<Int16>.size
        bufferLock.lock()
        if isCapturing {
            pcmData.append(Data(bytes: samples, count: byteCount))
        }
        bufferLock.unlock()

        let now = Date().timeIntervalSince1970
        if now - lastLevelPush >= 0.075 {
            lastLevelPush = now
            sharedDefaults?.set(level, forKey: BridgeConfig.keyLevel)
        }
    }

    private func makeWavData(from pcm: Data) -> Data {
        let sampleRate: UInt32 = 16000
        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate: UInt32 = sampleRate * UInt32(channels) * UInt32(bitsPerSample / 8)
        let blockAlign: UInt16 = channels * (bitsPerSample / 8)
        let dataSize = UInt32(pcm.count)
        let riffSize = UInt32(36) + dataSize

        var wav = Data(capacity: 44 + pcm.count)
        wav.append(contentsOf: "RIFF".utf8)
        wav.append(contentsOf: withUnsafeBytes(of: riffSize.littleEndian) { Array($0) })
        wav.append(contentsOf: "WAVE".utf8)
        wav.append(contentsOf: "fmt ".utf8)
        wav.append(contentsOf: withUnsafeBytes(of: UInt32(16).littleEndian) { Array($0) })
        wav.append(contentsOf: withUnsafeBytes(of: UInt16(1).littleEndian) { Array($0) })
        wav.append(contentsOf: withUnsafeBytes(of: channels.littleEndian) { Array($0) })
        wav.append(contentsOf: withUnsafeBytes(of: sampleRate.littleEndian) { Array($0) })
        wav.append(contentsOf: withUnsafeBytes(of: byteRate.littleEndian) { Array($0) })
        wav.append(contentsOf: withUnsafeBytes(of: blockAlign.littleEndian) { Array($0) })
        wav.append(contentsOf: withUnsafeBytes(of: bitsPerSample.littleEndian) { Array($0) })
        wav.append(contentsOf: "data".utf8)
        wav.append(contentsOf: withUnsafeBytes(of: dataSize.littleEndian) { Array($0) })
        wav.append(pcm)
        return wav
    }

    private func startHeartbeat() {
        heartbeatTimer?.invalidate()
        let writeBeat = { [weak self] in
            guard let self = self, self.engineRunning, self.engine.isRunning else { return }
            self.sharedDefaults?.set(true, forKey: BridgeConfig.keyMicWarm)
            self.sharedDefaults?.set(Date().timeIntervalSince1970, forKey: BridgeConfig.keyHeartbeat)
            self.sharedDefaults?.synchronize()
        }
        writeBeat()
        heartbeatTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            writeBeat()
        }
    }

    private func resetIdleTimer() {
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: BridgeConfig.idleTimeoutSec, repeats: false) { [weak self] _ in
            self?.endWarmSession()
        }
    }

    private func endWarmSession() {
        bufferLock.lock()
        let capturing = isCapturing
        bufferLock.unlock()
        guard !capturing else { return }
        stopEngine()
        sharedDefaults?.set(false, forKey: BridgeConfig.keyMicWarm)
        sharedDefaults?.set(0, forKey: BridgeConfig.keyHeartbeat)
        sharedDefaults?.synchronize()
        notifyKeyboard()
    }

    // MARK: - Full-Screen Wake-Up Overlay

    private func showWakeOverlay() {
        DispatchQueue.main.async {
            self.wakeOverlay?.removeFromSuperview()
            guard let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
                  let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first else {
                return
            }

            let dark = window.traitCollection.userInterfaceStyle == .dark
            let bg = dark ? UIColor(white: 0.04, alpha: 1.0) : UIColor(white: 0.98, alpha: 1.0)
            let fg = dark ? UIColor.white : UIColor(white: 0.07, alpha: 1.0)
            let muted = dark ? UIColor(white: 0.65, alpha: 1.0) : UIColor(white: 0.42, alpha: 1.0)
            let pillBg = dark ? UIColor(white: 0.14, alpha: 1.0) : UIColor(white: 0.92, alpha: 1.0)

            let overlay = UIView(frame: window.bounds)
            overlay.backgroundColor = bg
            overlay.alpha = 0
            overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]

            let mark = OverlayMarkView()
            mark.tint = fg
            mark.translatesAutoresizingMaskIntoConstraints = false

            let badge = UIView()
            badge.backgroundColor = UIColor.systemGreen.withAlphaComponent(0.14)
            badge.layer.cornerRadius = 14
            badge.layer.borderWidth = 1
            badge.layer.borderColor = UIColor.systemGreen.withAlphaComponent(0.32).cgColor
            badge.translatesAutoresizingMaskIntoConstraints = false

            let dot = UIView()
            dot.backgroundColor = .systemGreen
            dot.layer.cornerRadius = 4
            dot.translatesAutoresizingMaskIntoConstraints = false

            let badgeText = UILabel()
            badgeText.text = "Microphone Ready"
            badgeText.textColor = .systemGreen
            badgeText.font = .systemFont(ofSize: 13, weight: .semibold)
            badgeText.translatesAutoresizingMaskIntoConstraints = false

            badge.addSubview(dot)
            badge.addSubview(badgeText)

            let returnAppName = (self.sharedDefaults?.string(forKey: BridgeConfig.keyReturnAppName) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let returnAppURLStr = (self.sharedDefaults?.string(forKey: BridgeConfig.keyReturnAppURL) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            self.sharedDefaults?.removeObject(forKey: BridgeConfig.keyReturnAppName)
            self.sharedDefaults?.removeObject(forKey: BridgeConfig.keyReturnAppURL)
            self.sharedDefaults?.synchronize()
            let returnURL = (!returnAppURLStr.isEmpty) ? URL(string: returnAppURLStr) : nil

            let title = UILabel()
            if let _ = returnURL, !returnAppName.isEmpty {
                title.text = "Returning to \(returnAppName)\u{2026}"
            } else {
                title.text = "Switch back to your app"
            }
            title.textColor = fg
            title.font = .systemFont(ofSize: 26, weight: .bold)
            title.textAlignment = .center
            title.translatesAutoresizingMaskIntoConstraints = false

            let subtitle = UILabel()
            if let _ = returnURL, !returnAppName.isEmpty {
                subtitle.text = "Your mic is active for the next 10 minutes.\nTaking you back automatically so you can dictate right from the keyboard."
            } else {
                subtitle.text = "Your mic is active for the next 10 minutes.\n\nSwipe back on the bottom bar (or tap \u{2039} if shown) to dictate straight from the Verbatim keyboard."
            }
            subtitle.textColor = muted
            subtitle.font = .systemFont(ofSize: 15, weight: .regular)
            subtitle.textAlignment = .center
            subtitle.numberOfLines = 0
            subtitle.translatesAutoresizingMaskIntoConstraints = false

            let dismissBtn = UIButton(type: .system)
            dismissBtn.setTitle("Stay in Verbatim", for: .normal)
            dismissBtn.setTitleColor(fg, for: .normal)
            dismissBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
            dismissBtn.backgroundColor = pillBg
            dismissBtn.layer.cornerRadius = 14
            dismissBtn.contentEdgeInsets = UIEdgeInsets(top: 14, left: 26, bottom: 14, right: 26)
            dismissBtn.addTarget(self, action: #selector(self.hideWakeOverlay), for: .touchUpInside)
            dismissBtn.translatesAutoresizingMaskIntoConstraints = false

            let centerStack = UIStackView(arrangedSubviews: [mark, badge, title, subtitle])
            centerStack.axis = .vertical
            centerStack.alignment = .center
            centerStack.spacing = 18
            centerStack.setCustomSpacing(24, after: mark)
            centerStack.setCustomSpacing(10, after: title)
            centerStack.translatesAutoresizingMaskIntoConstraints = false

            overlay.addSubview(centerStack)
            overlay.addSubview(dismissBtn)
            window.addSubview(overlay)

            NSLayoutConstraint.activate([
                mark.widthAnchor.constraint(equalToConstant: 48),
                mark.heightAnchor.constraint(equalToConstant: 43),

                dot.leadingAnchor.constraint(equalTo: badge.leadingAnchor, constant: 12),
                dot.centerYAnchor.constraint(equalTo: badge.centerYAnchor),
                dot.widthAnchor.constraint(equalToConstant: 8),
                dot.heightAnchor.constraint(equalToConstant: 8),

                badgeText.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 7),
                badgeText.trailingAnchor.constraint(equalTo: badge.trailingAnchor, constant: -12),
                badgeText.topAnchor.constraint(equalTo: badge.topAnchor, constant: 7),
                badgeText.bottomAnchor.constraint(equalTo: badge.bottomAnchor, constant: -7),

                centerStack.centerYAnchor.constraint(equalTo: overlay.centerYAnchor, constant: -24),
                centerStack.leadingAnchor.constraint(equalTo: overlay.leadingAnchor, constant: 32),
                centerStack.trailingAnchor.constraint(equalTo: overlay.trailingAnchor, constant: -32),

                dismissBtn.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
                dismissBtn.bottomAnchor.constraint(equalTo: overlay.safeAreaLayoutGuide.bottomAnchor, constant: -28),
            ])

            self.wakeOverlay = overlay
            UIView.animate(withDuration: 0.2) {
                overlay.alpha = 1
            }

            if let returnURL = returnURL {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self, weak overlay] in
                    guard let overlay = overlay, self?.wakeOverlay === overlay else { return }
                    UIApplication.shared.open(returnURL, options: [:], completionHandler: nil)
                }
            }
        }
    }

    @objc private func hideWakeOverlay() {
        guard let overlay = wakeOverlay else { return }
        wakeOverlay = nil
        UIView.animate(withDuration: 0.2, animations: {
            overlay.alpha = 0
        }) { _ in
            overlay.removeFromSuperview()
        }
    }

    // MARK: - Capture Lifecycle

    func startWarmSessionOnly() {
        AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if !granted {
                    self.sharedDefaults?.set("Allow microphone access", forKey: BridgeConfig.keyError)
                    self.sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
                    self.sharedDefaults?.synchronize()
                    self.notifyKeyboard()
                    return
                }
                if self.startEngineIfNeeded() {
                    self.sharedDefaults?.removeObject(forKey: BridgeConfig.keyError)
                    self.sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
                    self.sharedDefaults?.synchronize()
                    self.notifyKeyboard()
                    self.showWakeOverlay()
                }
            }
        }
    }

    func startCapturing() {
        if !engineRunning || !engine.isRunning {
            guard startEngineIfNeeded() else { return }
        }
        resetIdleTimer()

        bufferLock.lock()
        pcmData.removeAll(keepingCapacity: true)
        isCapturing = true
        bufferLock.unlock()

        sharedDefaults?.removeObject(forKey: BridgeConfig.keyError)
        sharedDefaults?.set("listening", forKey: BridgeConfig.keyState)
        sharedDefaults?.set(Date().timeIntervalSince1970, forKey: BridgeConfig.keyStartedAt)
        sharedDefaults?.set(0, forKey: BridgeConfig.keyLevel)
        sharedDefaults?.synchronize()
        notifyKeyboard()

        maxTimer?.invalidate()
        maxTimer = Timer.scheduledTimer(withTimeInterval: BridgeConfig.maxDurationSec, repeats: false) { [weak self] _ in
            self?.stopAndTranscribe()
        }
    }

    func cancelCapturing() {
        maxTimer?.invalidate()
        maxTimer = nil

        bufferLock.lock()
        isCapturing = false
        pcmData.removeAll(keepingCapacity: false)
        bufferLock.unlock()

        sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
        sharedDefaults?.set(0, forKey: BridgeConfig.keyLevel)
        sharedDefaults?.synchronize()
        notifyKeyboard()
        resetIdleTimer()
    }

    func stopAndTranscribe() {
        maxTimer?.invalidate()
        maxTimer = nil

        bufferLock.lock()
        let wasCapturing = isCapturing
        isCapturing = false
        let captured = pcmData
        pcmData.removeAll(keepingCapacity: false)
        bufferLock.unlock()

        guard wasCapturing else { return }
        resetIdleTimer()

        sharedDefaults?.set("transcribing", forKey: BridgeConfig.keyState)
        sharedDefaults?.set(0, forKey: BridgeConfig.keyLevel)
        sharedDefaults?.synchronize()
        notifyKeyboard()

        // 16kHz 16-bit mono = 32,000 bytes/sec -> require at least ~0.2s of audio
        guard captured.count >= 6400 else {
            sharedDefaults?.set("Too short — try speaking longer", forKey: BridgeConfig.keyError)
            sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
            sharedDefaults?.synchronize()
            notifyKeyboard()
            return
        }

        let token = (sharedDefaults?.string(forKey: BridgeConfig.keyToken) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let deviceId = (sharedDefaults?.string(forKey: BridgeConfig.keyDeviceId) ?? "ios-device").trimmingCharacters(in: .whitespacesAndNewlines)
        let manualTerms = sharedDefaults?.string(forKey: BridgeConfig.keyManualTerms) ?? "[]"

        guard !token.isEmpty else {
            sharedDefaults?.set("Sign in to dictate", forKey: BridgeConfig.keyError)
            sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
            sharedDefaults?.synchronize()
            notifyKeyboard()
            return
        }

        let wavData = makeWavData(from: captured)
        uploadAudio(data: wavData, token: token, deviceId: deviceId, manualTerms: manualTerms)
    }

    private func extractErrorMessage(from data: Data?, status: Int) -> String {
        if let data = data,
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let errObj = json["error"] as? [String: Any], let msg = errObj["message"] as? String, !msg.isEmpty {
                return String(msg.prefix(64))
            }
            if let errStr = json["error"] as? String, !errStr.isEmpty {
                return String(errStr.prefix(64))
            }
            if let msg = json["message"] as? String, !msg.isEmpty {
                return String(msg.prefix(64))
            }
        }
        return "Server error (\(status))"
    }

    private func uploadAudio(data: Data, token: String, deviceId: String, manualTerms: String) {
        guard let url = URL(string: BridgeConfig.workerURL) else { return }
        let boundary = "VerbatimBoundary-\(UUID().uuidString)"
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 45
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue(deviceId, forHTTPHeaderField: "X-Verbatim-Device-Id")

        var body = Data()
        func append(_ s: String) { body.append(s.data(using: .utf8)!) }
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"file\"; filename=\"dictation.wav\"\r\n")
        append("Content-Type: audio/wav\r\n\r\n")
        body.append(data)
        append("\r\n--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"manual_terms\"\r\n\r\n")
        append(manualTerms)
        append("\r\n--\(boundary)--\r\n")
        req.httpBody = body

        URLSession.shared.dataTask(with: req) { [weak self] respData, resp, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let err = err {
                    self.sharedDefaults?.set("Network: \(err.localizedDescription)", forKey: BridgeConfig.keyError)
                    self.sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
                    self.sharedDefaults?.synchronize()
                    self.notifyKeyboard()
                    return
                }
                guard let http = resp as? HTTPURLResponse else {
                    self.sharedDefaults?.set("No server response", forKey: BridgeConfig.keyError)
                    self.sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
                    self.sharedDefaults?.synchronize()
                    self.notifyKeyboard()
                    return
                }
                guard (200..<300).contains(http.statusCode) else {
                    let msg = self.extractErrorMessage(from: respData, status: http.statusCode)
                    self.sharedDefaults?.set(msg, forKey: BridgeConfig.keyError)
                    self.sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
                    self.sharedDefaults?.synchronize()
                    self.notifyKeyboard()
                    return
                }
                guard let respData = respData,
                      let json = try? JSONSerialization.jsonObject(with: respData) as? [String: Any],
                      let text = (json["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) else {
                    self.sharedDefaults?.set("Bad server response (\(http.statusCode))", forKey: BridgeConfig.keyError)
                    self.sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
                    self.sharedDefaults?.synchronize()
                    self.notifyKeyboard()
                    return
                }
                if text.isEmpty {
                    self.sharedDefaults?.set("Nothing heard", forKey: BridgeConfig.keyError)
                } else {
                    self.sharedDefaults?.set(text, forKey: BridgeConfig.keyResult)
                    let durationSec = max(1.0, Double(data.count) / 32000.0)
                    let verifiedTerms = (json["verified_terms"] as? [String]) ?? []
                    self.syncKeyboardDictationToCloud(
                        text: text,
                        verifiedTerms: verifiedTerms,
                        durationSec: durationSec,
                        token: token,
                        deviceId: deviceId
                    )
                }
                self.sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
                self.sharedDefaults?.synchronize()
                self.notifyKeyboard()
            }
        }.resume()
    }

    private func syncKeyboardDictationToCloud(text: String, verifiedTerms: [String], durationSec: Double, token: String, deviceId: String) {
        let words = text.split { $0.isWhitespace || $0.isNewline }.count
        guard words > 0 else { return }
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        df.timeZone = TimeZone(secondsFromGMT: 0)
        let day = df.string(from: Date())
        let displayName = UIDevice.current.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let safeName = displayName.isEmpty ? "iPhone" : displayName

        let iso = ISO8601DateFormatter()
        let createdAt = iso.string(from: Date())

        // 1. Update daily + device stats (/v1/sync/stats)
        if let statsURL = URL(string: "https://spokenly-gemini-search.nglucas810.workers.dev/v1/sync/stats") {
            var req = URLRequest(url: statsURL)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue(deviceId, forHTTPHeaderField: "X-Verbatim-Device-Id")
            let payload: [String: Any] = [
                "mode": "increment",
                "day": day,
                "words": words,
                "runs": 1,
                "speech_seconds": durationSec,
                "device_id": deviceId,
                "device_type": "Phone",
                "display_name": safeName,
            ]
            req.httpBody = try? JSONSerialization.data(withJSONObject: payload)
            URLSession.shared.dataTask(with: req).resume()
        }

        // 2. Append to cloud history (/v1/sync/history)
        if let histURL = URL(string: "https://spokenly-gemini-search.nglucas810.workers.dev/v1/sync/history") {
            var req = URLRequest(url: histURL)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue(deviceId, forHTTPHeaderField: "X-Verbatim-Device-Id")
            let entry: [String: Any] = [
                "id": "ios-\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(6))",
                "text": text,
                "verified_terms": verifiedTerms,
                "duration_sec": durationSec,
                "device_id": deviceId,
                "device_name": safeName,
                "device_type": "Phone",
                "created_at": createdAt,
            ]
            let payload: [String: Any] = [
                "action": "upsert",
                "entries": [entry],
            ]
            req.httpBody = try? JSONSerialization.data(withJSONObject: payload)
            URLSession.shared.dataTask(with: req).resume()
        }
    }

    @objc func syncState(token: String, deviceId: String, manualTermsJson: String, isDark: Bool, trailingSpace: Bool, hapticsEnabled: Bool, translateLanguage: String) {
        if !token.isEmpty {
            sharedDefaults?.set(token, forKey: BridgeConfig.keyToken)
        }
        sharedDefaults?.set(deviceId, forKey: BridgeConfig.keyDeviceId)
        sharedDefaults?.set(manualTermsJson, forKey: BridgeConfig.keyManualTerms)
        sharedDefaults?.set(isDark, forKey: BridgeConfig.keyIsDark)
        sharedDefaults?.set(trailingSpace, forKey: BridgeConfig.keyTrailingSpace)
        sharedDefaults?.set(hapticsEnabled, forKey: BridgeConfig.keyHapticsEnabled)
        sharedDefaults?.set(translateLanguage, forKey: BridgeConfig.keyTranslateLanguage)
        sharedDefaults?.synchronize()
    }

    @objc func savedToken() -> String {
        return (sharedDefaults?.string(forKey: BridgeConfig.keyToken) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @objc func clearToken() {
        sharedDefaults?.removeObject(forKey: BridgeConfig.keyToken)
        sharedDefaults?.synchronize()
    }

    @objc func openSettings() {
        DispatchQueue.main.async {
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }
}

// MARK: - C Bridges for Rust (src-tauri/src/lib.rs)

@_cdecl("verbatim_ios_sync_state")
public func verbatim_ios_sync_state(
    _ tokenPtr: UnsafePointer<CChar>?,
    _ deviceIdPtr: UnsafePointer<CChar>?,
    _ manualTermsPtr: UnsafePointer<CChar>?,
    _ isDark: Bool,
    _ trailingSpace: Bool,
    _ hapticsEnabled: Bool,
    _ translateLanguagePtr: UnsafePointer<CChar>?
) {
    let token = tokenPtr.map { String(cString: $0) } ?? ""
    let deviceId = deviceIdPtr.map { String(cString: $0) } ?? ""
    let manualTerms = manualTermsPtr.map { String(cString: $0) } ?? "[]"
    VerbatimAudioBridge.shared.syncState(
        token: token,
        deviceId: deviceId,
        manualTermsJson: manualTerms,
        isDark: isDark,
        trailingSpace: trailingSpace,
        hapticsEnabled: hapticsEnabled,
        translateLanguage: translateLanguagePtr.map { String(cString: $0) } ?? ""
    )
}

@_cdecl("verbatim_ios_get_token")
public func verbatim_ios_get_token() -> UnsafeMutablePointer<CChar>? {
    let tok = VerbatimAudioBridge.shared.savedToken()
    return strdup(tok)
}

@_cdecl("verbatim_ios_free_string")
public func verbatim_ios_free_string(_ ptr: UnsafeMutablePointer<CChar>?) {
    if let ptr = ptr {
        free(ptr)
    }
}

@_cdecl("verbatim_ios_clear_token")
public func verbatim_ios_clear_token() {
    VerbatimAudioBridge.shared.clearToken()
}

@_cdecl("verbatim_ios_open_settings")
public func verbatim_ios_open_settings() {
    VerbatimAudioBridge.shared.openSettings()
}

@_cdecl("verbatim_ios_start_mic_session")
public func verbatim_ios_start_mic_session() {
    DispatchQueue.main.async {
        VerbatimAudioBridge.shared.startWarmSessionOnly()
    }
}
