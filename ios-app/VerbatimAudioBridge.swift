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
    private var wakeBanner: UIView?

    private override init() {
        super.init()
        registerObservers()
    }

    @objc func bootstrap() {
        if sharedDefaults?.bool(forKey: BridgeConfig.keyWakeRequested) == true {
            sharedDefaults?.set(false, forKey: BridgeConfig.keyWakeRequested)
            sharedDefaults?.synchronize()
            startWarmSessionAndRecord()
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
            // Use .default mode without .mixWithOthers so iOS routes real mic input reliably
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
            sharedDefaults?.set("Mic unavailable", forKey: BridgeConfig.keyError)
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

    private func showWakeBanner() {
        DispatchQueue.main.async {
            self.wakeBanner?.removeFromSuperview()
            guard let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
                  let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first else {
                return
            }

            let card = UIView()
            card.backgroundColor = UIColor(white: 0.09, alpha: 0.96)
            card.layer.cornerRadius = 16
            card.layer.borderWidth = 1
            card.layer.borderColor = UIColor(white: 1.0, alpha: 0.14).cgColor
            card.translatesAutoresizingMaskIntoConstraints = false

            let dot = UIView()
            dot.backgroundColor = .systemGreen
            dot.layer.cornerRadius = 4.5
            dot.translatesAutoresizingMaskIntoConstraints = false

            let title = UILabel()
            title.text = "Mic session active"
            title.textColor = .white
            title.font = .systemFont(ofSize: 15, weight: .semibold)
            title.translatesAutoresizingMaskIntoConstraints = false

            let subtitle = UILabel()
            subtitle.text = "Tap \u{2039} at the top-left to go back to your app and dictate right from the keyboard."
            subtitle.textColor = UIColor(white: 0.78, alpha: 1)
            subtitle.font = .systemFont(ofSize: 13, weight: .regular)
            subtitle.numberOfLines = 0
            subtitle.translatesAutoresizingMaskIntoConstraints = false

            let dismiss = UIButton(type: .system)
            dismiss.setTitle("Hide", for: .normal)
            dismiss.setTitleColor(.white, for: .normal)
            dismiss.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
            dismiss.backgroundColor = UIColor(white: 1.0, alpha: 0.14)
            dismiss.layer.cornerRadius = 10
            dismiss.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
            dismiss.addTarget(self, action: #selector(self.hideWakeBanner), for: .touchUpInside)
            dismiss.translatesAutoresizingMaskIntoConstraints = false

            card.addSubview(dot)
            card.addSubview(title)
            card.addSubview(subtitle)
            card.addSubview(dismiss)
            window.addSubview(card)

            NSLayoutConstraint.activate([
                card.topAnchor.constraint(equalTo: window.safeAreaLayoutGuide.topAnchor, constant: 12),
                card.leadingAnchor.constraint(equalTo: window.leadingAnchor, constant: 16),
                card.trailingAnchor.constraint(equalTo: window.trailingAnchor, constant: -16),

                dot.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
                dot.centerYAnchor.constraint(equalTo: title.centerYAnchor),
                dot.widthAnchor.constraint(equalToConstant: 9),
                dot.heightAnchor.constraint(equalToConstant: 9),

                title.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
                title.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 8),

                dismiss.centerYAnchor.constraint(equalTo: title.centerYAnchor),
                dismiss.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

                subtitle.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 6),
                subtitle.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
                subtitle.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
                subtitle.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
            ])

            self.wakeBanner = card
            DispatchQueue.main.asyncAfter(deadline: .now() + 9.0) { [weak self, weak card] in
                guard let card = card, self?.wakeBanner === card else { return }
                self?.hideWakeBanner()
            }
        }
    }

    @objc private func hideWakeBanner() {
        UIView.animate(withDuration: 0.2, animations: {
            self.wakeBanner?.alpha = 0
        }) { _ in
            self.wakeBanner?.removeFromSuperview()
            self.wakeBanner = nil
        }
    }

    func startWarmSessionAndRecord() {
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
                    self.showWakeBanner()
                    self.startRecording()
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
            sharedDefaults?.set("Could not start recording", forKey: BridgeConfig.keyError)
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
              let audioData = try? Data(contentsOf: fileURL),
              audioData.count > 1000 else {
            sharedDefaults?.set("No audio captured", forKey: BridgeConfig.keyError)
            sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
            sharedDefaults?.synchronize()
            notifyKeyboard()
            return
        }
        try? FileManager.default.removeItem(at: fileURL)
        recordingFileURL = nil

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

    private func uploadAudio(data: Data, token: String, deviceId: String, manualTerms: String) {
        guard let url = URL(string: BridgeConfig.workerURL) else { return }
        let boundary = "VerbatimBoundary-\(UUID().uuidString)"
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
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
                    self.sharedDefaults?.set("Network error: \(err.localizedDescription)", forKey: BridgeConfig.keyError)
                    self.sharedDefaults?.set("idle", forKey: BridgeConfig.keyState)
                    self.sharedDefaults?.synchronize()
                    self.notifyKeyboard()
                    return
                }
                guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                      let respData = respData,
                      let json = try? JSONSerialization.jsonObject(with: respData) as? [String: Any],
                      let text = (json["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) else {
                    self.sharedDefaults?.set("Transcription failed", forKey: BridgeConfig.keyError)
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
        VerbatimAudioBridge.shared.startWarmSessionAndRecord()
    }
}
