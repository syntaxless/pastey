import AppKit

final class SettingsWindow: NSObject {
    private let window: NSWindow
    private let address = NSTextField()
    private let key = NSSecureTextField()
    private let status = NSTextField(labelWithString: "")

    override init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 230),
                          styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Pastey Settings"
        window.isReleasedWhenClosed = false
        super.init()

        let help = NSTextField(wrappingLabelWithString:
            "Open your Pastey site, sign in, tap Settings, and copy the shortcut address. Paste it here; the key inside it is kept in your Keychain.")
        help.font = .systemFont(ofSize: 12)
        address.placeholderString = "https://media.example.com/share.php?key=…"
        key.placeholderString = "Key (only if your address has none)"
        let save = NSButton(title: "Save", target: self, action: #selector(save))
        save.keyEquivalent = "\r"
        status.font = .systemFont(ofSize: 12)

        let stack = NSStackView(views: [help, labeled("Address", address), labeled("Key", key), status, save])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        window.contentView = stack
        help.widthAnchor.constraint(equalToConstant: 428).isActive = true
        address.widthAnchor.constraint(equalToConstant: 340).isActive = true
        key.widthAnchor.constraint(equalToConstant: 340).isActive = true
    }

    private func labeled(_ t: String, _ f: NSView) -> NSView {
        let l = NSTextField(labelWithString: t)
        l.widthAnchor.constraint(equalToConstant: 70).isActive = true
        let s = NSStackView(views: [l, f])
        s.spacing = 8
        return s
    }

    func show() {
        address.stringValue = Config.uploadURL?.absoluteString ?? ""
        key.stringValue = ""
        status.stringValue = Config.isConfigured ? "Saved. Leave the key blank to keep it." : ""
        NSApp.activate(ignoringOtherApps: true)
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func save() {
        if address.stringValue == Config.uploadURL?.absoluteString, key.stringValue.isEmpty, Config.key != nil {
            window.close()
            return
        }
        if let err = Config.save(address: address.stringValue, key: key.stringValue) {
            status.textColor = .systemRed
            status.stringValue = err
        } else {
            window.close()
        }
    }
}
