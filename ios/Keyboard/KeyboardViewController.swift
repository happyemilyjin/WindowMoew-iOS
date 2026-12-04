import UIKit

final class KeyboardViewController: UIInputViewController {
    private let cat = MoewView()
    /// See-through layer where the cat wanders over the keys when it walks out.
    private let wander = WanderCatView()
    /// The other cat (white, unless the app picked the white one) drops by to make mischief too.
    private let buddy: WanderCatView = {
        let view = WanderCatView()
        view.skin = "white"
        return view
    }()
    private var idleTimer: Timer?
    private let rows = UIStackView()
    private var shifted = false
    private var numeric = false
    private var symbols = false
    private var deleteTimer: Timer?
    private let replyView = UITextView()
    private let askButton = UIButton(type: .system)
    private let insertButton = UIButton(type: .system)
    private let stopButton = UIButton(type: .system)
    private let optionsButton = UIButton(type: .system)
    private var optionsExpanded = false
    private var catWidth: NSLayoutConstraint!
    private var replyActions: UIStackView!
    private var keyboardHeight: NSLayoutConstraint!
    private var keySignature = ""
    private let toolbarHeight: CGFloat = 36
    private let panelHeightConstant: CGFloat = 100
    private let actionHeight: CGFloat = 34
    private let keyRowHeight: CGFloat = 40
    private var replyTask: Task<Void, Never>?
    private var requestID = UUID()
    private var reply: String?
    private var sourceDocument: UUID?
    private var sourceBefore: String?
    private var sourceAfter: String?
    private var sourceSelection: String?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .secondarySystemBackground
        replyView.isEditable = false
        replyView.isSelectable = true
        replyView.isScrollEnabled = true
        replyView.font = .preferredFont(forTextStyle: .footnote)
        replyView.backgroundColor = .clear
        replyView.accessibilityLabel = "Moew reply"
        replyView.textContainerInset = UIEdgeInsets(top: 2, left: 0, bottom: 2, right: 0)
        replyView.setContentHuggingPriority(.defaultLow, for: .vertical)
        replyView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        replyView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        replyView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        if #available(iOS 26.0, *) {
            // The soft scroll-edge blur hid the first line of the reply.
            replyView.topEdgeEffect.isHidden = true
            replyView.bottomEdgeEffect.isHidden = true
        }
        let panel = UIStackView(arrangedSubviews: [cat, replyView])
        panel.spacing = 6
        catWidth = cat.widthAnchor.constraint(equalToConstant: 96)
        let panelHeight = panel.heightAnchor.constraint(equalToConstant: panelHeightConstant)
        panelHeight.isActive = true
        askButton.titleLabel?.adjustsFontSizeToFitWidth = true
        askButton.titleLabel?.minimumScaleFactor = 0.7
        askButton.addTarget(self, action: #selector(askMoew), for: .touchUpInside)
        insertButton.addTarget(self, action: #selector(insertReply), for: .touchUpInside)
        stopButton.setTitle(KeyboardText[.clear], for: .normal)
        stopButton.addTarget(self, action: #selector(clearReply), for: .touchUpInside)
        optionsButton.addTarget(self, action: #selector(toggleOptions), for: .touchUpInside)
        optionsButton.accessibilityIdentifier = "keyboard-options"
        optionsButton.titleLabel?.adjustsFontSizeToFitWidth = true
        optionsButton.titleLabel?.minimumScaleFactor = 0.7
        let toolbar = UIStackView(arrangedSubviews: [optionsButton, askButton])
        toolbar.distribution = .fillEqually
        toolbar.heightAnchor.constraint(equalToConstant: toolbarHeight).isActive = true
        let actions = UIStackView(arrangedSubviews: [insertButton, stopButton])
        actions.distribution = .fillProportionally
        actions.heightAnchor.constraint(equalToConstant: actionHeight).isActive = true
        replyActions = actions
        let stack = UIStackView(arrangedSubviews: [toolbar, panel, actions, rows])
        stack.axis = .vertical; stack.spacing = 5
        rows.axis = .vertical; rows.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        wander.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(wander)
        buddy.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(buddy)
        wander.onHome = { [weak self] in
            guard let self else { return }
            self.cat.isAway = false
            self.cat.welcomeBack()
            if !self.buddy.isOut { self.scheduleWander() }
        }
        buddy.onHome = { [weak self] in
            guard let self else { return }
            if !self.wander.isOut { self.scheduleWander() }
        }
        cat.onSendOut = { [weak self] in self?.sendCatOut() }
        let height = view.heightAnchor.constraint(equalToConstant: 360)
        keyboardHeight = height
        height.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            height,
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -5),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
            wander.topAnchor.constraint(equalTo: view.topAnchor),
            wander.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            wander.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            wander.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            buddy.topAnchor.constraint(equalTo: view.topAnchor),
            buddy.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            buddy.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            buddy.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        renderKeys()
        applyLanguage()
    }
    /// Labels follow the app's language, which can change between appearances.
    private func applyLanguage() {
        askButton.setTitle(KeyboardText[.ask], for: .normal)
        insertButton.setTitle(KeyboardText[.insert], for: .normal)
        let rtl = ["fa", "he"].contains(KeyboardText.language)
        replyView.textAlignment = rtl ? .right : .natural
        showReadyState()
        updateOptionsLayout()
    }
    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        updateOptionsLayout()
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        applyLanguage()
        clearReply()
        // Use the cat, head size and eye size chosen in the app; the other cat visits.
        let skin = CatSprites.loadSharedLook()
        cat.skin = skin
        wander.skin = skin
        buddy.skin = skin == "black" ? "white" : "black"
        cat.setNeedsDisplay()
        scheduleWander()
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopDelete()
        clearReply()
        idleTimer?.invalidate()
        idleTimer = nil
        wander.stop()
        buddy.stop()
        cat.isAway = false
    }
    /// When nobody has typed for a while, the cats wander out to make mischief:
    /// Moew on its own, the white cat dropping by, or both together.
    private func scheduleWander() {
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: .random(in: 25...45), repeats: false) { [weak self] _ in
            switch Int.random(in: 0..<3) {
            case 0: self?.sendCatOut(withBuddy: false)
            case 1: self?.sendBuddyOver()
            default: self?.sendCatOut(withBuddy: true)
            }
        }
    }
    private var catsCanWander: Bool {
        !wander.isOut && !buddy.isOut && cat.window != nil && wander.bounds.width > 100
            && replyTask == nil && !UIAccessibility.isReduceMotionEnabled
    }
    /// Long-pressing Moew sends it out, and the white cat comes along.
    private func sendCatOut(withBuddy: Bool = true) {
        guard catsCanWander, !cat.isAway, cat.bounds.width > 40 else {
            scheduleWander()
            return
        }
        idleTimer?.invalidate()
        let home = cat.convert(CGPoint(x: cat.bounds.midX, y: cat.bounds.maxY - 2), to: wander)
        cat.isAway = true
        wander.go(from: home)
        if withBuddy { buddy.visit(after: 1.2) }
    }
    private func sendBuddyOver() {
        guard catsCanWander else {
            scheduleWander()
            return
        }
        idleTimer?.invalidate()
        buddy.visit()
    }
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        clearReply()
        if !numeric { updateAutoCapitalization() }
        renderKeys()
    }
    private func updateAutoCapitalization() {
        let mode = textDocumentProxy.autocapitalizationType ?? .sentences
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        switch mode {
        case .none: shifted = false
        case .allCharacters: shifted = true
        case .words: shifted = before.isEmpty || before.last?.isWhitespace == true
        default: shifted = before.isEmpty || before.hasSuffix("\n") || before.hasSuffix(". ") || before.hasSuffix("! ") || before.hasSuffix("? ")
        }
    }
    private func renderKeys() {
        let signature = "\(numeric)|\(symbols)|\(shifted)|\(returnTitle)|\(needsInputModeSwitchKey)"
        if signature == keySignature, !rows.arrangedSubviews.isEmpty { return }
        keySignature = signature
        rows.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let keys: [[String]]
        if numeric {
            keys = symbols ? [Array("[]{}#%^*+="), Array("_\\|~<>€£¥•"), Array(".,?!'")].map { $0.map(String.init) } : [Array("1234567890"), Array("-/:;()$&@\""), Array(".,?!'")].map { $0.map(String.init) }
        } else {
            keys = ["qwertyuiop", "asdfghjkl", "zxcvbnm"].map { $0.map { shifted ? String($0).uppercased() : String($0) } }
        }
        for (index, letters) in keys.enumerated() {
            let row = UIStackView(); row.spacing = 4; row.distribution = .fillEqually
            if index == 2 { row.addArrangedSubview(button(numeric ? (symbols ? "123" : "#+=") : (shifted ? "⇧•" : "⇧"), action: "shift")) }
            for letter in letters { row.addArrangedSubview(button(letter, action: letter)) }
            if index == 2 {
                let delete = button("⌫", action: "delete")
                delete.accessibilityLabel = "Delete"
                let hold = UILongPressGestureRecognizer(target: self, action: #selector(holdDelete(_:)))
                hold.minimumPressDuration = 0.35
                delete.addGestureRecognizer(hold)
                row.addArrangedSubview(delete)
            }
            rows.addArrangedSubview(row)
            let rowHeight = row.heightAnchor.constraint(equalToConstant: keyRowHeight)
            rowHeight.priority = .defaultHigh
            rowHeight.isActive = true
        }
        let bottom = UIStackView(); bottom.spacing = 5; bottom.distribution = .fill
        let mode = button(numeric ? "ABC" : "123", action: "mode")
        bottom.addArrangedSubview(mode); mode.widthAnchor.constraint(equalToConstant: 48).isActive = true
        if needsInputModeSwitchKey {
            let globe = button("🌐", action: "globe")
            globe.accessibilityLabel = "Next keyboard"
            globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
            bottom.addArrangedSubview(globe); globe.widthAnchor.constraint(equalToConstant: 43).isActive = true
        }
        bottom.addArrangedSubview(button("space", action: " "))
        let enter = button(returnTitle, action: "\n")
        bottom.addArrangedSubview(enter); enter.widthAnchor.constraint(equalToConstant: 72).isActive = true
        rows.addArrangedSubview(bottom)
        let bottomHeight = bottom.heightAnchor.constraint(equalToConstant: keyRowHeight)
        bottomHeight.priority = .defaultHigh
        bottomHeight.isActive = true
    }
    private var returnTitle: String {
        switch textDocumentProxy.returnKeyType ?? .default {
        case .go: return "go"
        case .search: return "search"
        case .send: return "send"
        case .done: return "done"
        case .next: return "next"
        default: return "return"
        }
    }
    private func button(_ title: String, action: String) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal); b.titleLabel?.font = .systemFont(ofSize: title.count == 1 ? 21 : 14)
        b.backgroundColor = .systemBackground; b.layer.cornerRadius = 6
        b.setTitleColor(.label, for: .normal)
        b.accessibilityIdentifier = action
        if action != "globe" { b.addTarget(self, action: #selector(tap(_:)), for: .touchUpInside) }
        return b
    }
    @objc private func tap(_ sender: UIButton) {
        guard let key = sender.accessibilityIdentifier else { return }
        if wander.isOut || buddy.isOut { wander.startle(); buddy.startle() } else { scheduleWander() }
        switch key {
        case "shift":
            if numeric { symbols.toggle() } else { shifted.toggle() }
            renderKeys()
        case "mode": numeric.toggle(); symbols = false; renderKeys()
        case "delete":
            clearReply()
            textDocumentProxy.deleteBackward(); cat.press("backspace")
            if !numeric { updateAutoCapitalization(); renderKeys() }
        default:
            clearReply()
            textDocumentProxy.insertText(key); cat.press(key)
            if !numeric { updateAutoCapitalization(); renderKeys() }
        }
    }
    @objc private func holdDelete(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began {
            clearReply()
            stopDelete()
            textDocumentProxy.deleteBackward(); cat.press("backspace")
            deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.085, repeats: true) { [weak self] _ in
                self?.textDocumentProxy.deleteBackward(); self?.cat.press("backspace")
            }
        } else if gesture.state == .ended || gesture.state == .cancelled || gesture.state == .failed { stopDelete() }
    }
    private func stopDelete() { deleteTimer?.invalidate(); deleteTimer = nil }
    private func showReadyState() {
        replyView.text = KeyboardAI.unavailableMessage ?? KeyboardText[.hint]
        replyView.setContentOffset(.zero, animated: false)
        insertButton.isEnabled = false
        askButton.isEnabled = true // Re-check model readiness on every explicit request.
        stopButton.setTitle(KeyboardText[.clear], for: .normal)
    }
    @objc private func clearReply() {
        requestID = UUID()
        replyTask?.cancel()
        replyTask = nil
        reply = nil
        sourceDocument = nil
        sourceBefore = nil
        sourceAfter = nil
        sourceSelection = nil
        showReadyState()
    }
    @objc private func toggleOptions() {
        optionsExpanded.toggle()
        if !optionsExpanded && replyTask != nil { clearReply() }
        updateOptionsLayout()
    }
    private func updateOptionsLayout() {
        replyView.isHidden = !optionsExpanded
        catWidth.isActive = optionsExpanded
        replyActions.isHidden = !optionsExpanded
        keyboardHeight.constant = fittedKeyboardHeight()
        optionsButton.setTitle(KeyboardText[.options] + (optionsExpanded ? " ▾" : " ▸"), for: .normal)
        optionsButton.accessibilityLabel = "Moew options"
        optionsButton.accessibilityValue = optionsExpanded ? "Expanded" : "Collapsed"
        optionsButton.accessibilityHint = "Shows or hides the reply, Insert reply, and Clear controls. The cat stays visible."
        view.setNeedsLayout()
    }
    private func fittedKeyboardHeight() -> CGFloat {
        let gaps: CGFloat = optionsExpanded ? 15 : 10
        let content = toolbarHeight + panelHeightConstant + (optionsExpanded ? actionHeight : 0) + keyRowHeight * 4 + gaps + 9
        return content + view.safeAreaInsets.bottom
    }
    @objc private func askMoew() {
        wander.startle(); buddy.startle()
        optionsExpanded = true
        updateOptionsLayout()
        clearReply()
        if let reason = KeyboardAI.unavailableMessage {
            replyView.text = reason
            return
        }
        let proxy = textDocumentProxy
        let selected = proxy.selectedText ?? ""
        let text = String((selected.isEmpty ? (proxy.documentContextBeforeInput ?? "").suffix(300) : selected.prefix(300)))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            replyView.text = KeyboardText[.needText]
            return
        }
        sourceDocument = proxy.documentIdentifier
        sourceBefore = proxy.documentContextBeforeInput
        sourceAfter = proxy.documentContextAfterInput
        sourceSelection = proxy.selectedText
        let token = requestID
        askButton.isEnabled = false
        stopButton.setTitle(KeyboardText[.stop], for: .normal)
        replyView.text = KeyboardText[.thinking]
        replyTask = Task { @MainActor [weak self] in
            do {
                let response = try await KeyboardAI.respond(to: text)
                guard !Task.isCancelled, let self, self.requestID == token else { return }
                guard self.sourceMatches() else { self.clearReply(); return }
                self.reply = response
                self.replyView.text = response
                self.replyView.setContentOffset(.zero, animated: false)
                self.insertButton.isEnabled = true
                UIAccessibility.post(notification: .announcement, argument: KeyboardText[.ready])
            } catch {
                guard !Task.isCancelled, let self, self.requestID == token else { return }
                self.replyView.text = error.localizedDescription
            }
            guard let self, self.requestID == token else { return }
            self.replyTask = nil
            self.askButton.isEnabled = true
            self.stopButton.setTitle(KeyboardText[.clear], for: .normal)
        }
    }
    private func sourceMatches() -> Bool {
        let proxy = textDocumentProxy
        return sourceDocument == proxy.documentIdentifier && sourceBefore == proxy.documentContextBeforeInput
            && sourceAfter == proxy.documentContextAfterInput && sourceSelection == proxy.selectedText
    }
    @objc private func insertReply() {
        guard sourceMatches(), let text = reply else { clearReply(); return }
        // insertText replaces a selection; it never presses Send/Return.
        textDocumentProxy.insertText(text)
        cat.press(" ")
        clearReply()
    }
    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        clearReply()
    }
    deinit { deleteTimer?.invalidate(); replyTask?.cancel() }
}
