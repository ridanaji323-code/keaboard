import UIKit

final class HomeViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.04, alpha: 1)

        let title = UILabel()
        title.text = "RGB Keyboard"
        title.textColor = UIColor(red: 0.2, green: 1, blue: 0.3, alpha: 1)
        title.font = .monospacedSystemFont(ofSize: 28, weight: .bold)
        title.textAlignment = .center

        let steps = UILabel()
        steps.numberOfLines = 0
        steps.textColor = .white
        steps.textAlignment = .right
        steps.font = .systemFont(ofSize: 16)
        steps.text = """
        طريقة التفعيل:

        1) الإعدادات ← عام ← لوحة المفاتيح ← لوحات المفاتيح ← إضافة لوحة مفاتيح جديدة ← RGB Keyboard

        2) دخل ل RGB Keyboard وفعّل «السماح بالوصول الكامل» (Allow Full Access) باش يخدم النسخ واللصق وسجل الحافظة.

        3) فأي تطبيق، اضغط مطولا على 🌐 وختار RGB Keyboard.
        """

        let open = UIButton(type: .system)
        open.setTitle("فتح الإعدادات", for: .normal)
        open.titleLabel?.font = .boldSystemFont(ofSize: 18)
        open.addAction(UIAction { _ in
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        }, for: .touchUpInside)

        let field = UITextField()
        field.textColor = .white
        field.attributedPlaceholder = NSAttributedString(
            string: "جرّب الكيبورد هنا…",
            attributes: [.foregroundColor: UIColor(white: 0.6, alpha: 1)])
        field.borderStyle = .roundedRect
        field.backgroundColor = UIColor(white: 0.15, alpha: 1)
        field.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let stack = UIStackView(arrangedSubviews: [title, steps, open, field])
        stack.axis = .vertical
        stack.spacing = 22
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 30),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20)
        ])

        let tap = UITapGestureRecognizer(target: view, action: #selector(UIView.endEditing(_:)))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
    }
}
