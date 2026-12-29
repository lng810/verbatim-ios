import Foundation
import UIKit
import AVFoundation

private enum BridgeConfig {
    static let appGroup = "group.5c5429a7b5380beb.1"
    static let workerURL = "https://spokenly-gemini-search.nglucas810.workers.dev/v1/dictate"

    static let keyToken = "session_token"
    static let keyDeviceId = "device_id"
    static let keyManualTerms = "manual_terms_json"
    static let keyIsDark = "is_dark"
    static let keyTrailingSpace = "trailing_space_enabled"

    static let keyMicWarm = "mic_session_warm"
    static let keyHeartbeat = "mic_session_heartbeat"
    static let keyState = "dictate_state"
    static let keyStartedAt = "dictate_started_at"
    static let keyLevel = "dictate_level"
    static let keyResult = "dictate_result"
    static let keyError = "dictate_error"
    static let keyWakeRequested = "wake_requested"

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

@objc final class VerbatimAudioBridge: NSObject {
    @objc static let shared = VerbatimAudioBridge()

    private let sharedDefaults = UserDefaults(suiteName: BridgeConfig.appGroup)
    private var recorder: AVAudioRecorder?
    private var meterTimer: Timer?
    private var heartbeatTimer: Timer?
    private var idleTimer: Timer?
    private var recordingFileURL: URL?
    private var sessionActive = false
    private var isRecording = false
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
            DispatchQueue.main.async { bridge.startRecording() }
        }, BridgeConfig.notifyStart, nil, .deliverImmediately)

        CFNotificationCenterAddObserver(center, observer, { _, obs, _, _, _ in
            guard let obs = obs else { return }
            let bridge = Unmanaged<VerbatimAudioBridge>.fromOpaque(obs).takeUnretainedValue()
            DispatchQueue.main.async { bridge.stopAndTranscribe() }
        }, BridgeConfig.notifyStop, nil, .deliverImmediately)

        CFNotificationCenterAddObserver(center, observer, { _, obs, _, _, _ in
            guard let obs = obs else { return }
            let bridge = Unmanaged<VerbatimAudioBridge>.fromOpaque(obs).takeUnretainedValue()
            DispatchQueue.main.async { bridge.cancelRecording() }
        }, BridgeConfig.notifyCancel, nil, .deliverImmediately)
    }

    @objc private func handleDidBecomeActive() {
        bootstrap()
    }

    @objc private func handleDidEnterBackground() {
        hideWakeOverlay()
    }

    @objc private func handleWillTerminate() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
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

    private func activateAudioSession() -> Bool {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetooth]
            )
            try session.setActive(true, options: [])
            sessionActive = true
            startHeartbeat()
            resetIdleTimer()
            return true
        } catch {
            sharedDefaults?.set("Mic error: \(error.localizedDescription)", forKey: BridgeConfig.keyError)
            sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
            sharedDefaults?.synchronize()
            notifyKeyboard()
            return false
        }
    }

    private func startHeartbeat() {
        heartbeatTimer?.invalidate()
        let writeBeat = { [weak self] in
            guard let self = self, self.sessionActive else { return }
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
        guard !isRecording else { return }
        sessionActive = false
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        idleTimer?.invalidate()
        idleTimer = nil
        sharedDefaults?.set(false, forKey: BridgeConfig.keyMicWarm)
        sharedDefaults?.set(0, forKey: BridgeConfig.keyHeartbeat)
        sharedDefaults?.synchronize()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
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

            let title = UILabel()
            title.text = "Switch back to your app"
            title.textColor = fg
            title.font = .systemFont(ofSize: 26, weight: .bold)
            title.textAlignment = .center
            title.translatesAutoresizingMaskIntoConstraints = false

            let subtitle = UILabel()
            subtitle.text = "Your mic session is now active for the next 10 minutes.\n\nSwipe back using the bottom bar (or tap \u{2039} if shown) to dictate right from the Verbatim keyboard without leaving your app."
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

    // Warm up the mic session cleanly without starting a premature recording mid-app-switch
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
                if self.activateAudioSession() {
                    self.sharedDefaults?.removeObject(forKey: BridgeConfig.keyError)
                    self.sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
                    self.sharedDefaults?.synchronize()
                    self.notifyKeyboard()
                    self.showWakeOverlay()
                }
            }
        }
    }

    func startRecording() {
        if !sessionActive {
            guard activateAudioSession() else { return }
        }
        if isRecording { return }
        resetIdleTimer()

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("verbatim-ios-\(Int(Date().timeIntervalSince1970)).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 16000.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 32000,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]
        do {
            let rec = try AVAudioRecorder(url: url, settings: settings)
            rec.isMeteringEnabled = true
            rec.prepareToRecord()
            let startedOk = rec.record()
            guard startedOk else {
                sharedDefaults?.set("Could not start mic", forKey: BridgeConfig.keyError)
                sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
                sharedDefaults?.synchronize()
                notifyKeyboard()
                return
            }
            recorder = rec
            recordingFileURL = url
            isRecording = true

            sharedDefaults?.removeObject(forKey: BridgeConfig.keyError)
            sharedDefaults?.set("listening", forKey: BridgeConfig.keyState)
            sharedDefaults?.set(Date().timeIntervalSince1970, forKey: BridgeConfig.keyStartedAt)
            sharedDefaults?.synchronize()
            notifyKeyboard()

            meterTimer?.invalidate()
            meterTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
                guard let self = self, let rec = self.recorder, self.isRecording else { return }
                rec.updateMeters()
                let power = rec.averagePower(forChannel: 0) // -160 .. 0 dB
                let normalized = max(0.0, min(1.0, (power + 52.0) / 48.0))
                self.sharedDefaults?.set(normalized, forKey: BridgeConfig.keyLevel)
                let started = self.sharedDefaults?.double(forKey: BridgeConfig.keyStartedAt) ?? 0
                if started > 0 && Date().timeIntervalSince1970 - started >= BridgeConfig.maxDurationSec {
                    self.stopAndTranscribe()
                }
            }
        } catch {
            sharedDefaults?.set("Mic start error: \(error.localizedDescription)", forKey: BridgeConfig.keyError)
            sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
            sharedDefaults?.synchronize()
            notifyKeyboard()
        }
    }

    func cancelRecording() {
        meterTimer?.invalidate()
        meterTimer = nil
        recorder?.stop()
        recorder = nil
        isRecording = false
        if let url = recordingFileURL {
            try? FileManager.default.removeItem(at: url)
            recordingFileURL = nil
        }
        sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
        sharedDefaults?.set(0, forKey: BridgeConfig.keyLevel)
        sharedDefaults?.synchronize()
        notifyKeyboard()
        resetIdleTimer()
    }

    func stopAndTranscribe() {
        guard isRecording else { return }
        meterTimer?.invalidate()
        meterTimer = nil
        recorder?.stop()
        recorder = nil
        isRecording = false
        resetIdleTimer()

        sharedDefaults?.set("transcribing", forKey: BridgeConfig.keyState)
        sharedDefaults?.set(0, forKey: BridgeConfig.keyLevel)
        sharedDefaults?.synchronize()
        notifyKeyboard()

        guard let fileURL = recordingFileURL,
              let audioData = try? Data(contentsOf: fileURL) else {
            sharedDefaults?.set("No audio file captured", forKey: BridgeConfig.keyError)
            sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
            sharedDefaults?.synchronize()
            notifyKeyboard()
            return
        }
        try? FileManager.default.removeItem(at: fileURL)
        recordingFileURL = nil

        guard audioData.count > 1200 else {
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

        uploadAudio(data: audioData, token: token, deviceId: deviceId, manualTerms: manualTerms)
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
        append("Content-Disposition: form-data; name=\"file\"; filename=\"dictation.m4a\"\r\n")
        append("Content-Type: audio/mp4\r\n\r\n")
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
                }
                self.sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
                self.sharedDefaults?.synchronize()
                self.notifyKeyboard()
            }
        }.resume()
    }

    @objc func syncState(token: String, deviceId: String, manualTermsJson: String, isDark: Bool, trailingSpace: Bool) {
        if !token.isEmpty {
            sharedDefaults?.set(token, forKey: BridgeConfig.keyToken)
        }
        sharedDefaults?.set(deviceId, forKey: BridgeConfig.keyDeviceId)
        sharedDefaults?.set(manualTermsJson, forKey: BridgeConfig.keyManualTerms)
        sharedDefaults?.set(isDark, forKey: BridgeConfig.keyIsDark)
        sharedDefaults?.set(trailingSpace, forKey: BridgeConfig.keyTrailingSpace)
        sharedDefaults?.synchronize()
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
    _ trailingSpace: Bool
) {
    let token = tokenPtr.map { String(cString: $0) } ?? ""
    let deviceId = deviceIdPtr.map { String(cString: $0) } ?? ""
    let manualTerms = manualTermsPtr.map { String(cString: $0) } ?? "[]"
    VerbatimAudioBridge.shared.syncState(
        token: token,
        deviceId: deviceId,
        manualTermsJson: manualTerms,
        isDark: isDark,
        trailingSpace: trailingSpace
    )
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
