import UIKit

final class KeyboardViewController: UIInputViewController {
    private let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    private let keyBackground = UIColor.secondarySystemBackground
    private let keyText = UIColor.label
    private var isShifted = true
    private let sharedDefaults = UserDefaults(suiteName: "group.com.bhrservices.aismartkeyboard")

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGray5
        buildKeyboard()
    }

    private func buildKeyboard() {
        let root = UIStackView()
        root.axis = .vertical
        root.spacing = 8
        root.distribution = .fillEqually
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)

        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
            root.topAnchor.constraint(equalTo: view.topAnchor, constant: 8),
            root.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8)
        ])

        for (index, letters) in rows.enumerated() {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 4
            row.distribution = .fillEqually
            if index == 2 {
                row.addArrangedSubview(makeButton("⇧", action: #selector(toggleShift), accessibility: "Shift"))
            }
            for character in letters {
                let title = isShifted ? String(character).uppercased() : String(character)
                row.addArrangedSubview(makeButton(title, action: #selector(insertKey(_:))))
            }
            if index == 2 {
                row.addArrangedSubview(makeButton("⌫", action: #selector(deleteKey), accessibility: "Delete"))
            }
            root.addArrangedSubview(row)
        }

        let bottom = UIStackView()
        bottom.axis = .horizontal
        bottom.spacing = 4
        bottom.distribution = .fillEqually
        bottom.addArrangedSubview(makeButton("123", action: #selector(showNumbers)))
        bottom.addArrangedSubview(makeButton("🌐", action: #selector(nextKeyboard), accessibility: "Next keyboard"))
        bottom.addArrangedSubview(makeButton("✍", action: #selector(insertSavedSignature), accessibility: "Insert saved signature"))
        bottom.addArrangedSubview(makeButton("space", action: #selector(insertSpace)))
        bottom.addArrangedSubview(makeButton("return", action: #selector(insertReturn)))
        root.addArrangedSubview(bottom)
        view.heightAnchor.constraint(equalToConstant: 285).isActive = true
    }

    private func makeButton(_ title: String, action: Selector, accessibility: String? = nil) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(keyText, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: title == "space" ? 14 : 18, weight: .medium)
        button.backgroundColor = keyBackground
        button.layer.cornerRadius = 5
        button.accessibilityLabel = accessibility ?? title
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    @objc private func insertKey(_ sender: UIButton) {
        guard let value = sender.currentTitle else { return }
        textDocumentProxy.insertText(value)
        if isShifted {
            isShifted = false
            rebuildKeyboard()
        }
    }

    @objc private func insertSavedSignature() {
        guard let signature = sharedDefaults?.string(forKey: "keyboardSavedSignature"),
              !signature.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        textDocumentProxy.insertText(signature)
    }

    @objc private func deleteKey() {
        textDocumentProxy.deleteBackward()
    }

    @objc private func insertSpace() {
        textDocumentProxy.insertText(" ")
    }

    @objc private func insertReturn() {
        textDocumentProxy.insertText("\n")
    }

    @objc private func nextKeyboard() {
        advanceToNextInputMode()
    }

    @objc private func toggleShift() {
        isShifted.toggle()
        rebuildKeyboard()
    }

    @objc private func showNumbers() {
        textDocumentProxy.insertText("123")
    }

    private func rebuildKeyboard() {
        view.subviews.forEach { $0.removeFromSuperview() }
        buildKeyboard()
    }
}
