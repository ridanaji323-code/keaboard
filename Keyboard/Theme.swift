import UIKit

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

enum BGMode: Int { case rgb = 0, solid = 1, gradient = 2 }

enum Palette {
    static let solids: [UIColor] = ([0x000000, 0x0A1630, 0x2A0A3A, 0x3A0A0A,
                                     0x0A2A12, 0x222222, 0x003B46, 0x4A2C00] as [UInt32])
        .map { UIColor(hex: $0) }

    static let gradients: [[UIColor]] = ([
        [0xFF0080, 0x7928CA], [0x00C6FF, 0x0072FF], [0x11998E, 0x38EF7D], [0xFF512F, 0xDD2476],
        [0xF7971E, 0xFFD200], [0x000000, 0x434343], [0x0F2027, 0x2C5364], [0x8E2DE2, 0x4A00E0]
    ] as [[UInt32]]).map { pair in pair.map { UIColor(hex: $0) } }
}

final class Settings {
    static let shared = Settings()
    private let d = UserDefaults.standard

    var mode: BGMode {
        get { BGMode(rawValue: d.integer(forKey: "bgMode")) ?? .rgb }
        set { d.set(newValue.rawValue, forKey: "bgMode") }
    }
    var preset: Int {
        get { d.integer(forKey: "preset") }
        set { d.set(newValue, forKey: "preset") }
    }
    var rgbKeys: Bool {
        get { d.object(forKey: "rgbKeys") == nil ? true : d.bool(forKey: "rgbKeys") }
        set { d.set(newValue, forKey: "rgbKeys") }
    }
    var speed: Float {
        get { d.object(forKey: "speed") == nil ? 1.0 : d.float(forKey: "speed") }
        set { d.set(newValue, forKey: "speed") }
    }
    var lang: Int {
        get { d.integer(forKey: "lang") }
        set { d.set(newValue, forKey: "lang") }
    }
}

final class BackgroundView: UIView {
    private let grad = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.addSublayer(grad)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        grad.frame = bounds
        CATransaction.commit()
    }

    func apply(mode: BGMode, preset: Int, phase: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        switch mode {
        case .rgb:
            grad.startPoint = CGPoint(x: 0, y: 0.5)
            grad.endPoint = CGPoint(x: 1, y: 0.5)
            grad.colors = (0...6).map { (i: Int) -> CGColor in
                let h = (phase + CGFloat(i) / 6).truncatingRemainder(dividingBy: 1)
                return UIColor(hue: h, saturation: 0.9, brightness: 0.45, alpha: 1).cgColor
            }
        case .solid:
            let c = Palette.solids[preset % Palette.solids.count].cgColor
            grad.colors = [c, c]
        case .gradient:
            grad.startPoint = CGPoint(x: 0, y: 0)
            grad.endPoint = CGPoint(x: 1, y: 1)
            grad.colors = Palette.gradients[preset % Palette.gradients.count].map { $0.cgColor }
        }
        CATransaction.commit()
    }
}

final class KeyButton: UIButton {
    var onTap: (() -> Void)?
    var repeating = false
    var baseColor = UIColor(white: 0, alpha: 0.45) {
        didSet { backgroundColor = baseColor }
    }
    private var delayTimer: Timer?
    private var repeatTimer: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 7
        layer.borderWidth = 1.5
        layer.borderColor = UIColor.white.withAlphaComponent(0.4).cgColor
        backgroundColor = baseColor
        setTitleColor(.white, for: .normal)
        titleLabel?.font = .systemFont(ofSize: 20, weight: .medium)
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.6
        addTarget(self, action: #selector(pressDown), for: .touchDown)
        addTarget(self, action: #selector(pressUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        addTarget(self, action: #selector(tapInside), for: .touchUpInside)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func pressDown() {
        backgroundColor = UIColor(white: 0.35, alpha: 0.85)
        if repeating {
            onTap?()
            delayTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
                self?.repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.07, repeats: true) { [weak self] _ in
                    self?.onTap?()
                }
            }
        }
    }

    @objc private func pressUp() {
        backgroundColor = baseColor
        delayTimer?.invalidate(); delayTimer = nil
        repeatTimer?.invalidate(); repeatTimer = nil
    }

    @objc private func tapInside() {
        if !repeating { onTap?() }
    }
}
