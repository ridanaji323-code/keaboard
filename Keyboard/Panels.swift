import UIKit

// MARK: - Clipboard history panel

final class ClipboardPanel: UIView, UITableViewDataSource, UITableViewDelegate {
    var onPick: ((String) -> Void)?
    var onClose: (() -> Void)?
    private let table = UITableView(frame: .zero, style: .plain)
    private let empty = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0.04, alpha: 0.97)

        let title = UILabel()
        title.text = "📋 Presse-papiers | الحافظة"
        title.textColor = .white
        title.font = .boldSystemFont(ofSize: 14)
        title.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let clear = UIButton(type: .system)
        clear.setTitle("Vider", for: .normal)
        clear.setTitleColor(.systemRed, for: .normal)
        clear.addAction(UIAction { [weak self] _ in
            ClipboardStore.shared.clear()
            self?.reload()
        }, for: .touchUpInside)

        let close = UIButton(type: .system)
        close.setTitle("✕", for: .normal)
        close.setTitleColor(.white, for: .normal)
        close.titleLabel?.font = .boldSystemFont(ofSize: 18)
        close.addAction(UIAction { [weak self] _ in self?.onClose?() }, for: .touchUpInside)

        let header = UIStackView(arrangedSubviews: [title, clear, close])
        header.axis = .horizontal
        header.spacing = 16
        header.alignment = .center
        header.translatesAutoresizingMaskIntoConstraints = false

        empty.text = "Vide\nكل ما تنسخ كيتسجل هنا"
        empty.numberOfLines = 0
        empty.textAlignment = .center
        empty.textColor = UIColor(white: 0.6, alpha: 1)

        table.backgroundColor = .clear
        table.separatorColor = UIColor(white: 1, alpha: 0.15)
        table.dataSource = self
        table.delegate = self
        table.backgroundView = empty
        table.register(UITableViewCell.self, forCellReuseIdentifier: "c")
        table.translatesAutoresizingMaskIntoConstraints = false

        addSubview(header)
        addSubview(table)
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            header.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            header.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            header.heightAnchor.constraint(equalToConstant: 30),
            table.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 4),
            table.leadingAnchor.constraint(equalTo: leadingAnchor),
            table.trailingAnchor.constraint(equalTo: trailingAnchor),
            table.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func reload() {
        table.reloadData()
        empty.isHidden = !ClipboardStore.shared.items.isEmpty
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        ClipboardStore.shared.items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "c", for: indexPath)
        cell.backgroundColor = .clear
        cell.textLabel?.textColor = .white
        cell.textLabel?.font = .systemFont(ofSize: 14)
        cell.textLabel?.numberOfLines = 2
        cell.textLabel?.text = ClipboardStore.shared.items[indexPath.row]
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        onPick?(ClipboardStore.shared.items[indexPath.row])
    }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle,
                   forRowAt indexPath: IndexPath) {
        if editingStyle == .delete {
            ClipboardStore.shared.remove(at: indexPath.row)
            tableView.deleteRows(at: [indexPath], with: .automatic)
            empty.isHidden = !ClipboardStore.shared.items.isEmpty
        }
    }
}

// MARK: - Background settings panel

final class SwatchButton: UIButton {
    private let g = CAGradientLayer()

    init(colors: [UIColor]) {
        super.init(frame: .zero)
        g.colors = colors.map { $0.cgColor }
        g.startPoint = CGPoint(x: 0, y: 0)
        g.endPoint = CGPoint(x: 1, y: 1)
        layer.insertSublayer(g, at: 0)
        layer.cornerRadius = 18
        layer.masksToBounds = true
        layer.borderWidth = 2
        layer.borderColor = UIColor.white.cgColor
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 36).isActive = true
        heightAnchor.constraint(equalToConstant: 36).isActive = true
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        g.frame = bounds
    }
}

final class SettingsPanel: UIView {
    var onClose: (() -> Void)?
    private let seg = UISegmentedControl(items: ["RGB", "Couleur", "Dégradé"])
    private let swatchScroll = UIScrollView()
    private let swatchStack = UIStackView()
    private let keysSwitch = UISwitch()
    private let speedSlider = UISlider()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0.04, alpha: 0.88)

        let title = UILabel()
        title.text = "🎨 Arrière-plan | الخلفية"
        title.textColor = .white
        title.font = .boldSystemFont(ofSize: 14)
        title.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let close = UIButton(type: .system)
        close.setTitle("✕", for: .normal)
        close.setTitleColor(.white, for: .normal)
        close.titleLabel?.font = .boldSystemFont(ofSize: 18)
        close.addAction(UIAction { [weak self] _ in self?.onClose?() }, for: .touchUpInside)

        let header = UIStackView(arrangedSubviews: [title, close])
        header.axis = .horizontal
        header.alignment = .center

        seg.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .normal)
        seg.setTitleTextAttributes([.foregroundColor: UIColor.black], for: .selected)
        seg.addAction(UIAction { [weak self] _ in self?.modeChanged() }, for: .valueChanged)

        swatchStack.axis = .horizontal
        swatchStack.spacing = 10
        swatchStack.translatesAutoresizingMaskIntoConstraints = false
        swatchScroll.showsHorizontalScrollIndicator = false
        swatchScroll.addSubview(swatchStack)
        NSLayoutConstraint.activate([
            swatchStack.topAnchor.constraint(equalTo: swatchScroll.contentLayoutGuide.topAnchor),
            swatchStack.bottomAnchor.constraint(equalTo: swatchScroll.contentLayoutGuide.bottomAnchor),
            swatchStack.leadingAnchor.constraint(equalTo: swatchScroll.contentLayoutGuide.leadingAnchor),
            swatchStack.trailingAnchor.constraint(equalTo: swatchScroll.contentLayoutGuide.trailingAnchor),
            swatchStack.heightAnchor.constraint(equalTo: swatchScroll.frameLayoutGuide.heightAnchor),
            swatchScroll.heightAnchor.constraint(equalToConstant: 40)
        ])

        keysSwitch.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            Settings.shared.rgbKeys = self.keysSwitch.isOn
        }, for: .valueChanged)

        speedSlider.minimumValue = 0.2
        speedSlider.maximumValue = 4
        speedSlider.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            Settings.shared.speed = self.speedSlider.value
        }, for: .valueChanged)

        let row1 = labeledRow("RGB touches (bordures)", keysSwitch)
        let row2 = labeledRow("Vitesse | السرعة", speedSlider)

        let main = UIStackView(arrangedSubviews: [header, seg, swatchScroll, row1, row2])
        main.axis = .vertical
        main.spacing = 10
        main.translatesAutoresizingMaskIntoConstraints = false
        addSubview(main)
        NSLayoutConstraint.activate([
            main.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            main.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            main.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14)
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func labeledRow(_ text: String, _ control: UIView) -> UIStackView {
        let l = UILabel()
        l.text = text
        l.textColor = .white
        l.font = .systemFont(ofSize: 13)
        l.setContentHuggingPriority(.required, for: .horizontal)
        let s = UIStackView(arrangedSubviews: [l, control])
        s.axis = .horizontal
        s.spacing = 12
        s.alignment = .center
        return s
    }

    func sync() {
        seg.selectedSegmentIndex = Settings.shared.mode.rawValue
        keysSwitch.isOn = Settings.shared.rgbKeys
        speedSlider.value = Settings.shared.speed
        reloadSwatches()
    }

    private func modeChanged() {
        Settings.shared.mode = BGMode(rawValue: seg.selectedSegmentIndex) ?? .rgb
        Settings.shared.preset = 0
        reloadSwatches()
    }

    private func reloadSwatches() {
        swatchStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let mode = Settings.shared.mode
        swatchScroll.isHidden = (mode == .rgb)
        if mode == .rgb { return }
        let sets: [[UIColor]] = (mode == .solid) ? Palette.solids.map { [$0, $0] } : Palette.gradients
        for (i, cols) in sets.enumerated() {
            let b = SwatchButton(colors: cols)
            b.addAction(UIAction { _ in Settings.shared.preset = i }, for: .touchUpInside)
            swatchStack.addArrangedSubview(b)
        }
    }
}
