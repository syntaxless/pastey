import AppKit
import UserNotifications
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private var statusItem: NSStatusItem!
    private let menu = NSMenu()
    private let uploader = Uploader()
    private var recent: [(title: String, link: String)] = []
    private var busy = 0
    private var settings: SettingsWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }

        statusItem = NSStatusItem.systemBar()
        setIcon(progress: nil)
        menu.delegate = self
        statusItem.menu = menu

        // The drop target sits on top of the button; clicks fall through to it.
        if let button = statusItem.button {
            let drop = DropView(frame: button.bounds)
            drop.autoresizingMask = [.width, .height]
            drop.onDrop = { [weak self] urls in self?.start(urls) }
            button.addSubview(drop)
        }
        if !Config.isConfigured { openSettings() }
    }

    func application(_ application: NSApplication, open urls: [URL]) { start(urls) }

    // MARK: Uploading

    private func start(_ urls: [URL]) {
        let files = urls.filter { u in
            var isDir: ObjCBool = false
            return FileManager.default.fileExists(atPath: u.path, isDirectory: &isDir) && !isDir.boolValue
        }
        guard !files.isEmpty else { return notify("Pastey", "Folders can't be uploaded. Zip it first.") }
        guard Config.isConfigured else { return openSettings() }
        busy += 1
        setIcon(progress: 0)
        uploader.onProgress = { [weak self] p in DispatchQueue.main.async { self?.setIcon(progress: p) } }
        let label = files.count == 1 ? files[0].lastPathComponent : "\(files.count) files"
        Task { @MainActor in
            defer {
                busy -= 1
                if busy == 0 { setIcon(progress: nil) }
            }
            do {
                let result = try await uploader.upload(files)
                let link = result.links.joined(separator: "\n")
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(link, forType: .string)
                recent.insert((label, result.links[0]), at: 0)
                recent = Array(recent.prefix(8))
                notify("Link copied", "\(label) is up: \(result.links[0])")
            } catch {
                notify("Upload failed", error.localizedDescription)
            }
        }
    }

    @objc private func pickFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK { start(panel.urls) }
    }

    @objc private func uploadClipboardFiles() {
        let urls = NSPasteboard.general.readObjects(forClasses: [NSURL.self],
                                                    options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        if urls.isEmpty { notify("Pastey", "No files on the clipboard.") } else { start(urls) }
    }

    @objc private func copyRecent(_ item: NSMenuItem) {
        guard let link = item.representedObject as? String else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(link, forType: .string)
    }

    @objc private func openSettings() {
        if settings == nil { settings = SettingsWindow() }
        settings?.show()
    }

    // MARK: UI

    private func setIcon(progress: Double?) {
        guard let button = statusItem.button else { return }
        let img = NSImage(systemSymbolName: "arrow.up.doc", accessibilityDescription: "Pastey")
        img?.isTemplate = true
        button.image = img
        if let p = progress, busy > 0 {
            button.title = " \(Int(p * 100))%"
        } else {
            button.title = ""
        }
    }

    private func notify(_ title: String, _ body: String) {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .sound])
    }
}

extension AppDelegate: NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle: "Drop files on the icon, or…", action: nil, keyEquivalent: "").isEnabled = false
        menu.addItem(withTitle: "Upload Files…", action: #selector(pickFiles), keyEquivalent: "o").target = self
        menu.addItem(withTitle: "Upload Files Copied in Finder", action: #selector(uploadClipboardFiles), keyEquivalent: "").target = self
        if !recent.isEmpty {
            menu.addItem(.separator())
            menu.addItem(withTitle: "Recent (click to copy link)", action: nil, keyEquivalent: "").isEnabled = false
            for r in recent {
                let it = NSMenuItem(title: r.title, action: #selector(copyRecent(_:)), keyEquivalent: "")
                it.target = self
                it.representedObject = r.link
                menu.addItem(it)
            }
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Quit Pastey", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }
}

private extension NSStatusItem {
    static func systemBar() -> NSStatusItem {
        NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    }
}

/// Transparent view that accepts file drops and forwards clicks to the button.
final class DropView: NSView {
    var onDrop: (([URL]) -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { fatalError() }

    // Pass clicks on to the status button so the menu still opens.
    override func mouseDown(with event: NSEvent) { superview?.mouseDown(with: event) }
    override func rightMouseDown(with event: NSEvent) { superview?.rightMouseDown(with: event) }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self],
                                                         options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        guard !urls.isEmpty else { return false }
        onDrop?(urls)
        return true
    }
}
