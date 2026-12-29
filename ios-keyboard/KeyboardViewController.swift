import UIKit

// MARK: - Shared Constants (App Group + Darwin Notifications)

private enum SharedConfig {
    static let appGroup = "group.5c5429a7b5380beb.1"

    static let keyToken = "session_token"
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

    // Voice UI
    private let headerMark = VerbatimMarkView()
    private let headerLabel = UILabel()
    private let cancelPill = UIButton(type: .system)
    private let micOuter = UIView()
    private let pulseRing = UIView()
    private let micButton = UIButton(type: .custom)
    private let micIconView = UIImageView()
    private let waveformView = WaveformView()
    private let statusLabel = UILabel()
    private let actionPill = UIButton(type: .system)
    private let bottomBar = UIStackView()

    private let shared = UserDefaults(suiteName: SharedConfig.appGroup)
    private var lastHandledResult = ""
    private let keyHaptic = UIImpactFeedbackGenerator(style: .light)
    private let micHaptic = UIImpactFeedbackGenerator(style: .medium)

    private var isDark: Bool {
        if let val = shared?.object(forKey: SharedConfig.keyIsDark) as? Bool {
            return val
        }
        return traitCollection.userInterfaceStyle == .dark
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupLayout()
        registerDarwinObserver()
        applyTheme()
        refreshVoiceState()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            self?.refreshVoiceState()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        pollTimer?.invalidate()
        pollTimer = nil
        stopBackspaceRepeat()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if pollTimer == nil {
            pollTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
                self?.refreshVoiceState()
            }
        }
        applyTheme()
        refreshVoiceState()
    }

    deinit {
        pollTimer?.invalidate()
        stopBackspaceRepeat()
        CFNotificationCenterRemoveEveryObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque()
        )
    }

    private func registerDarwinObserver() {
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            observer,
            { _, observer, _, _, _ in
                guard let observer = observer else { return }
                let vc = Unmanaged<KeyboardViewController>.fromOpaque(observer).takeUnretainedValue()
                DispatchQueue.main.async {
                    vc.refreshVoiceState()
                }
            },
            SharedConfig.notifyUpdated,
            nil,
            .deliverImmediately
        )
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

        let brandStack = UIStackView(arrangedSubviews: [headerMark, headerLabel])
        brandStack.axis = .horizontal
        brandStack.spacing = 6
        brandStack.alignment = .center
        brandStack.translatesAutoresizingMaskIntoConstraints = false

        header.addSubview(brandStack)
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

        let micConfig = UIImage.SymbolConfiguration(pointSize: 30, weight: .semibold)
        micIconView.image = UIImage(systemName: "mic.fill", withConfiguration: micConfig)
        micIconView.contentMode = .scaleAspectFit
        micIconView.isUserInteractionEnabled = false
        micIconView.translatesAutoresizingMaskIntoConstraints = false
        micButton.addSubview(micIconView)

        waveformView.isHidden = true
        waveformView.isUserInteractionEnabled = false
        waveformView.translatesAutoresizingMaskIntoConstraints = false
        micButton.addSubview(waveformView)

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

    private func makeUtilityButton(title: String, width: CGFloat?, action: Selector) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(title, for: .normal)
        btn.titleLabel?.font = pjsFont(size: 14, weight: "Medium")
        btn.layer.cornerRadius = 8
        btn.addTarget(self, action: action, for: .touchUpInside)
        btn.translatesAutoresizingMaskIntoConstraints = false
        if let width = width {
            btn.widthAnchor.constraint(equalToConstant: width).isActive = true
        }
        return btn
    }

    private func makeUtilityIconButton(systemName: String, width: CGFloat, action: Selector, upAction: Selector?) -> UIButton {
        let btn = UIButton(type: .system)
        let cfg = UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        btn.setImage(UIImage(systemName: systemName, withConfiguration: cfg), for: .normal)
        btn.layer.cornerRadius = 8
        btn.addTarget(self, action: action, for: upAction == nil ? .touchUpInside : .touchDown)
        if let upAction = upAction {
            btn.addTarget(self, action: upAction, for: [.touchUpInside, .touchUpOutside, .touchCancel])
        }
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.widthAnchor.constraint(equalToConstant: width).isActive = true
        return btn
    }

    // MARK: - ABC & Symbols Rows

    private func rebuildKeyRows() {
        keysContainer.arrangedSubviews.forEach {
            keysContainer.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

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
        let mic = makeUtilityIconButton(systemName: "mic.fill", width: 44, action: #selector(switchToVoice), upAction: nil)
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
    }

    private func makeCharKey(_ key: String) -> UIButton {
        let btn = UIButton(type: .system)
        btn.layer.cornerRadius = 6
        btn.translatesAutoresizingMaskIntoConstraints = false
        if key == "SHIFT" {
            btn.tag = 1
            let name = isCapsLocked ? "capslock.fill" : (isShifted ? "shift.fill" : "shift")
            btn.setImage(UIImage(systemName: name), for: .normal)
            btn.addTarget(self, action: #selector(shiftTapped), for: .touchUpInside)
        } else if key == "BACK" {
            btn.tag = 1
            btn.setImage(UIImage(systemName: "delete.left"), for: .normal)
            btn.addTarget(self, action: #selector(backspaceDown), for: .touchDown)
            btn.addTarget(self, action: #selector(backspaceUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        } else {
            let label = (mode == .letters && (isShifted || isCapsLocked)) ? key.uppercased() : key
            btn.setTitle(label, for: .normal)
            btn.titleLabel?.font = pjsFont(size: 20, weight: "Regular")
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
        let fg = dark ? UIColor.white : UIColor(white: 0.08, alpha: 1)
        let keyBg = dark ? UIColor(white: 0.34, alpha: 0.92) : UIColor(white: 1.0, alpha: 0.98)
        let specBg = dark ? UIColor(white: 0.22, alpha: 0.90) : UIColor(white: 0.72, alpha: 0.78)
        for case let row as UIStackView in keysContainer.arrangedSubviews {
            for case let btn as UIButton in row.arrangedSubviews {
                btn.backgroundColor = btn.tag == 1 ? specBg : keyBg
                btn.setTitleColor(fg, for: .normal)
                btn.tintColor = fg
            }
        }
    }

    private func updateModeUI() {
        voiceContainer.isHidden = mode != .voice
        keysContainer.isHidden = mode == .voice
        if mode != .voice {
            rebuildKeyRows()
        }
    }

    // MARK: - Voice State Sync

    private func isMicWarm() -> Bool {
        guard let shared = shared else { return false }
        let warm = shared.bool(forKey: SharedConfig.keyMicWarm)
        let hb = shared.double(forKey: SharedConfig.keyHeartbeat)
        return warm && (Date().timeIntervalSince1970 - hb) < 3.5
    }

    private func refreshVoiceState() {
        guard let shared = shared else { return }

        // Deliver completed transcription immediately
        if let result = shared.string(forKey: SharedConfig.keyResult), !result.isEmpty, result != lastHandledResult {
            lastHandledResult = result
            let addSpace = shared.bool(forKey: SharedConfig.keyTrailingSpace)
            textDocumentProxy.insertText(addSpace ? result + " " : result)
            shared.removeObject(forKey: SharedConfig.keyResult)
            shared.set("idle", forKey: SharedConfig.keyState)
            shared.synchronize()
        }

        let token = (shared.string(forKey: SharedConfig.keyToken) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let signedIn = !token.isEmpty
        var state = shared.string(forKey: SharedConfig.keyState) ?? "idle"
        if (state == "listening" || state == "transcribing") && !isMicWarm() {
            state = "idle"
            shared.set("idle", forKey: SharedConfig.keyState)
            shared.set(false, forKey: SharedConfig.keyMicWarm)
            shared.synchronize()
        }

        actionPill.isHidden = signedIn
        cancelPill.isHidden = state != "listening"

        if state == "listening" {
            micIconView.isHidden = true
            waveformView.isHidden = false
            let lvl = CGFloat(shared.float(forKey: SharedConfig.keyLevel))
            waveformView.update(level: lvl, listening: true)
            let started = shared.double(forKey: SharedConfig.keyStartedAt)
            let elapsed = max(0, Int(Date().timeIntervalSince1970 - started))
            let remaining = max(0, SharedConfig.maxDurationSec - elapsed)
            if remaining <= 60 {
                statusLabel.text = "Listening \u{00B7} \(remaining)s left"
                statusLabel.textColor = .systemOrange
            } else {
                statusLabel.text = "Listening \u{00B7} \(elapsed)s"
                statusLabel.textColor = isDark ? UIColor(white: 0.72, alpha: 1) : UIColor(white: 0.35, alpha: 1)
            }
            animatePulse(active: true)
        } else if state == "transcribing" {
            micIconView.isHidden = false
            micIconView.image = UIImage(systemName: "ellipsis", withConfiguration: UIImage.SymbolConfiguration(pointSize: 28, weight: .semibold))
            waveformView.isHidden = true
            statusLabel.text = "Transcribing\u{2026}"
            statusLabel.textColor = isDark ? UIColor(white: 0.72, alpha: 1) : UIColor(white: 0.35, alpha: 1)
            animatePulse(active: false)
        } else {
            micIconView.isHidden = false
            micIconView.image = UIImage(systemName: "mic.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 30, weight: .semibold))
            waveformView.isHidden = true
            if let err = shared.string(forKey: SharedConfig.keyError), !err.isEmpty {
                statusLabel.text = err
                statusLabel.textColor = .systemRed
            } else if !signedIn {
                statusLabel.text = "Sign in to dictate"
                statusLabel.textColor = isDark ? UIColor(white: 0.65, alpha: 1) : UIColor(white: 0.42, alpha: 1)
            } else if isMicWarm() {
                statusLabel.text = "Tap to dictate"
                statusLabel.textColor = isDark ? UIColor(white: 0.65, alpha: 1) : UIColor(white: 0.42, alpha: 1)
            } else {
                statusLabel.text = "Tap to start mic session"
                statusLabel.textColor = isDark ? UIColor(white: 0.65, alpha: 1) : UIColor(white: 0.42, alpha: 1)
            }
            animatePulse(active: false)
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
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        guard let shared = shared else { return }
        let token = (shared.string(forKey: SharedConfig.keyToken) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if token.isEmpty {
            openHostApp("verbatim://signin")
            return
        }
        shared.removeObject(forKey: SharedConfig.keyError)
        let state = shared.string(forKey: SharedConfig.keyState) ?? "idle"
        if state == "listening" {
            shared.set("transcribing", forKey: SharedConfig.keyState)
            shared.synchronize()
            postDarwin(SharedConfig.notifyStop)
        } else if state == "transcribing" {
            return
        } else if isMicWarm() {
            // Stay right inside the current app — no redirect!
            shared.set("listening", forKey: SharedConfig.keyState)
            shared.set(Date().timeIntervalSince1970, forKey: SharedConfig.keyStartedAt)
            shared.synchronize()
            postDarwin(SharedConfig.notifyStart)
        } else {
            // First tap only: wake up the main app's background mic session once
            saveHostReturnTarget(shared)
            shared.set(true, forKey: SharedConfig.keyWakeRequested)
            shared.synchronize()
            openHostApp("verbatim://dictate/start")
        }
        refreshVoiceState()
    }

    private func saveHostReturnTarget(_ shared: UserDefaults) {
        let hostBundleId = (parent?.value(forKey: "_hostBundleID") as? String)
            ?? (value(forKey: "_hostBundleID") as? String)
            ?? ""
        let knownApps: [String: (String, String)] = [
            "com.apple.MobileSMS": ("Messages", "sms://"),
            "com.apple.mobilenotes": ("Notes", "mobilenotes://"),
            "com.apple.mobilemail": ("Mail", "message://"),
            "com.apple.mobilesafari": ("Safari", "x-web-search://"),
            "com.apple.reminders": ("Reminders", "x-apple-reminderkit://"),
            "net.whatsapp.WhatsApp": ("WhatsApp", "whatsapp://"),
            "com.burbn.instagram": ("Instagram", "instagram://"),
            "com.atebits.Tweetie2": ("X", "twitter://"),
            "com.tinyspeck.chatlyio": ("Slack", "slack://"),
            "com.hammerandchisel.discord": ("Discord", "discord://"),
            "ph.telegra.Telegraph": ("Telegram", "tg://"),
            "com.google.Gmail": ("Gmail", "googlegmail://"),
            "com.google.ios.youtube": ("YouTube", "youtube://"),
            "com.openai.chat": ("ChatGPT", "chatgpt://"),
            "com.anthropic.claude": ("Claude", "claude://"),
            "com.reddit.Reddit": ("Reddit", "reddit://"),
            "com.facebook.Messenger": ("Messenger", "fb-messenger://"),
            "com.microsoft.Office.Outlook": ("Outlook", "ms-outlook://"),
            "com.notion.id": ("Notion", "notion://"),
            "md.obsidian": ("Obsidian", "obsidian://"),
            "com.google.GoogleMobile": ("Google", "google://"),
        ]
        if let entry = knownApps[hostBundleId] {
            shared.set(entry.0, forKey: SharedConfig.keyReturnAppName)
            shared.set(entry.1, forKey: SharedConfig.keyReturnAppURL)
        } else {
            shared.removeObject(forKey: SharedConfig.keyReturnAppName)
            shared.removeObject(forKey: SharedConfig.keyReturnAppURL)
        }
    }

    @objc private func cancelTapped() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        shared?.set("idle", forKey: SharedConfig.keyState)
        shared?.synchronize()
        postDarwin(SharedConfig.notifyCancel)
        refreshVoiceState()
    }

    @objc private func signInTapped() {
        openHostApp("verbatim://signin")
    }

    private func triggerKeyHaptic() {
        keyHaptic.impactOccurred()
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
        triggerKeyHaptic()
        guard let title = sender.title(for: .normal) else { return }
        textDocumentProxy.insertText(title)
        if mode == .letters && isShifted && !isCapsLocked {
            isShifted = false
            rebuildKeyRows()
        }
    }

    @objc private func spaceTapped() {
        triggerKeyHaptic()
        textDocumentProxy.insertText(" ")
    }

    @objc private func dotTapped() {
        triggerKeyHaptic()
        textDocumentProxy.insertText(".")
    }

    @objc private func enterTapped() {
        triggerKeyHaptic()
        textDocumentProxy.insertText("\n")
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
