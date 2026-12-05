import UIKit

final class KeyboardViewController: UIInputViewController {
    private let input = UITextField()
    private let tone = UITextField()
    private let status = UILabel()
    private let result = UITextView()
    private var pendingSelection: String?
    private var busy = false
    private var shift = false
    private var keys: [UIButton] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        let root = UIStackView(); root.axis = .vertical; root.spacing = 4
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 5),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -5),
            root.topAnchor.constraint(equalTo: view.topAnchor, constant: 5),
            root.bottomAnchor.constraint(lessThanOrEqualTo: view.bottomAnchor, constant: -5)
        ])
        input.placeholder = "AI input, or select text in the app"; input.borderStyle = .roundedRect
        input.autocorrectionType = .no; root.addArrangedSubview(input)
        tone.placeholder = "Tone (e.g. friendly)"; tone.borderStyle = .roundedRect
        tone.autocorrectionType = .no; root.addArrangedSubview(tone)
        let actions = UIStackView(); actions.distribution = .fillEqually; actions.spacing = 4
        for (title, action) in [("Rewrite", "rewrite"), ("Tone", "tone"), ("Grammar", "grammar")] {
            let b = button(title); b.accessibilityIdentifier = action
            b.addTarget(self, action: #selector(transform(_:)), for: .touchUpInside); actions.addArrangedSubview(b)
        }
        root.addArrangedSubview(actions)
        status.font = .systemFont(ofSize: 11); status.numberOfLines = 2; status.text = "Select text or enter AI input."
        root.addArrangedSubview(status)
        result.isEditable = false; result.font = .systemFont(ofSize: 13); result.backgroundColor = .secondarySystemBackground
        result.heightAnchor.constraint(equalToConstant: 44).isActive = true; root.addArrangedSubview(result)
        let insert = button("Insert result"); insert.addTarget(self, action: #selector(insertResult), for: .touchUpInside)
        root.addArrangedSubview(insert)
        for row in ["qwertyuiop", "asdfghjkl", "zxcvbnm"] {
            let stack = UIStackView(); stack.distribution = .fillEqually; stack.spacing = 3
            for character in row {
                let b = button(String(character)); keys.append(b)
                b.addTarget(self, action: #selector(typeKey(_:)), for: .touchUpInside); stack.addArrangedSubview(b)
            }
            root.addArrangedSubview(stack)
        }
        let bottom = UIStackView(); bottom.distribution = .fillEqually; bottom.spacing = 3
        let shiftButton = button("⇧"); shiftButton.addTarget(self, action: #selector(toggleShift), for: .touchUpInside); bottom.addArrangedSubview(shiftButton)
        let globe = button("🌐"); globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents); bottom.addArrangedSubview(globe)
        let space = button("space"); space.addTarget(self, action: #selector(typeSpace), for: .touchUpInside); bottom.addArrangedSubview(space)
        let back = button("⌫"); back.addTarget(self, action: #selector(deleteKey), for: .touchUpInside); bottom.addArrangedSubview(back)
        let enter = button("return"); enter.addTarget(self, action: #selector(typeReturn), for: .touchUpInside); bottom.addArrangedSubview(enter)
        root.addArrangedSubview(bottom)
    }
    private func button(_ title: String) -> UIButton {
        let b = UIButton(type: .system); b.setTitle(title, for: .normal); b.backgroundColor = .tertiarySystemBackground
        b.layer.cornerRadius = 4; b.titleLabel?.font = .systemFont(ofSize: 14); b.heightAnchor.constraint(greaterThanOrEqualToConstant: 28).isActive = true
        return b
    }
    @objc private func typeKey(_ sender: UIButton) {
        guard let s = sender.currentTitle else { return }; textDocumentProxy.insertText(s)
        if shift { toggleShift() }
    }
    @objc private func toggleShift() {
        shift.toggle()
        for key in keys { if let text = key.currentTitle { key.setTitle(shift ? text.uppercased() : text.lowercased(), for: .normal) } }
    }
    @objc private func typeSpace() { textDocumentProxy.insertText(" ") }
    @objc private func typeReturn() { textDocumentProxy.insertText("\n") }
    @objc private func deleteKey() { textDocumentProxy.deleteBackward() }
    @objc private func transform(_ sender: UIButton) {
        guard !busy else { return }
        guard hasFullAccess else { status.text = "Enable Allow Full Access in Settings to use AI."; return }
        guard let base = SharedConfiguration.defaults?.string(forKey: SharedConfiguration.backendKey),
              let url = SharedConfiguration.endpoint(from: base) else { status.text = "Set a valid HTTPS backend URL in the app."; return }
        let selection = textDocumentProxy.selectedText
        let manual = input.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let text = manual.isEmpty ? (selection ?? "") : manual
        guard !text.isEmpty else { status.text = "Select text in the host app or enter AI input."; return }
        guard let action = sender.accessibilityIdentifier else { return }
        let toneValue = tone.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard action != "tone" || !toneValue.isEmpty else { status.text = "Enter a tone first."; return }
        let capturedSelection = manual.isEmpty ? selection : nil
        pendingSelection = nil; result.text = ""; busy = true; status.text = "Sending text to your backend..."
        var request = URLRequest(url: url); request.httpMethod = "POST"; request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: String] = ["text": text, "action": action, "tone": toneValue]
        do { request.httpBody = try JSONEncoder().encode(payload) } catch { busy = false; status.text = "Could not prepare request."; return }
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }; self.busy = false
                guard error == nil, let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode), let data = data,
                      let decoded = try? JSONDecoder().decode(TransformResponse.self, from: data), !decoded.text.isEmpty else {
                    self.status.text = "Request failed. Check server, provider key, and connection."; return
                }
                self.pendingSelection = capturedSelection; self.result.text = decoded.text
                self.status.text = capturedSelection == nil ? "Review, then insert at cursor." : "Review, then insert to replace the unchanged selection."
            }
        }.resume()
    }
    @objc private func insertResult() {
        guard let text = result.text, !text.isEmpty else { status.text = "No result to insert."; return }
        if let selected = pendingSelection, textDocumentProxy.selectedText != selected {
            status.text = "Selection changed. Select text and run AI again."; return
        }
        textDocumentProxy.insertText(text); result.text = ""; pendingSelection = nil
        status.text = "Inserted."
    }
}
private struct TransformResponse: Decodable { let text: String }
