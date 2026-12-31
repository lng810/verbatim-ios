import UIKit

// MARK: - Shared Constants (App Group + Darwin Notifications)

private enum SharedConfig {
    static let appGroup = "group.5c5429a7b5380beb.1"
    static let workerURL = "https://spokenly-gemini-search.nglucas810.workers.dev/v1/dictate"
    static let statsURL = "https://spokenly-gemini-search.nglucas810.workers.dev/v1/sync/stats"
    static let historyURL = "https://spokenly-gemini-search.nglucas810.workers.dev/v1/sync/history"

    static let keyToken = "session_token"
    static let keyDeviceId = "device_id"
    static let keyManualTerms = "manual_terms_json"
    static let keyAutoTerms = "auto_terms_json"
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
    static let keyReturnAppName = "return_app_name"
    static let keyReturnAppURL = "return_app_url"
    static let keyTranslateActive = "kb_translate_active"
    static let keyTranslateLanguage = "kb_translate_language"
    static let keyHapticsEnabled = "kb_haptics_enabled"

    static let notifyStart = "app.tryverbatim.mobile.dictate.start" as CFString
    static let notifyStop = "app.tryverbatim.mobile.dictate.stop" as CFString
    static let notifyCancel = "app.tryverbatim.mobile.dictate.cancel" as CFString
    static let notifyUpdated = "app.tryverbatim.mobile.dictate.updated" as CFString

    static let maxDurationSec = 300
}

private func postDarwin(_ name: CFString) {
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        CFNotificationName(name),
        nil,
        nil,
        true
    )
}

// MARK: - Font Helper (Plus Jakarta Sans matching Android)

private func pjsFont(size: CGFloat, weight: String = "Regular") -> UIFont {
    let postscriptNames: [String: [String]] = [
        "Regular": ["PlusJakartaSans-Regular", "PlusJakartaSans"],
        "Medium": ["PlusJakartaSans-Medium", "PlusJakartaSans-Regular"],
        "SemiBold": ["PlusJakartaSans-SemiBold", "PlusJakartaSans-Medium", "PlusJakartaSans-Regular"],
    ]
    for name in (postscriptNames[weight] ?? ["PlusJakartaSans-Regular"]) {
        if let f = UIFont(name: name, size: size) {
            return f
        }
    }
    let sysWeight: UIFont.Weight = weight == "SemiBold" ? .semibold : (weight == "Medium" ? .medium : .regular)
    return .systemFont(ofSize: size, weight: sysWeight)
}

// MARK: - Monochrome Verbatim Mark (exact Android ic_kb_verbatim_mark.xml geometry)

private final class VerbatimMarkView: UIView {
    var tint: UIColor = .label { didSet { setNeedsDisplay() } }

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

// MARK: - Live 5-Bar Rounded Waveform

private final class WaveformView: UIView {
    var barColor: UIColor = .systemBackground { didSet { setNeedsDisplay() } }
    private var bars: [CGFloat] = [0.22, 0.35, 0.50, 0.35, 0.22]
    private var targetLevel: CGFloat = 0.0
    private var phase: CGFloat = 0.0

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError() }

    func update(level: CGFloat, listening: Bool) {
        targetLevel = listening ? max(0.08, min(1.0, level)) : 0.0
        phase += 0.28
        let weights: [CGFloat] = [0.55, 0.85, 1.0, 0.85, 0.55]
        for i in 0..<bars.count {
            let ripple = listening ? (0.16 * sin(phase + CGFloat(i) * 0.9)) : 0.0
            let desired = listening
                ? max(0.18, min(1.0, targetLevel * weights[i] + ripple))
                : [0.18, 0.30, 0.44, 0.30, 0.18][i]
            let smooth: CGFloat = desired > bars[i] ? 0.35 : 0.18
            bars[i] += (desired - bars[i]) * smooth
        }
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.setFillColor(barColor.cgColor)
        let count = bars.count
        let gap: CGFloat = 4.5
        let barW: CGFloat = 4.0
        let totalW = CGFloat(count) * barW + CGFloat(count - 1) * gap
        let startX = (rect.width - totalW) / 2.0
        let maxH = rect.height * 0.78

        for i in 0..<count {
            let h = max(barW, maxH * bars[i])
            let x = startX + CGFloat(i) * (barW + gap)
            let y = (rect.height - h) / 2.0
            let path = UIBezierPath(roundedRect: CGRect(x: x, y: y, width: barW, height: h), cornerRadius: barW / 2.0)
            ctx.addPath(path.cgPath)
            ctx.fillPath()
        }
    }
}

// MARK: - Live Bouncing Dots (Processing State)

private final class BouncingDotsView: UIView {
    var dotColor: UIColor = .systemBackground {
        didSet {
            for dot in dots { dot.backgroundColor = dotColor }
        }
    }
    private let dots: [UIView] = (0..<3).map { _ in UIView() }
    private var animating = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        let stack = UIStackView(arrangedSubviews: dots)
        stack.axis = .horizontal
        stack.spacing = 6
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        for dot in dots {
            dot.backgroundColor = dotColor
            dot.layer.cornerRadius = 4
            dot.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                dot.widthAnchor.constraint(equalToConstant: 8),
                dot.heightAnchor.constraint(equalToConstant: 8),
            ])
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    func startAnimating() {
        guard !animating else { return }
        animating = true
        let base = CACurrentMediaTime()
        for (i, dot) in dots.enumerated() {
            let bounce = CAKeyframeAnimation(keyPath: "transform.translation.y")
            bounce.values = [0, -6.5, 0, 0]
            bounce.keyTimes = [0, 0.28, 0.56, 1.0]
            bounce.duration = 1.05
            bounce.beginTime = base + Double(i) * 0.16
            bounce.repeatCount = .infinity
            bounce.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)

            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0.45, 1.0, 0.45, 0.45]
            fade.keyTimes = [0, 0.28, 0.56, 1.0]
            fade.duration = 1.05
            fade.beginTime = base + Double(i) * 0.16
            fade.repeatCount = .infinity
            fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)

            dot.layer.add(bounce, forKey: "bounce")
            dot.layer.add(fade, forKey: "fade")
        }
    }

    func stopAnimating() {
        guard animating else { return }
        animating = false
        for dot in dots {
            dot.layer.removeAllAnimations()
            dot.alpha = 1
            dot.transform = .identity
        }
    }
}

// MARK: - Canonical Verbatim Tick Mark (Done State)

private final class VerbatimTickView: UIView {
    var tint: UIColor = UIColor(red: 0.06, green: 0.73, blue: 0.51, alpha: 1.0) { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let s = min(rect.width, rect.height) / 16.0
        ctx.saveGState()
        ctx.scaleBy(x: s, y: s)
        ctx.setStrokeColor(tint.cgColor)
        ctx.setLineWidth(2.2)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        let path = UIBezierPath()
        path.move(to: CGPoint(x: 3.5, y: 8.5))
        path.addLine(to: CGPoint(x: 6.5, y: 11.5))
        path.addLine(to: CGPoint(x: 12.5, y: 4.5))
        ctx.addPath(path.cgPath)
        ctx.strokePath()
        ctx.restoreGState()
    }
}

// MARK: - Keyboard View Controller

final class KeyboardViewController: UIInputViewController {
    private enum Mode { case voice, letters, symbols }
    private var mode: Mode = .voice
    private var isShifted = true
    private var isCapsLocked = false
    private var lastShiftTap: TimeInterval = 0
    private var backspaceTimer: Timer?
    private var pollTimer: Timer?
    private var heightConstraint: NSLayoutConstraint?

    private let rootStack = UIStackView()
    private let voiceContainer = UIView()
    private let keysContainer = UIStackView()
    private let suggestionBar = UIStackView()
    private let suggestionButtons: [UIButton] = (0..<3).map { _ in UIButton(type: .system) }
    private let suggestionDividers: [UIView] = (0..<2).map { _ in UIView() }
    private let textChecker = UITextChecker()

    // Voice UI
    private let headerMark = VerbatimMarkView()
    private let headerLabel = UILabel()
    private let headerModeStack = UIStackView()
    private let translatePill = UIButton(type: .system)
    private let rewritePill = UIButton(type: .system)
    private let cancelPill = UIButton(type: .system)
    private let micOuter = UIView()
    private let pulseRing = UIView()
    private let micButton = UIButton(type: .custom)
    private let micIconView = UIImageView()
    private let waveformView = WaveformView()
    private let bouncingDotsView = BouncingDotsView()
    private let tickView = VerbatimTickView()
    private let statusLabel = UILabel()
    private let actionPill = UIButton(type: .system)
    private let bottomBar = UIStackView()

    private let shared = UserDefaults(suiteName: SharedConfig.appGroup)
    private let keyHaptic = UIImpactFeedbackGenerator(style: .light)
    private let micHaptic = UIImpactFeedbackGenerator(style: .medium)

    // In-keyboard capture (zero app switching via hidden WKWebView)
    private enum CaptureState { case idle, starting, listening, transcribing, done }
    private enum DictateMode { case dictate, translate, rewrite }
    private var captureState: CaptureState = .idle
    private var dictateMode: DictateMode = .dictate
    private var rewriteSelectedText: String = ""
    private var waitingForRewriteSelection = false
    private var waitingForRewriteStartedAt: TimeInterval = 0
    private var pendingRewriteSelection = ""
    private var pendingRewriteChangedAt: TimeInterval = 0
    private var doneResetTimer: Timer?
    private var captureStartedAt: TimeInterval = 0
    private var captureLevel: CGFloat = 0
    private var captureError: String?
    private var pendingStart = false
    private var pcmBuffer = Data()
    private var userRequestedStop = false
    private var uploadTask: URLSessionDataTask?
    private let webCapture = WebAudioCapture()

    private var isDark: Bool {
        if let val = shared?.object(forKey: SharedConfig.keyIsDark) as? Bool {
            return val
        }
        return traitCollection.userInterfaceStyle == .dark
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupLayout()
        configureWebCapture()
        webCapture.attach(to: view)
        applyTheme()
        refreshVoiceState()
        refreshCloudDictionaryCache()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.refreshVoiceState()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        pollTimer?.invalidate()
        pollTimer = nil
        stopBackspaceRepeat()
        pendingStart = false
        if captureState == .starting || captureState == .listening {
            userRequestedStop = false
            webCapture.stop()
            pcmBuffer.removeAll(keepingCapacity: false)
            captureState = .idle
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if pollTimer == nil {
            pollTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                self?.refreshVoiceState()
            }
        }
        applyTheme()
        refreshVoiceState()
    }

    deinit {
        pollTimer?.invalidate()
        doneResetTimer?.invalidate()
        stopBackspaceRepeat()
        uploadTask?.cancel()
        webCapture.tearDown()
    }

    private func configureWebCapture() {
        webCapture.onReady = { [weak self] in
            guard let self = self else { return }
            if self.pendingStart && self.captureState == .starting {
                self.pendingStart = false
                self.beginWebCapture()
            }
            self.refreshVoiceState()
        }
        webCapture.onStarted = { [weak self] in
            guard let self = self else { return }
            guard self.captureState == .starting || self.captureState == .listening else { return }
            if self.captureState != .listening {
                self.keyHaptic.impactOccurred()
            }
            self.captureState = .listening
            self.captureStartedAt = Date().timeIntervalSince1970
            self.captureError = nil
            self.refreshVoiceState()
        }
        webCapture.onAudio = { [weak self] chunk, rms in
            guard let self = self else { return }
            guard self.captureState == .listening || self.captureState == .starting else { return }
            if self.captureState == .starting {
                self.captureState = .listening
                self.captureStartedAt = Date().timeIntervalSince1970
                self.captureError = nil
                self.keyHaptic.impactOccurred()
            }
            self.pcmBuffer.append(chunk)
            // Scale RMS gently so normal speech drives the 5-bar waveform cleanly.
            let boosted = min(1.0, max(0.0, CGFloat(rms) * 6.5))
            self.captureLevel = self.captureLevel * 0.45 + boosted * 0.55
            self.waveformView.update(level: self.captureLevel, listening: true)
            let elapsed = Date().timeIntervalSince1970 - self.captureStartedAt
            if elapsed >= Double(SharedConfig.maxDurationSec) {
                self.stopAndTranscribeInKeyboard()
            }
        }
        webCapture.onEnded = { [weak self] reason in
            guard let self = self else { return }
            if self.userRequestedStop {
                self.userRequestedStop = false
                return
            }
            if self.captureState == .starting || self.captureState == .listening {
                self.pcmBuffer.removeAll(keepingCapacity: false)
                self.captureState = .idle
                self.pendingStart = false
                if reason.contains("NotAllowedError") || reason.contains("Permission") || reason.contains("not allowed") {
                    self.captureError = "Allow mic in Verbatim app first"
                } else if reason != "stopped" {
                    self.captureError = "Mic stopped: \(String(reason.prefix(42)))"
                }
                self.refreshVoiceState()
            }
        }
    }

    // MARK: - Layout

    private func setupLayout() {
        heightConstraint?.isActive = false
        let hc = view.heightAnchor.constraint(equalToConstant: 274)
        hc.priority = .defaultHigh
        hc.isActive = true
        heightConstraint = hc
        keyHaptic.prepare()
        micHaptic.prepare()

        rootStack.axis = .vertical
        rootStack.spacing = 0
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(rootStack)
        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: view.topAnchor),
            rootStack.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            rootStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            rootStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])

        buildVoiceUI()
        keysContainer.axis = .vertical
        keysContainer.spacing = 8
        keysContainer.layoutMargins = UIEdgeInsets(top: 10, left: 4, bottom: 6, right: 4)
        keysContainer.isLayoutMarginsRelativeArrangement = true

        rootStack.addArrangedSubview(voiceContainer)
        rootStack.addArrangedSubview(keysContainer)
        updateModeUI()
    }

    private func buildVoiceUI() {
        // Header row
        let header = UIView()
        header.translatesAutoresizingMaskIntoConstraints = false
        voiceContainer.addSubview(header)

        headerMark.translatesAutoresizingMaskIntoConstraints = false
        headerLabel.text = "Verbatim"
        headerLabel.font = pjsFont(size: 13.5, weight: "SemiBold")
        headerLabel.translatesAutoresizingMaskIntoConstraints = false

        cancelPill.setTitle("Cancel", for: .normal)
        cancelPill.titleLabel?.font = pjsFont(size: 12, weight: "Medium")
        cancelPill.setTitleColor(.systemRed, for: .normal)
        cancelPill.backgroundColor = UIColor.systemRed.withAlphaComponent(0.14)
        cancelPill.layer.cornerRadius = 13
        cancelPill.layer.borderWidth = 0.75
        cancelPill.layer.borderColor = UIColor.systemRed.withAlphaComponent(0.32).cgColor
        cancelPill.contentEdgeInsets = UIEdgeInsets(top: 5, left: 12, bottom: 5, right: 12)
        cancelPill.isHidden = true
        cancelPill.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        cancelPill.translatesAutoresizingMaskIntoConstraints = false

        let pillIconConfig = UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        translatePill.setImage(UIImage(systemName: "globe", withConfiguration: pillIconConfig), for: .normal)
        translatePill.setTitle(" ES", for: .normal)
        translatePill.titleLabel?.font = pjsFont(size: 11.5, weight: "SemiBold")
        translatePill.layer.cornerRadius = 12
        translatePill.layer.borderWidth = 0.75
        translatePill.contentEdgeInsets = UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 10)
        translatePill.addTarget(self, action: #selector(translatePillTapped), for: .touchUpInside)
        translatePill.translatesAutoresizingMaskIntoConstraints = false

        rewritePill.setImage(UIImage(systemName: "pencil", withConfiguration: pillIconConfig), for: .normal)
        rewritePill.setTitle(" Rewrite", for: .normal)
        rewritePill.titleLabel?.font = pjsFont(size: 11.5, weight: "SemiBold")
        rewritePill.layer.cornerRadius = 12
        rewritePill.layer.borderWidth = 0.75
        rewritePill.contentEdgeInsets = UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 10)
        rewritePill.addTarget(self, action: #selector(rewritePillTapped), for: .touchUpInside)
        rewritePill.translatesAutoresizingMaskIntoConstraints = false

        headerModeStack.addArrangedSubview(translatePill)
        headerModeStack.addArrangedSubview(rewritePill)
        headerModeStack.axis = .horizontal
        headerModeStack.spacing = 6
        headerModeStack.alignment = .center
        headerModeStack.translatesAutoresizingMaskIntoConstraints = false

        let brandStack = UIStackView(arrangedSubviews: [headerMark, headerLabel])
        brandStack.axis = .horizontal
        brandStack.spacing = 6
        brandStack.alignment = .center
        brandStack.translatesAutoresizingMaskIntoConstraints = false

        header.addSubview(brandStack)
        header.addSubview(headerModeStack)
        header.addSubview(cancelPill)

        // Mic button & pulse ring
        micOuter.translatesAutoresizingMaskIntoConstraints = false
        voiceContainer.addSubview(micOuter)

        pulseRing.layer.cornerRadius = 48
        pulseRing.layer.borderWidth = 2
        pulseRing.alpha = 0
        pulseRing.isUserInteractionEnabled = false
        pulseRing.translatesAutoresizingMaskIntoConstraints = false
        micOuter.addSubview(pulseRing)

        micButton.layer.cornerRadius = 42
        micButton.addTarget(self, action: #selector(micTapped), for: .touchUpInside)
        micButton.translatesAutoresizingMaskIntoConstraints = false
        micOuter.addSubview(micButton)

        let micConfig = UIImage.SymbolConfiguration(pointSize: 30, weight: .medium)
        micIconView.image = UIImage(systemName: "mic", withConfiguration: micConfig)
        micIconView.contentMode = .scaleAspectFit
        micIconView.isUserInteractionEnabled = false
        micIconView.translatesAutoresizingMaskIntoConstraints = false
        micButton.addSubview(micIconView)

        waveformView.isHidden = true
        waveformView.isUserInteractionEnabled = false
        waveformView.translatesAutoresizingMaskIntoConstraints = false
        micButton.addSubview(waveformView)

        bouncingDotsView.isHidden = true
        bouncingDotsView.isUserInteractionEnabled = false
        bouncingDotsView.translatesAutoresizingMaskIntoConstraints = false
        micButton.addSubview(bouncingDotsView)

        tickView.isHidden = true
        tickView.isUserInteractionEnabled = false
        tickView.translatesAutoresizingMaskIntoConstraints = false
        micButton.addSubview(tickView)

        // Status label
        statusLabel.font = pjsFont(size: 13, weight: "Medium")
        statusLabel.textAlignment = .center
        statusLabel.text = "Tap to dictate"
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        voiceContainer.addSubview(statusLabel)

        // Sign-in pill (hidden when signed in)
        actionPill.setTitle("Sign in to Verbatim \u{2192}", for: .normal)
        actionPill.titleLabel?.font = pjsFont(size: 12, weight: "SemiBold")
        actionPill.layer.cornerRadius = 13
        actionPill.contentEdgeInsets = UIEdgeInsets(top: 5, left: 14, bottom: 5, right: 14)
        actionPill.isHidden = true
        actionPill.addTarget(self, action: #selector(signInTapped), for: .touchUpInside)
        actionPill.translatesAutoresizingMaskIntoConstraints = false
        voiceContainer.addSubview(actionPill)

        // Bottom utility bar: ABC | space | ⌫ | ↵
        bottomBar.axis = .horizontal
        bottomBar.spacing = 8
        bottomBar.distribution = .fill
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        voiceContainer.addSubview(bottomBar)

        let abcBtn = makeUtilityButton(title: "ABC", width: 58, action: #selector(switchToLetters))
        let spaceBtn = makeUtilityButton(title: "space", width: nil, action: #selector(spaceTapped))
        let backBtn = makeUtilityIconButton(systemName: "delete.left", width: 52, action: #selector(backspaceDown), upAction: #selector(backspaceUp))
        let enterBtn = makeUtilityIconButton(systemName: "return", width: 52, action: #selector(enterTapped), upAction: nil)

        bottomBar.addArrangedSubview(abcBtn)
        bottomBar.addArrangedSubview(spaceBtn)
        bottomBar.addArrangedSubview(backBtn)
        bottomBar.addArrangedSubview(enterBtn)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: voiceContainer.topAnchor, constant: 12),
            header.leadingAnchor.constraint(equalTo: voiceContainer.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: voiceContainer.trailingAnchor, constant: -16),
            header.heightAnchor.constraint(equalToConstant: 28),

            headerMark.widthAnchor.constraint(equalToConstant: 17),
            headerMark.heightAnchor.constraint(equalToConstant: 15),
            brandStack.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            brandStack.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            cancelPill.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            cancelPill.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            headerModeStack.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            headerModeStack.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            // Center hero stage visually between header bottom (40pt) and bottomBar top (220pt -> midpoint 130pt)
            micOuter.centerXAnchor.constraint(equalTo: voiceContainer.centerXAnchor),
            micOuter.centerYAnchor.constraint(equalTo: header.bottomAnchor, constant: 72),
            micOuter.widthAnchor.constraint(equalToConstant: 96),
            micOuter.heightAnchor.constraint(equalToConstant: 96),

            pulseRing.centerXAnchor.constraint(equalTo: micOuter.centerXAnchor),
            pulseRing.centerYAnchor.constraint(equalTo: micOuter.centerYAnchor),
            pulseRing.widthAnchor.constraint(equalToConstant: 96),
            pulseRing.heightAnchor.constraint(equalToConstant: 96),

            micButton.centerXAnchor.constraint(equalTo: micOuter.centerXAnchor),
            micButton.centerYAnchor.constraint(equalTo: micOuter.centerYAnchor),
            micButton.widthAnchor.constraint(equalToConstant: 84),
            micButton.heightAnchor.constraint(equalToConstant: 84),

            micIconView.centerXAnchor.constraint(equalTo: micButton.centerXAnchor),
            micIconView.centerYAnchor.constraint(equalTo: micButton.centerYAnchor),
            micIconView.widthAnchor.constraint(equalToConstant: 32),
            micIconView.heightAnchor.constraint(equalToConstant: 32),

            waveformView.centerXAnchor.constraint(equalTo: micButton.centerXAnchor),
            waveformView.centerYAnchor.constraint(equalTo: micButton.centerYAnchor),
            waveformView.widthAnchor.constraint(equalToConstant: 44),
            waveformView.heightAnchor.constraint(equalToConstant: 36),

            bouncingDotsView.centerXAnchor.constraint(equalTo: micButton.centerXAnchor),
            bouncingDotsView.centerYAnchor.constraint(equalTo: micButton.centerYAnchor),
            bouncingDotsView.widthAnchor.constraint(equalToConstant: 44),
            bouncingDotsView.heightAnchor.constraint(equalToConstant: 30),

            tickView.centerXAnchor.constraint(equalTo: micButton.centerXAnchor),
            tickView.centerYAnchor.constraint(equalTo: micButton.centerYAnchor),
            tickView.widthAnchor.constraint(equalToConstant: 32),
            tickView.heightAnchor.constraint(equalToConstant: 32),

            statusLabel.topAnchor.constraint(equalTo: micOuter.bottomAnchor, constant: 8),
            statusLabel.centerXAnchor.constraint(equalTo: voiceContainer.centerXAnchor),

            actionPill.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 8),
            actionPill.centerXAnchor.constraint(equalTo: voiceContainer.centerXAnchor),

            bottomBar.leadingAnchor.constraint(equalTo: voiceContainer.leadingAnchor, constant: 8),
            bottomBar.trailingAnchor.constraint(equalTo: voiceContainer.trailingAnchor, constant: -8),
            bottomBar.bottomAnchor.constraint(equalTo: voiceContainer.bottomAnchor, constant: -10),
            bottomBar.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    private var keyPopupView: UIView?
    private let keyPopupLabel = UILabel()

    private func showKeyPopup(for button: UIButton, text: String) {
        keyPopupView?.removeFromSuperview()
        guard let host = view else { return }
        let dark = traitCollection.userInterfaceStyle == .dark
        let rect = button.convert(button.bounds, to: host)
        let popupW = max(42, rect.width + 12)
        let popupH: CGFloat = 52
        let popup = UIView(frame: CGRect(
            x: rect.midX - popupW / 2,
            y: max(2, rect.minY - popupH - 4),
            width: popupW,
            height: popupH
        ))
        popup.backgroundColor = dark ? UIColor(white: 0.44, alpha: 1.0) : UIColor.white
        popup.layer.cornerRadius = 8
        popup.layer.shadowColor = UIColor.black.cgColor
        popup.layer.shadowOffset = CGSize(width: 0, height: 2)
        popup.layer.shadowRadius = 4
        popup.layer.shadowOpacity = dark ? 0.45 : 0.22
        popup.isUserInteractionEnabled = false

        keyPopupLabel.text = text
        keyPopupLabel.font = UIFont.systemFont(ofSize: 28, weight: .regular)
        keyPopupLabel.textColor = dark ? .white : .black
        keyPopupLabel.textAlignment = .center
        keyPopupLabel.frame = popup.bounds
        popup.addSubview(keyPopupLabel)

        host.addSubview(popup)
        keyPopupView = popup
        popup.transform = CGAffineTransform(scaleX: 0.92, y: 0.92).translatedBy(x: 0, y: 4)
        UIView.animate(withDuration: 0.1, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            popup.transform = .identity
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self, weak popup] in
            guard let popup = popup else { return }
            UIView.animate(withDuration: 0.08, animations: { popup.alpha = 0 }) { _ in
                popup.removeFromSuperview()
                if self?.keyPopupView === popup { self?.keyPopupView = nil }
            }
        }
    }

    private func makeUtilityButton(title: String, width: CGFloat?, action: Selector) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(title, for: .normal)
        btn.titleLabel?.font = UIFont.systemFont(ofSize: 15.5, weight: .regular)
        btn.layer.cornerRadius = 5.5
        btn.layer.shadowColor = UIColor.black.cgColor
        btn.layer.shadowOffset = CGSize(width: 0, height: 1)
        btn.layer.shadowRadius = 0
        btn.layer.shadowOpacity = 0.32
        btn.tag = (title == "123" || title == "ABC") ? 1 : 0
        btn.addTarget(self, action: action, for: .touchUpInside)
        btn.translatesAutoresizingMaskIntoConstraints = false
        if let width = width {
            btn.widthAnchor.constraint(equalToConstant: width).isActive = true
        }
        return btn
    }

    private func makeUtilityIconButton(systemName: String, width: CGFloat, action: Selector, upAction: Selector?) -> UIButton {
        let btn = UIButton(type: .system)
        let cfg = UIImage.SymbolConfiguration(pointSize: 17, weight: .regular)
        btn.setImage(UIImage(systemName: systemName, withConfiguration: cfg), for: .normal)
        btn.layer.cornerRadius = 5.5
        btn.layer.shadowColor = UIColor.black.cgColor
        btn.layer.shadowOffset = CGSize(width: 0, height: 1)
        btn.layer.shadowRadius = 0
        btn.layer.shadowOpacity = 0.32
        btn.tag = 1
        btn.addTarget(self, action: action, for: upAction == nil ? .touchUpInside : .touchDown)
        if let upAction = upAction {
            btn.addTarget(self, action: upAction, for: [.touchUpInside, .touchUpOutside, .touchCancel])
        }
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.widthAnchor.constraint(equalToConstant: width).isActive = true
        return btn
    }

    // MARK: - ABC & Symbols Rows

    private func setupSuggestionBar() {
        guard suggestionBar.arrangedSubviews.isEmpty else { return }
        suggestionBar.axis = .horizontal
        suggestionBar.alignment = .center
        suggestionBar.distribution = .fill
        suggestionBar.translatesAutoresizingMaskIntoConstraints = false
        suggestionBar.heightAnchor.constraint(equalToConstant: 36).isActive = true
        for i in 0..<3 {
            let btn = suggestionButtons[i]
            btn.tag = i
            btn.setTitle("", for: .normal)
            btn.titleLabel?.font = UIFont.systemFont(ofSize: 15, weight: .regular)
            btn.titleLabel?.lineBreakMode = .byTruncatingTail
            btn.addTarget(self, action: #selector(suggestionTapped(_:)), for: .touchUpInside)
            btn.translatesAutoresizingMaskIntoConstraints = false
            suggestionBar.addArrangedSubview(btn)
            if i < 2 {
                let div = suggestionDividers[i]
                div.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    div.widthAnchor.constraint(equalToConstant: 0.75),
                    div.heightAnchor.constraint(equalToConstant: 18),
                ])
                suggestionBar.addArrangedSubview(div)
            }
        }
        NSLayoutConstraint.activate([
            suggestionButtons[1].widthAnchor.constraint(equalTo: suggestionButtons[0].widthAnchor),
            suggestionButtons[2].widthAnchor.constraint(equalTo: suggestionButtons[0].widthAnchor),
        ])
    }

    private func currentWordPrefix() -> String {
        guard let before = textDocumentProxy.documentContextBeforeInput, !before.isEmpty else { return "" }
        let scalars = before.unicodeScalars.reversed()
        var word = ""
        for s in scalars {
            if CharacterSet.letters.contains(s) || s == "'" || s == "-" {
                word.insert(Character(s), at: word.startIndex)
            } else {
                break
            }
        }
        return word
    }

    private func dictionaryTerms(forKey key: String) -> [String] {
        guard let raw = shared?.string(forKey: key),
              let data = raw.data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return arr.compactMap { ($0["term"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    private func refreshCloudDictionaryCache() {
        guard let shared = shared,
              let token = shared.string(forKey: SharedConfig.keyToken)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !token.isEmpty,
              let url = URL(string: "https://spokenly-gemini-search.nglucas810.workers.dev/v1/sync") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 10
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let deviceId = shared.string(forKey: SharedConfig.keyDeviceId), !deviceId.isEmpty {
            req.setValue(deviceId, forHTTPHeaderField: "X-Verbatim-Device-Id")
        }
        URLSession.shared.dataTask(with: req) { [weak self] data, resp, _ in
            guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let dict = json["dictionary"] as? [String: Any] else { return }
            if let manual = dict["manual"] as? [[String: Any]],
               let mData = try? JSONSerialization.data(withJSONObject: manual),
               let mStr = String(data: mData, encoding: .utf8) {
                self?.shared?.set(mStr, forKey: SharedConfig.keyManualTerms)
            }
            if let auto = dict["auto"] as? [[String: Any]],
               let aData = try? JSONSerialization.data(withJSONObject: auto),
               let aStr = String(data: aData, encoding: .utf8) {
                self?.shared?.set(aStr, forKey: SharedConfig.keyAutoTerms)
            }
            self?.shared?.synchronize()
        }.resume()
    }

    private func updateSuggestions() {
        let word = currentWordPrefix()
        var results: [String] = []
        if !word.isEmpty {
            let lower = word.lowercased()
            // 1. Boost Verbatim Manual Dictionary terms first, then Automatically Added terms
            for term in dictionaryTerms(forKey: SharedConfig.keyManualTerms) {
                if term.lowercased().hasPrefix(lower) && !results.contains(term) {
                    results.append(term)
                    if results.count >= 3 { break }
                }
            }
            if results.count < 3 {
                for term in dictionaryTerms(forKey: SharedConfig.keyAutoTerms) {
                    if term.lowercased().hasPrefix(lower) && !results.contains(term) {
                        results.append(term)
                        if results.count >= 3 { break }
                    }
                }
            }
            // 2. Keep typed word as an option if not misspelled or as middle/fallback
            let range = NSRange(location: 0, length: word.utf16.count)
            let lang = "en_US"
            if results.count < 3, let guesses = textChecker.guesses(forWordRange: range, in: word, language: lang) {
                for g in guesses where !results.contains(g) {
                    results.append(g)
                    if results.count >= 3 { break }
                }
            }
            if results.count < 3, let comps = textChecker.completions(forPartialWordRange: range, in: word, language: lang) {
                for c in comps where !results.contains(c) {
                    results.append(c)
                    if results.count >= 3 { break }
                }
            }
        }
        for i in 0..<3 {
            let title = i < results.count ? results[i] : ""
            suggestionButtons[i].setTitle(title, for: .normal)
            suggestionButtons[i].isEnabled = !title.isEmpty
        }
    }

    @objc private func suggestionTapped(_ sender: UIButton) {
        guard let replacement = sender.title(for: .normal), !replacement.isEmpty else { return }
        triggerKeyHaptic(intensity: 0.85)
        let prefix = currentWordPrefix()
        for _ in 0..<prefix.count {
            textDocumentProxy.deleteBackward()
        }
        textDocumentProxy.insertText(replacement + " ")
        updateSuggestions()
    }

    private func rebuildKeyRows() {
        setupSuggestionBar()
        keysContainer.arrangedSubviews.forEach {
            keysContainer.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        keysContainer.addArrangedSubview(suggestionBar)

        let rows: [[String]] = mode == .letters
            ? [
                ["q","w","e","r","t","y","u","i","o","p"],
                ["a","s","d","f","g","h","j","k","l"],
                ["SHIFT","z","x","c","v","b","n","m","BACK"],
            ]
            : [
                ["1","2","3","4","5","6","7","8","9","0"],
                ["-","/",":",";","(",")","$","&","@","\""],
                ["#",".",",","?","!","'","_","BACK"],
            ]

        for row in rows {
            let stack = UIStackView()
            stack.axis = .horizontal
            stack.spacing = 5
            stack.distribution = row.count == 9 ? .fillEqually : .fill
            if row.count == 9 {
                stack.layoutMargins = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
                stack.isLayoutMarginsRelativeArrangement = true
            }
            for key in row {
                let btn = makeCharKey(key)
                stack.addArrangedSubview(btn)
                if key == "SHIFT" || key == "BACK" {
                    btn.widthAnchor.constraint(equalToConstant: 44).isActive = true
                } else if row.count != 9 {
                    if let first = stack.arrangedSubviews.first(where: { $0 !== btn && ($0 as? UIButton)?.tag == 0 }) {
                        btn.widthAnchor.constraint(equalTo: first.widthAnchor).isActive = true
                    }
                }
            }
            stack.heightAnchor.constraint(equalToConstant: 44).isActive = true
            keysContainer.addArrangedSubview(stack)
        }

        // Bottom row: 123/ABC | mic | space | . | enter
        let bottom = UIStackView()
        bottom.axis = .horizontal
        bottom.spacing = 6
        bottom.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let toggle = makeUtilityButton(title: mode == .letters ? "123" : "ABC", width: 52, action: #selector(toggleSymbols))
        let mic = makeUtilityIconButton(systemName: "mic", width: 44, action: #selector(switchToVoice), upAction: nil)
        let space = makeUtilityButton(title: "space", width: nil, action: #selector(spaceTapped))
        let dot = makeUtilityButton(title: ".", width: 38, action: #selector(dotTapped))
        let enter = makeUtilityIconButton(systemName: "return", width: 54, action: #selector(enterTapped), upAction: nil)

        bottom.addArrangedSubview(toggle)
        bottom.addArrangedSubview(mic)
        bottom.addArrangedSubview(space)
        bottom.addArrangedSubview(dot)
        bottom.addArrangedSubview(enter)
        keysContainer.addArrangedSubview(bottom)
        applyKeyColors()
        updateSuggestions()
    }

    private func makeCharKey(_ key: String) -> UIButton {
        let btn = UIButton(type: .system)
        btn.layer.cornerRadius = 5.5
        btn.layer.shadowColor = UIColor.black.cgColor
        btn.layer.shadowOffset = CGSize(width: 0, height: 1)
        btn.layer.shadowRadius = 0
        btn.layer.shadowOpacity = 0.32
        btn.translatesAutoresizingMaskIntoConstraints = false
        if key == "SHIFT" {
            btn.tag = 1
            let name = isCapsLocked ? "capslock.fill" : (isShifted ? "shift.fill" : "shift")
            btn.setImage(UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .regular)), for: .normal)
            btn.addTarget(self, action: #selector(shiftTapped), for: .touchUpInside)
        } else if key == "BACK" {
            btn.tag = 1
            btn.setImage(UIImage(systemName: "delete.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .regular)), for: .normal)
            btn.addTarget(self, action: #selector(backspaceDown), for: .touchDown)
            btn.addTarget(self, action: #selector(backspaceUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        } else {
            let label = (mode == .letters && (isShifted || isCapsLocked)) ? key.uppercased() : key
            btn.setTitle(label, for: .normal)
            btn.titleLabel?.font = UIFont.systemFont(ofSize: 22.5, weight: .regular)
            btn.addTarget(self, action: #selector(charKeyTapped(_:)), for: .touchDown)
        }
        return btn
    }

    // MARK: - Theme

    private func applyTheme() {
        let dark = traitCollection.userInterfaceStyle == .dark
        let fg = dark ? UIColor.white : UIColor(white: 0.08, alpha: 1)
        let fgInv = dark ? UIColor(white: 0.08, alpha: 1) : UIColor.white
        let muted = dark ? UIColor(white: 0.68, alpha: 1) : UIColor(white: 0.38, alpha: 1)
        let utilBg = dark ? UIColor(white: 0.25, alpha: 0.92) : UIColor(white: 1.0, alpha: 0.95)

        // Seamless edge-to-edge match with iPhone's native keyboard backdrop
        view.backgroundColor = .clear
        inputView?.backgroundColor = .clear
        voiceContainer.backgroundColor = .clear
        keysContainer.backgroundColor = .clear

        headerMark.tint = fg
        headerLabel.textColor = fg
        micButton.backgroundColor = fg
        micIconView.tintColor = fgInv
        waveformView.barColor = fgInv
        bouncingDotsView.dotColor = fgInv
        pulseRing.layer.borderColor = fg.withAlphaComponent(0.45).cgColor
        statusLabel.textColor = muted
        actionPill.backgroundColor = fg
        actionPill.setTitleColor(fgInv, for: .normal)

        for case let btn as UIButton in bottomBar.arrangedSubviews {
            btn.backgroundColor = utilBg
            btn.setTitleColor(fg, for: .normal)
            btn.tintColor = fg
        }
        applyKeyColors()
    }

    private func applyKeyColors() {
        let dark = traitCollection.userInterfaceStyle == .dark
        let fg = dark ? UIColor.white : UIColor.black
        let keyBg = dark ? UIColor(red: 0.42, green: 0.42, blue: 0.44, alpha: 1.0) : UIColor.white
        let specBg = dark ? UIColor(red: 0.26, green: 0.26, blue: 0.28, alpha: 1.0) : UIColor(red: 0.675, green: 0.702, blue: 0.749, alpha: 1.0)
        let shadowAlpha: Float = dark ? 0.55 : 0.34
        for case let row as UIStackView in keysContainer.arrangedSubviews {
            for case let btn as UIButton in row.arrangedSubviews {
                btn.backgroundColor = btn.tag == 1 ? specBg : keyBg
                btn.setTitleColor(fg, for: .normal)
                btn.tintColor = fg
                btn.layer.shadowOpacity = shadowAlpha
            }
        }
        for case let btn as UIButton in bottomBar.arrangedSubviews {
            btn.backgroundColor = btn.tag == 1 ? specBg : keyBg
            btn.setTitleColor(fg, for: .normal)
            btn.tintColor = fg
            btn.layer.shadowOpacity = shadowAlpha
        }
        let divColor = dark ? UIColor(white: 1.0, alpha: 0.16) : UIColor(white: 0.0, alpha: 0.14)
        for btn in suggestionButtons {
            btn.setTitleColor(fg, for: .normal)
        }
        for div in suggestionDividers {
            div.backgroundColor = divColor
        }
    }

    private func updateModeUI() {
        heightConstraint?.constant = mode == .voice ? 274 : 312
        let target = mode == .voice ? voiceContainer : keysContainer
        let other = mode == .voice ? keysContainer : voiceContainer
        if mode != .voice {
            rebuildKeyRows()
        }
        other.isHidden = true
        other.alpha = 1
        target.isHidden = false
        target.alpha = 0
        target.transform = CGAffineTransform(scaleX: 0.97, y: 0.97).translatedBy(x: 0, y: 6)
        UIView.animate(
            withDuration: 0.24,
            delay: 0,
            usingSpringWithDamping: 0.84,
            initialSpringVelocity: 0.4,
            options: [.allowUserInteraction, .curveEaseOut]
        ) {
            target.alpha = 1
            target.transform = .identity
        }
    }

    private func animateTap(_ view: UIView, scale: CGFloat = 0.92) {
        view.transform = CGAffineTransform(scaleX: scale, y: scale)
        UIView.animate(
            withDuration: 0.26,
            delay: 0,
            usingSpringWithDamping: 0.56,
            initialSpringVelocity: 0.5,
            options: [.allowUserInteraction]
        ) {
            view.transform = .identity
        }
    }

    private func setStatus(_ text: String, color: UIColor) {
        if statusLabel.text == text && statusLabel.textColor == color { return }
        UIView.transition(
            with: statusLabel,
            duration: 0.16,
            options: [.transitionCrossDissolve, .allowUserInteraction]
        ) {
            self.statusLabel.text = text
            self.statusLabel.textColor = color
        }
    }

    // MARK: - Voice State Sync

    private func refreshVoiceState() {
        // Match Windows Rewrite mode, debounced 0.85s so iPhone users can double-tap and drag selection handles
        if waitingForRewriteSelection && dictateMode == .rewrite && captureState == .idle {
            let now = Date().timeIntervalSince1970
            let selected = (textDocumentProxy.selectedText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !selected.isEmpty {
                if selected != pendingRewriteSelection {
                    pendingRewriteSelection = selected
                    pendingRewriteChangedAt = now
                } else if now - pendingRewriteChangedAt >= 0.85 {
                    waitingForRewriteSelection = false
                    pendingRewriteSelection = ""
                    rewriteSelectedText = selected
                    captureError = nil
                    micHaptic.impactOccurred()
                    beginRewriteCapture()
                }
            } else {
                pendingRewriteSelection = ""
                if now - waitingForRewriteStartedAt >= 12.0 {
                    waitingForRewriteSelection = false
                    captureError = nil
                }
            }
        }

        let token = (shared?.string(forKey: SharedConfig.keyToken) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let signedIn = !token.isEmpty

        actionPill.isHidden = signedIn
        let isBusy = captureState == .starting || captureState == .listening || captureState == .transcribing || waitingForRewriteSelection
        cancelPill.isHidden = !isBusy
        headerModeStack.isHidden = isBusy || !signedIn
        updateModePillsAndColors()

        let outlineMic = UIImage(systemName: "mic", withConfiguration: UIImage.SymbolConfiguration(pointSize: 30, weight: .medium))

        switch captureState {
        case .starting:
            micIconView.isHidden = false
            micIconView.image = outlineMic
            waveformView.isHidden = true
            bouncingDotsView.isHidden = true
            bouncingDotsView.stopAnimating()
            tickView.isHidden = true
            setStatus("Starting mic\u{2026}", color: isDark ? UIColor(white: 0.72, alpha: 1) : UIColor(white: 0.35, alpha: 1))
            animatePulse(active: true)
        case .listening:
            micIconView.isHidden = true
            waveformView.isHidden = false
            bouncingDotsView.isHidden = true
            bouncingDotsView.stopAnimating()
            tickView.isHidden = true
            waveformView.update(level: captureLevel, listening: true)
            let elapsed = max(0, Int(Date().timeIntervalSince1970 - captureStartedAt))
            let remaining = max(0, SharedConfig.maxDurationSec - elapsed)
            if remaining <= 60 {
                setStatus("Listening \u{00B7} \(remaining)s left", color: .systemOrange)
            } else {
                setStatus("Listening \u{00B7} \(elapsed)s", color: isDark ? UIColor(white: 0.72, alpha: 1) : UIColor(white: 0.35, alpha: 1))
            }
            animatePulse(active: true)
        case .transcribing:
            micIconView.isHidden = true
            waveformView.isHidden = true
            tickView.isHidden = true
            bouncingDotsView.isHidden = false
            bouncingDotsView.startAnimating()
            setStatus("Cleaning up\u{2026}", color: isDark ? UIColor(white: 0.72, alpha: 1) : UIColor(white: 0.35, alpha: 1))
            animatePulse(active: false)
        case .done:
            micIconView.isHidden = true
            waveformView.isHidden = true
            bouncingDotsView.isHidden = true
            bouncingDotsView.stopAnimating()
            if tickView.isHidden {
                tickView.isHidden = false
                tickView.transform = CGAffineTransform(scaleX: 0.6, y: 0.6)
                tickView.alpha = 0
                UIView.animate(
                    withDuration: 0.28,
                    delay: 0,
                    usingSpringWithDamping: 0.62,
                    initialSpringVelocity: 0.5,
                    options: [.allowUserInteraction]
                ) {
                    self.tickView.transform = .identity
                    self.tickView.alpha = 1
                }
            }
            setStatus("Inserted", color: UIColor(red: 0.06, green: 0.73, blue: 0.51, alpha: 1.0))
            animatePulse(active: false)
        case .idle:
            micIconView.isHidden = false
            micIconView.image = outlineMic
            waveformView.isHidden = true
            bouncingDotsView.isHidden = true
            bouncingDotsView.stopAnimating()
            tickView.isHidden = true
            if let err = captureError, !err.isEmpty {
                setStatus(err, color: .systemRed)
            } else if !signedIn {
                setStatus("Sign in to dictate", color: isDark ? UIColor(white: 0.65, alpha: 1) : UIColor(white: 0.42, alpha: 1))
            } else if dictateMode == .translate {
                let lang = configuredTranslateLanguage()
                let blue = isDark ? UIColor(red: 0.58, green: 0.77, blue: 0.99, alpha: 1) : UIColor(red: 0.15, green: 0.39, blue: 0.92, alpha: 1)
                setStatus("Tap to translate \u{2192} \(lang)", color: blue)
            } else if waitingForRewriteSelection {
                let violet = isDark ? UIColor(red: 0.77, green: 0.71, blue: 0.99, alpha: 1) : UIColor(red: 0.43, green: 0.16, blue: 0.85, alpha: 1)
                let msg = pendingRewriteSelection.isEmpty ? "Select text to rewrite" : "Hold still to start\u{2026}"
                setStatus(msg, color: violet)
            } else if dictateMode == .rewrite {
                let violet = isDark ? UIColor(red: 0.77, green: 0.71, blue: 0.99, alpha: 1) : UIColor(red: 0.43, green: 0.16, blue: 0.85, alpha: 1)
                setStatus("Tap & speak edit for selection", color: violet)
            } else {
                setStatus("Tap to dictate", color: isDark ? UIColor(white: 0.65, alpha: 1) : UIColor(white: 0.42, alpha: 1))
            }
            animatePulse(active: waitingForRewriteSelection)
        }
    }

    private func animatePulse(active: Bool) {
        if active {
            if pulseRing.layer.animation(forKey: "pulse") == nil {
                pulseRing.alpha = 0.7
                let scale = CABasicAnimation(keyPath: "transform.scale")
                scale.fromValue = 0.94
                scale.toValue = 1.18
                let fade = CABasicAnimation(keyPath: "opacity")
                fade.fromValue = 0.7
                fade.toValue = 0.0
                let grp = CAAnimationGroup()
                grp.animations = [scale, fade]
                grp.duration = 1.15
                grp.repeatCount = .infinity
                pulseRing.layer.add(grp, forKey: "pulse")
            }
        } else {
            pulseRing.layer.removeAnimation(forKey: "pulse")
            pulseRing.alpha = 0
        }
    }

    // MARK: - Actions

    @objc private func micTapped() {
        if isHapticsEnabled { micHaptic.impactOccurred() }
        animateTap(micButton, scale: 0.88)
        guard let shared = shared else {
            captureError = "Enable Full Access in Settings"
            refreshVoiceState()
            return
        }
        let token = (shared.string(forKey: SharedConfig.keyToken) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if token.isEmpty {
            openHostApp("verbatim://signin")
            return
        }
        captureError = nil
        doneResetTimer?.invalidate()
        doneResetTimer = nil
        switch captureState {
        case .listening:
            stopAndTranscribeInKeyboard()
        case .starting, .transcribing:
            return
        case .idle, .done:
            if dictateMode == .rewrite {
                let selected = (textDocumentProxy.selectedText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if selected.isEmpty {
                    waitingForRewriteSelection = true
                    waitingForRewriteStartedAt = Date().timeIntervalSince1970
                    pendingRewriteSelection = ""
                    pendingRewriteChangedAt = 0
                    captureError = nil
                    refreshVoiceState()
                    return
                }
                waitingForRewriteSelection = false
                pendingRewriteSelection = ""
                rewriteSelectedText = selected
            } else {
                waitingForRewriteSelection = false
                rewriteSelectedText = ""
            }
            beginRewriteCapture()
        }
    }

    private func beginRewriteCapture() {
        pcmBuffer.removeAll(keepingCapacity: true)
        captureLevel = 0
        captureState = .starting
        if webCapture.isReady {
            pendingStart = false
            beginWebCapture()
        } else {
            pendingStart = true
        }
        refreshVoiceState()
    }

    private func beginWebCapture() {
        userRequestedStop = false
        captureStartedAt = Date().timeIntervalSince1970
        webCapture.start()
    }

    private func stopAndTranscribeInKeyboard() {
        userRequestedStop = true
        webCapture.stop()
        let pcm = pcmBuffer
        pcmBuffer.removeAll(keepingCapacity: false)
        captureLevel = 0

        // Require at least ~0.15s of 16 kHz mono Int16 PCM (4,800 bytes)
        guard pcm.count >= 4800 else {
            captureState = .idle
            captureError = "Too short, try speaking longer"
            refreshVoiceState()
            return
        }
        guard let shared = shared else {
            captureState = .idle
            captureError = "Enable Full Access in Settings"
            refreshVoiceState()
            return
        }
        let token = (shared.string(forKey: SharedConfig.keyToken) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if token.isEmpty {
            captureState = .idle
            captureError = "Sign in to dictate"
            refreshVoiceState()
            return
        }
        let deviceId = (shared.string(forKey: SharedConfig.keyDeviceId) ?? "ios-keyboard").trimmingCharacters(in: .whitespacesAndNewlines)
        let manualTerms = shared.string(forKey: SharedConfig.keyManualTerms) ?? "[]"
        let wav = makeWavData(from: pcm)

        captureState = .transcribing
        refreshVoiceState()
        uploadAudio(data: wav, token: token, deviceId: deviceId.isEmpty ? "ios-keyboard" : deviceId, manualTerms: manualTerms)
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
        guard let url = URL(string: SharedConfig.workerURL) else {
            captureState = .idle
            captureError = "Invalid server URL"
            refreshVoiceState()
            return
        }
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
        append("\r\n--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"language\"\r\n\r\n")
        append("en")
        let regionCode = (Locale.current.regionCode ?? "").uppercased()
        if !regionCode.isEmpty {
            append("\r\n--\(boundary)\r\n")
            append("Content-Disposition: form-data; name=\"user_region\"\r\n\r\n")
            append(regionCode == "GB" ? "UK" : regionCode)
        }
        let activeTranslateLang = activeTranslateLanguage()
        if let activeTranslateLang = activeTranslateLang {
            append("\r\n--\(boundary)\r\n")
            append("Content-Disposition: form-data; name=\"translate_to\"\r\n\r\n")
            append(activeTranslateLang)
        }
        let activeRewriteTarget = dictateMode == .rewrite ? rewriteSelectedText : ""
        if !activeRewriteTarget.isEmpty {
            append("\r\n--\(boundary)\r\n")
            append("Content-Disposition: form-data; name=\"rewrite_text\"\r\n\r\n")
            append(activeRewriteTarget)
        }
        append("\r\n--\(boundary)--\r\n")
        req.httpBody = body

        uploadTask?.cancel()
        uploadTask = URLSession.shared.dataTask(with: req) { [weak self] respData, resp, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.uploadTask = nil
                self.captureState = .idle
                if let err = err {
                    if (err as NSError).code == NSURLErrorCancelled {
                        self.refreshVoiceState()
                        return
                    }
                    self.captureError = "Network: \(String(err.localizedDescription.prefix(48)))"
                    self.refreshVoiceState()
                    return
                }
                guard let http = resp as? HTTPURLResponse else {
                    self.captureError = "No server response"
                    self.refreshVoiceState()
                    return
                }
                guard (200..<300).contains(http.statusCode) else {
                    self.captureError = self.extractErrorMessage(from: respData, status: http.statusCode)
                    self.refreshVoiceState()
                    return
                }
                guard let respData = respData,
                      let json = try? JSONSerialization.jsonObject(with: respData) as? [String: Any],
                      let text = (json["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) else {
                    self.captureError = "Bad server response (\(http.statusCode))"
                    self.refreshVoiceState()
                    return
                }
                if text.isEmpty {
                    self.captureError = "Nothing heard"
                    self.captureState = .idle
                } else {
                    let addSpace = self.shared?.bool(forKey: SharedConfig.keyTrailingSpace) ?? false
                    self.textDocumentProxy.insertText(addSpace ? text + " " : text)
                    let durationSec = max(1.0, Double(data.count) / 32000.0)
                    let verifiedTerms = (json["verified_terms"] as? [String]) ?? []
                    let rawText = (json["raw_text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    self.syncKeyboardDictationToCloud(
                        text: text,
                        rawText: rawText,
                        translatedTo: activeTranslateLang,
                        verifiedTerms: verifiedTerms,
                        durationSec: durationSec,
                        wavData: data,
                        token: token,
                        deviceId: deviceId
                    )
                    self.captureState = .done
                    self.doneResetTimer?.invalidate()
                    self.doneResetTimer = Timer.scheduledTimer(withTimeInterval: 0.85, repeats: false) { [weak self] _ in
                        guard let self = self, self.captureState == .done else { return }
                        self.captureState = .idle
                        self.refreshVoiceState()
                    }
                }
                self.refreshVoiceState()
            }
        }
        uploadTask?.resume()
    }

    private static let translateCodeMap: [String: String] = [
        "Spanish (Spain)": "ES",
        "Spanish (Latin America)": "ES",
        "French": "FR",
        "German": "DE",
        "Italian": "IT",
        "Portuguese (Brazil)": "PT",
        "Portuguese (Portugal)": "PT",
        "Dutch": "NL",
        "Polish": "PL",
        "Japanese": "JA",
        "Korean": "KO",
        "Mandarin (Simplified)": "ZH",
        "Mandarin (Traditional, Taiwan)": "繁",
        "Cantonese (Traditional, Hong Kong)": "粵",
        "Arabic": "AR",
        "Hindi": "HI",
    ]

    private func configuredTranslateLanguage() -> String {
        let raw = (shared?.string(forKey: SharedConfig.keyTranslateLanguage) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? "Spanish (Spain)" : raw
    }

    private func activeTranslateLanguage() -> String? {
        guard dictateMode == .translate else { return nil }
        return configuredTranslateLanguage()
    }

    private func updateModePillsAndColors() {
        let dark = traitCollection.userInterfaceStyle == .dark
        let lang = configuredTranslateLanguage()
        let code = Self.translateCodeMap[lang] ?? "ES"
        translatePill.setTitle(" \(code)", for: .normal)

        let neutralBg = dark ? UIColor(white: 1.0, alpha: 0.10) : UIColor(white: 1.0, alpha: 0.85)
        let neutralBorder = dark ? UIColor(white: 1.0, alpha: 0.18) : UIColor(white: 0.0, alpha: 0.14)
        let neutralFg = dark ? UIColor(white: 0.82, alpha: 1.0) : UIColor(white: 0.25, alpha: 1.0)

        let blue = dark ? UIColor(red: 0.58, green: 0.77, blue: 0.99, alpha: 1) : UIColor(red: 0.15, green: 0.39, blue: 0.92, alpha: 1)
        let violet = dark ? UIColor(red: 0.77, green: 0.71, blue: 0.99, alpha: 1) : UIColor(red: 0.43, green: 0.16, blue: 0.85, alpha: 1)

        if dictateMode == .translate {
            translatePill.setTitleColor(blue, for: .normal)
            translatePill.tintColor = blue
            translatePill.backgroundColor = blue.withAlphaComponent(dark ? 0.18 : 0.12)
            translatePill.layer.borderColor = blue.withAlphaComponent(0.42).cgColor
        } else {
            translatePill.setTitleColor(neutralFg, for: .normal)
            translatePill.tintColor = neutralFg
            translatePill.backgroundColor = neutralBg
            translatePill.layer.borderColor = neutralBorder.cgColor
        }

        if dictateMode == .rewrite {
            rewritePill.setTitleColor(violet, for: .normal)
            rewritePill.tintColor = violet
            rewritePill.backgroundColor = violet.withAlphaComponent(dark ? 0.18 : 0.12)
            rewritePill.layer.borderColor = violet.withAlphaComponent(0.42).cgColor
        } else {
            rewritePill.setTitleColor(neutralFg, for: .normal)
            rewritePill.tintColor = neutralFg
            rewritePill.backgroundColor = neutralBg
            rewritePill.layer.borderColor = neutralBorder.cgColor
        }

        let fg = dark ? UIColor.white : UIColor(white: 0.08, alpha: 1)
        let fgInv = dark ? UIColor(white: 0.08, alpha: 1) : UIColor.white
        if dictateMode == .translate {
            micButton.backgroundColor = dark ? UIColor(red: 0.38, green: 0.65, blue: 0.98, alpha: 1) : UIColor(red: 0.15, green: 0.39, blue: 0.92, alpha: 1)
            micIconView.tintColor = fgInv
            waveformView.barColor = fgInv
            bouncingDotsView.dotColor = fgInv
            pulseRing.layer.borderColor = blue.withAlphaComponent(0.55).cgColor
        } else if dictateMode == .rewrite {
            micButton.backgroundColor = dark ? UIColor(red: 0.65, green: 0.55, blue: 0.98, alpha: 1) : UIColor(red: 0.49, green: 0.23, blue: 0.93, alpha: 1)
            micIconView.tintColor = fgInv
            waveformView.barColor = fgInv
            bouncingDotsView.dotColor = fgInv
            pulseRing.layer.borderColor = violet.withAlphaComponent(0.55).cgColor
        } else {
            micButton.backgroundColor = fg
            micIconView.tintColor = fgInv
            waveformView.barColor = fgInv
            bouncingDotsView.dotColor = fgInv
            pulseRing.layer.borderColor = fg.withAlphaComponent(0.45).cgColor
        }
    }

    @objc private func translatePillTapped() {
        keyHaptic.impactOccurred()
        animateTap(translatePill, scale: 0.92)
        waitingForRewriteSelection = false
        pendingRewriteSelection = ""
        captureError = nil
        dictateMode = dictateMode == .translate ? .dictate : .translate
        refreshVoiceState()
    }

    @objc private func rewritePillTapped() {
        keyHaptic.impactOccurred()
        animateTap(rewritePill, scale: 0.92)
        waitingForRewriteSelection = false
        pendingRewriteSelection = ""
        captureError = nil
        dictateMode = dictateMode == .rewrite ? .dictate : .rewrite
        refreshVoiceState()
    }

    private func syncKeyboardDictationToCloud(text: String, rawText: String?, translatedTo: String?, verifiedTerms: [String], durationSec: Double, wavData: Data, token: String, deviceId: String) {
        let words = text.split { $0.isWhitespace || $0.isNewline }.count
        guard words > 0 else { return }
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        df.timeZone = TimeZone(secondsFromGMT: 0)
        let day = df.string(from: Date())
        let rawDeviceName = UIDevice.current.name.trimmingCharacters(in: .whitespacesAndNewlines)
        // Leave display_name empty when iOS only returns generic "iPhone" so Worker preserves custom labels set in Settings.
        let safeName = (rawDeviceName.isEmpty || rawDeviceName == "iPhone") ? "" : rawDeviceName
        let createdAt = ISO8601DateFormatter().string(from: Date())

        if let statsURL = URL(string: SharedConfig.statsURL) {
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

        if let histURL = URL(string: SharedConfig.historyURL) {
            var req = URLRequest(url: histURL)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue(deviceId, forHTTPHeaderField: "X-Verbatim-Device-Id")
            let entryId = "ios-\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(6))"
            var entry: [String: Any] = [
                "id": entryId,
                "text": text,
                "verified_terms": verifiedTerms,
                "duration_sec": durationSec,
                "device_id": deviceId,
                "device_name": safeName,
                "device_type": "Phone",
                "source": "dictation",
                "created_at": createdAt,
            ]
            if let translatedTo = translatedTo, !translatedTo.isEmpty {
                entry["translated_to"] = translatedTo
            }
            if let rawText = rawText, !rawText.isEmpty {
                entry["raw_text"] = rawText
            }
            let payload: [String: Any] = [
                "action": "upsert",
                "entries": [entry],
            ]
            req.httpBody = try? JSONSerialization.data(withJSONObject: payload)
            URLSession.shared.dataTask(with: req) { _, resp, _ in
                guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return }
                // Upload recorded WAV clip for Cloud Audio Replay (Worker enforces Pro + retention window).
                let encodedId = entryId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? entryId
                guard let audioURL = URL(string: "https://spokenly-gemini-search.nglucas810.workers.dev/v1/sync/audio/\(encodedId)") else { return }
                var audioReq = URLRequest(url: audioURL)
                audioReq.httpMethod = "PUT"
                audioReq.timeoutInterval = 30
                audioReq.setValue("audio/wav", forHTTPHeaderField: "Content-Type")
                audioReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                audioReq.setValue(deviceId, forHTTPHeaderField: "X-Verbatim-Device-Id")
                audioReq.httpBody = wavData
                URLSession.shared.dataTask(with: audioReq).resume()
            }.resume()
        }
    }

    @objc private func cancelTapped() {
        keyHaptic.impactOccurred()
        pendingStart = false
        waitingForRewriteSelection = false
        userRequestedStop = true
        webCapture.stop()
        uploadTask?.cancel()
        uploadTask = nil
        pcmBuffer.removeAll(keepingCapacity: false)
        captureLevel = 0
        captureError = nil
        captureState = .idle
        refreshVoiceState()
    }

    @objc private func signInTapped() {
        openHostApp("verbatim://signin")
    }

    private var isHapticsEnabled: Bool {
        if let val = shared?.object(forKey: SharedConfig.keyHapticsEnabled) as? Bool {
            return val
        }
        return true
    }

    private func triggerKeyHaptic(intensity: CGFloat = 0.72) {
        guard isHapticsEnabled else { return }
        keyHaptic.impactOccurred(intensity: intensity)
        keyHaptic.prepare()
    }

    @objc private func switchToLetters() {
        triggerKeyHaptic()
        mode = .letters
        updateModeUI()
    }

    @objc private func switchToVoice() {
        triggerKeyHaptic()
        mode = .voice
        updateModeUI()
    }

    @objc private func toggleSymbols() {
        triggerKeyHaptic()
        mode = mode == .letters ? .symbols : .letters
        rebuildKeyRows()
    }

    @objc private func shiftTapped() {
        triggerKeyHaptic()
        let now = Date().timeIntervalSince1970
        if now - lastShiftTap < 0.32 {
            isCapsLocked.toggle()
            isShifted = isCapsLocked
        } else {
            isCapsLocked = false
            isShifted.toggle()
        }
        lastShiftTap = now
        rebuildKeyRows()
    }

    @objc private func charKeyTapped(_ sender: UIButton) {
        triggerKeyHaptic(intensity: 0.72)
        animateTap(sender, scale: 0.90)
        guard let title = sender.title(for: .normal) else { return }
        showKeyPopup(for: sender, text: title)
        textDocumentProxy.insertText(title)
        updateSuggestions()
        if mode == .letters && isShifted && !isCapsLocked {
            isShifted = false
            rebuildKeyRows()
        }
    }

    @objc private func spaceTapped() {
        triggerKeyHaptic(intensity: 0.9)
        textDocumentProxy.insertText(" ")
        updateSuggestions()
    }

    @objc private func dotTapped() {
        triggerKeyHaptic(intensity: 0.78)
        textDocumentProxy.insertText(".")
        updateSuggestions()
    }

    @objc private func enterTapped() {
        triggerKeyHaptic(intensity: 1.0)
        textDocumentProxy.insertText("\n")
        updateSuggestions()
    }

    @objc private func backspaceDown() {
        triggerKeyHaptic()
        textDocumentProxy.deleteBackward()
        stopBackspaceRepeat()
        backspaceTimer = Timer.scheduledTimer(withTimeInterval: 0.38, repeats: false) { [weak self] _ in
            self?.backspaceTimer = Timer.scheduledTimer(withTimeInterval: 0.055, repeats: true) { [weak self] _ in
                self?.textDocumentProxy.deleteBackward()
            }
        }
    }

    @objc private func backspaceUp() {
        stopBackspaceRepeat()
    }

    private func stopBackspaceRepeat() {
        backspaceTimer?.invalidate()
        backspaceTimer = nil
    }

    private func openHostApp(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        var responder: UIResponder? = self
        while let current = responder {
            if let app = current as? UIApplication {
                app.open(url, options: [:], completionHandler: nil)
                return
            }
            responder = current.next
        }
    }
}
