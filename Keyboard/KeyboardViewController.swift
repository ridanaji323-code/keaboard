import UIKit

enum KBLang: Int { case fr = 0, ar = 1 }
enum KBPage { case letters, numbers, symbols }

final class KeyboardViewController: UIInputViewController {

    // Hacker bar: (label, text inserted)
    static let hacker: [(String, String)] = [
        ("TAB", "\t"), ("/", "/"), ("\\", "\\"), ("|", "|"), ("~", "~"), ("`", "`"),
        ("$", "$"), ("#", "#"), ("{", "{"), ("}", "}"), ("[", "["), ("]", "]"),
        ("<", "<"), (">", ">"), (";", ";"), (":", ":"), ("!", "!"), ("@", "@"),
        ("&", "&"), ("*", "*"), ("_", "_"), ("-", "-"), ("=", "="), ("+", "+"),
        ("%", "%"), ("^", "^"), ("(", "("), (")", ")"), ("\"", "\""), ("'", "'"),
        ("&&", "&&"), ("||", "||"), ("->", "->"), ("=>", "=>"), ("../", "../"),
        ("0x", "0x"), ("sudo", "sudo "), ("ssh", "ssh "), ("nmap", "nmap "), ("chmod", "chmod +x ")
    ]

    private let bg = BackgroundView()
    private let root = UIStackView()
    private let toolsRow = UIStackView()
    private let hackerScroll = UIScrollView()
    private let hackerStack = UIStackView()
    private let extraRow = UIStackView()
    private let keysStack = UIStackView()
    private let toast = UILabel()
    private let clipPanel = ClipboardPanel()
    private let settingsPanel = SettingsPanel()

    private var staticKeys: [KeyButton] = []
    private var dynamicKeys: [KeyButton] = []
    private var letterKeys: [(KeyButton, String)] = []
    private weak var shiftButton: KeyButton?

    private var link: CADisplayLink?
    private var phase: CGFloat = 0
    private var tickCount = 0

    private var lang: KBLang = .fr
    private var page: KBPage = .letters
    private var shift = false
    private var capsLock = false
    private var lastShiftTap = Date.distantPast

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        lang = KBLang(rawValue: Settings.shared.lang) ?? .fr
        (view as? UIInputView)?.allowsSelfSizing = true
        view.backgroundColor = .black

        pin(bg, to: view)

        let h = view.heightAnchor.constraint(equalToConstant: 305)
        h.priority = UILayoutPriority(999)
        h.isActive = true

        root.axis = .vertical
        root.spacing = 5
        root.distribution = .fill
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: view.topAnchor, constant: 4),
            root.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -4),
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4)
        ])

        buildTools()
        buildHacker()

        extraRow.axis = .horizontal
        extraRow.distribution = .fillEqually
        extraRow.spacing = 4

        keysStack.axis = .vertical
        keysStack.spacing = 5
        keysStack.distribution = .fillEqually
        keysStack.setContentHuggingPriority(.defaultLow, for: .vertical)

        toolsRow.heightAnchor.constraint(equalToConstant: 34).isActive = true
        hackerScroll.heightAnchor.constraint(equalToConstant: 34).isActive = true
        extraRow.heightAnchor.constraint(equalToConstant: 32).isActive = true

        root.addArrangedSubview(toolsRow)
        root.addArrangedSubview(hackerScroll)
        root.addArrangedSubview(extraRow)
        root.addArrangedSubview(keysStack)

        // Panels (on top of keys)
        for p in [clipPanel, settingsPanel] as [UIView] {
            p.isHidden = true
            pin(p, to: view)
        }
        clipPanel.onClose = { [weak self] in self?.clipPanel.isHidden = true }
        clipPanel.onPick = { [weak self] s in
            self?.textDocumentProxy.insertText(s)
            self?.clipPanel.isHidden = true
        }
        settingsPanel.onClose = { [weak self] in self?.settingsPanel.isHidden = true }

        // Toast
        toast.font = .boldSystemFont(ofSize: 13)
        toast.textColor = .white
        toast.backgroundColor = UIColor(white: 0, alpha: 0.85)
        toast.layer.cornerRadius = 8
        toast.clipsToBounds = true
        toast.textAlignment = .center
        toast.alpha = 0
        toast.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(toast)
        NSLayoutConstraint.activate([
            toast.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toast.topAnchor.constraint(equalTo: view.topAnchor, constant: 40),
            toast.heightAnchor.constraint(equalToConstant: 28)
        ])

        rebuild()

        NotificationCenter.default.addObserver(forName: UIPasteboard.changedNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.capture()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        capture()
        link?.invalidate()
        let l = CADisplayLink(target: self, selector: #selector(tick))
        l.preferredFramesPerSecond = 20
        l.add(to: .main, forMode: .common)
        link = l
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        link?.invalidate()
        link = nil
    }

    private func pin(_ v: UIView, to host: UIView) {
        v.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(v)
        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: host.topAnchor),
            v.bottomAnchor.constraint(equalTo: host.bottomAnchor),
            v.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            v.trailingAnchor.constraint(equalTo: host.trailingAnchor)
        ])
    }

    // MARK: Animation tick

    @objc private func tick() {
        let s = Settings.shared
        phase = (phase + CGFloat(s.speed) * 0.006).truncatingRemainder(dividingBy: 1)
        bg.apply(mode: s.mode, preset: s.preset, phase: phase)

        let w = max(view.bounds.width, 1)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for b in staticKeys + dynamicKeys {
            if s.rgbKeys {
                let x = b.convert(CGPoint(x: b.bounds.midX, y: 0), to: view).x / w
                let hue = (phase + x * 0.8).truncatingRemainder(dividingBy: 1)
                b.layer.borderColor = UIColor(hue: hue, saturation: 1, brightness: 1, alpha: 1).cgColor
            } else {
                b.layer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
            }
        }
        CATransaction.commit()

        tickCount += 1
        if tickCount % 20 == 0 { capture() }
    }

    private func capture() {
        if hasFullAccess { ClipboardStore.shared.capture() }
    }

    // MARK: Top bars

    private func buildTools() {
        toolsRow.axis = .horizontal
        toolsRow.distribution = .fillEqually
        toolsRow.spacing = 5
        let items: [(String, () -> Void)] = [
            ("COPY", { [weak self] in self?.doCopy() }),
            ("CUT", { [weak self] in self?.doCut() }),
            ("PASTE", { [weak self] in self?.doPaste() }),
            ("📋", { [weak self] in self?.showClipboard() }),
            ("🎨", { [weak self] in self?.showSettings() })
        ]
        for (t, a) in items {
            let b = KeyButton()
            b.setTitle(t, for: .normal)
            b.titleLabel?.font = .monospacedSystemFont(ofSize: 13, weight: .bold)
            b.baseColor = UIColor(white: 0.1, alpha: 0.75)
            b.onTap = a
            staticKeys.append(b)
            toolsRow.addArrangedSubview(b)
        }
    }

    private func buildHacker() {
        hackerScroll.showsHorizontalScrollIndicator = false
        hackerScroll.delaysContentTouches = false
        hackerStack.axis = .horizontal
        hackerStack.spacing = 5
        hackerStack.distribution = .fill
        hackerStack.translatesAutoresizingMaskIntoConstraints = false
        hackerScroll.addSubview(hackerStack)
        NSLayoutConstraint.activate([
            hackerStack.topAnchor.constraint(equalTo: hackerScroll.contentLayoutGuide.topAnchor),
            hackerStack.bottomAnchor.constraint(equalTo: hackerScroll.contentLayoutGuide.bottomAnchor),
            hackerStack.leadingAnchor.constraint(equalTo: hackerScroll.contentLayoutGuide.leadingAnchor),
            hackerStack.trailingAnchor.constraint(equalTo: hackerScroll.contentLayoutGuide.trailingAnchor),
            hackerStack.heightAnchor.constraint(equalTo: hackerScroll.frameLayoutGuide.heightAnchor)
        ])
        for (title, ins) in KeyboardViewController.hacker {
            let b = KeyButton()
            b.setTitle(title, for: .normal)
            b.setTitleColor(UIColor(red: 0.2, green: 1, blue: 0.3, alpha: 1), for: .normal)
            b.titleLabel?.font = .monospacedSystemFont(ofSize: 15, weight: .bold)
            b.baseColor = UIColor(red: 0, green: 0.12, blue: 0, alpha: 0.7)
            b.contentEdgeInsets = UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 10)
            b.widthAnchor.constraint(greaterThanOrEqualToConstant: 38).isActive = true
            b.onTap = { [weak self] in self?.textDocumentProxy.insertText(ins) }
            staticKeys.append(b)
            hackerStack.addArrangedSubview(b)
        }
    }

    // MARK: Actions: copy / cut / paste / panels

    private func doCopy() {
        guard hasFullAccess else { flash("Active « Accès complet »"); return }
        if let s = textDocumentProxy.selectedText, !s.isEmpty {
            UIPasteboard.general.string = s
            ClipboardStore.shared.add(s)
            flash("✓ COPY")
        } else {
            flash("حدّد نص أولا")
        }
    }

    private func doCut() {
        guard hasFullAccess else { flash("Active « Accès complet »"); return }
        if let s = textDocumentProxy.selectedText, !s.isEmpty {
            UIPasteboard.general.string = s
            ClipboardStore.shared.add(s)
            textDocumentProxy.deleteBackward()
            flash("✓ CUT")
        } else {
            flash("حدّد نص أولا")
        }
    }

    private func doPaste() {
        guard hasFullAccess else { flash("Active « Accès complet »"); return }
        if let s = UIPasteboard.general.string, !s.isEmpty {
            textDocumentProxy.insertText(s)
        } else {
            flash("Presse-papiers vide")
        }
    }

    private func showClipboard() {
        capture()
        clipPanel.reload()
        clipPanel.isHidden = false
    }

    private func showSettings() {
        settingsPanel.sync()
        settingsPanel.isHidden = false
    }

    private func flash(_ text: String) {
        toast.text = "   \(text)   "
        toast.layer.removeAllAnimations()
        toast.alpha = 1
        UIView.animate(withDuration: 0.3, delay: 1.2, options: [], animations: {
            self.toast.alpha = 0
        })
    }

    // MARK: Keyboard building

    private func key(_ title: String, font: CGFloat = 20, special: Bool = false,
                     action: @escaping () -> Void) -> KeyButton {
        let b = KeyButton()
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: font, weight: .medium)
        if special { b.baseColor = UIColor(white: 0.12, alpha: 0.75) }
        b.onTap = action
        dynamicKeys.append(b)
        return b
    }

    private func makeRow(_ keys: [UIView]) -> UIStackView {
        let s = UIStackView(arrangedSubviews: keys)
        s.axis = .horizontal
        s.distribution = .fillEqually
        s.spacing = 5
        return s
    }

    private func makeWideRow(left: KeyButton?, mid: [KeyButton], right: KeyButton) -> UIStackView {
        let s = UIStackView()
        s.axis = .horizontal
        s.spacing = 5
        s.distribution = .fill
        if let l = left { s.addArrangedSubview(l) }
        mid.forEach { s.addArrangedSubview($0) }
        s.addArrangedSubview(right)
        guard let first = mid.first else { return s }
        for k in mid.dropFirst() {
            k.widthAnchor.constraint(equalTo: first.widthAnchor).isActive = true
        }
        left?.widthAnchor.constraint(equalTo: first.widthAnchor, multiplier: 1.4).isActive = true
        right.widthAnchor.constraint(equalTo: first.widthAnchor, multiplier: 1.4).isActive = true
        return s
    }

    private func rebuild() {
        dynamicKeys.removeAll()
        letterKeys.removeAll()
        shiftButton = nil
        for v in extraRow.arrangedSubviews { extraRow.removeArrangedSubview(v); v.removeFromSuperview() }
        for v in keysStack.arrangedSubviews { keysStack.removeArrangedSubview(v); v.removeFromSuperview() }

        extraRow.isHidden = (page != .letters)
        switch page {
        case .letters:
            buildExtra()
            buildLetters()
        case .numbers:
            buildSymbolPage(rows: [
                Array("1234567890").map { String($0) },
                ["-", "/", ":", ";", "(", ")", "€", "&", "@", "\""],
                [".", ",", "?", "!", "'"]
            ], toggleTitle: "#+=", toggleTo: .symbols)
        case .symbols:
            buildSymbolPage(rows: [
                ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="],
                ["_", "\\", "|", "~", "<", ">", "$", "£", "¥", "•"],
                [".", ",", "?", "!", "'"]
            ], toggleTitle: "123", toggleTo: .numbers)
        }
        updateShift()
    }

    private func buildExtra() {
        var items: [(String, String)] = []
        if lang == .fr {
            for c in ["é", "è", "ê", "à", "ù", "ç", "ô", "î", "â", "û", "ï", "œ"] { items.append((c, c)) }
        } else {
            let marks = ["\u{064E}", "\u{064F}", "\u{0650}", "\u{064B}", "\u{064C}", "\u{064D}", "\u{0651}", "\u{0652}"]
            for m in marks { items.append(("\u{0640}" + m, m)) }
            items.append(("،", "\u{060C}"))
            items.append(("؟", "\u{061F}"))
            items.append(("؛", "\u{061B}"))
        }
        for (label, ins) in items {
            let b = key(label, font: 18) { [weak self] in self?.textDocumentProxy.insertText(ins) }
            extraRow.addArrangedSubview(b)
        }
    }

    private func letter(_ s: String) -> KeyButton {
        let b = key(s, font: lang == .ar ? 19 : 20) { [weak self] in self?.typeChar(s) }
        letterKeys.append((b, s))
        return b
    }

    private func deleteKey() -> KeyButton {
        let d = key("⌫", special: true) { }
        d.repeating = true
        d.onTap = { [weak self] in self?.textDocumentProxy.deleteBackward() }
        return d
    }

    private func buildLetters() {
        let r1: [String], r2: [String], r3: [String]
        if lang == .fr {
            r1 = "azertyuiop".map { String($0) }
            r2 = "qsdfghjklm".map { String($0) }
            r3 = "wxcvbn".map { String($0) }
        } else {
            r1 = ["ض", "ص", "ث", "ق", "ف", "غ", "ع", "ه", "خ", "ح", "ج", "د"]
            r2 = ["ش", "س", "ي", "ب", "ل", "ا", "ت", "ن", "م", "ك", "ط", "ذ"]
            r3 = ["ئ", "ء", "ؤ", "ر", "لا", "ى", "ة", "و", "ز", "ظ"]
        }
        keysStack.addArrangedSubview(makeRow(r1.map { letter($0) }))
        keysStack.addArrangedSubview(makeRow(r2.map { letter($0) }))

        var left: KeyButton? = nil
        if lang == .fr {
            let sb = key("⇧", special: true) { [weak self] in self?.shiftTapped() }
            shiftButton = sb
            left = sb
        }
        keysStack.addArrangedSubview(makeWideRow(left: left, mid: r3.map { letter($0) }, right: deleteKey()))
        keysStack.addArrangedSubview(bottomRow(toggleTitle: "123", toggleTo: .numbers))
    }

    private func buildSymbolPage(rows: [[String]], toggleTitle: String, toggleTo: KBPage) {
        keysStack.addArrangedSubview(makeRow(rows[0].map { s in
            key(s) { [weak self] in self?.typeChar(s) }
        }))
        keysStack.addArrangedSubview(makeRow(rows[1].map { s in
            key(s) { [weak self] in self?.typeChar(s) }
        }))
        let toggle = key(toggleTitle, font: 15, special: true) { [weak self] in
            self?.page = toggleTo
            self?.rebuild()
        }
        let mid = rows[2].map { s in key(s) { [weak self] in self?.typeChar(s) } }
        keysStack.addArrangedSubview(makeWideRow(left: toggle, mid: mid, right: deleteKey()))
        keysStack.addArrangedSubview(bottomRow(toggleTitle: lang == .fr ? "ABC" : "أبج", toggleTo: .letters))
    }

    private func bottomRow(toggleTitle: String, toggleTo: KBPage) -> UIStackView {
        let pg = key(toggleTitle, font: 15, special: true) { [weak self] in
            self?.page = toggleTo
            self?.rebuild()
        }
        let langKey = key(lang == .fr ? "FR" : "ع", font: 16, special: true) { [weak self] in
            guard let self = self else { return }
            self.lang = (self.lang == .fr) ? .ar : .fr
            Settings.shared.lang = self.lang.rawValue
            self.shift = false
            self.capsLock = false
            self.page = .letters
            self.rebuild()
        }
        let space = key(lang == .fr ? "espace" : "مسافة", font: 15) { [weak self] in
            self?.textDocumentProxy.insertText(" ")
        }
        let ret = key("⏎", special: true) { [weak self] in
            self?.textDocumentProxy.insertText("\n")
        }

        var views: [KeyButton] = [pg, langKey]
        if needsInputModeSwitchKey {
            let globe = key("🌐", font: 16, special: true) { }
            globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
            globe.widthAnchor.constraint(equalToConstant: 42).isActive = true
            globe.setContentHuggingPriority(.required, for: .horizontal)
            views.append(globe)
        }
        views.append(space)
        views.append(ret)

        pg.widthAnchor.constraint(equalToConstant: 52).isActive = true
        langKey.widthAnchor.constraint(equalToConstant: 44).isActive = true
        ret.widthAnchor.constraint(equalToConstant: 70).isActive = true
        pg.setContentHuggingPriority(.required, for: .horizontal)
        langKey.setContentHuggingPriority(.required, for: .horizontal)
        ret.setContentHuggingPriority(.required, for: .horizontal)
        space.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let s = UIStackView(arrangedSubviews: views)
        s.axis = .horizontal
        s.spacing = 5
        s.distribution = .fill
        return s
    }

    // MARK: Typing

    private func typeChar(_ s: String) {
        var out = s
        if page == .letters && lang == .fr && (shift || capsLock) { out = s.uppercased() }
        textDocumentProxy.insertText(out)
        if shift && !capsLock {
            shift = false
            updateShift()
        }
    }

    private func shiftTapped() {
        let now = Date()
        if now.timeIntervalSince(lastShiftTap) < 0.4 {
            capsLock = true
            shift = true
        } else if capsLock {
            capsLock = false
            shift = false
        } else {
            shift.toggle()
        }
        lastShiftTap = now
        updateShift()
    }

    private func updateShift() {
        let up = (shift || capsLock) && lang == .fr
        for (b, s) in letterKeys {
            b.setTitle(up ? s.uppercased() : s, for: .normal)
        }
        shiftButton?.setTitle(capsLock ? "⇪" : (shift ? "⬆︎" : "⇧"), for: .normal)
    }
}
