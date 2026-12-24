import AppKit
import UniformTypeIdentifiers

// MARK: - Helpers

let applicationsDir = "/Applications"

func normalizeAppPath(_ raw: String) -> String {
    var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    let quotes: Set<Character> = ["\"", "'", "\u{201C}", "\u{201D}", "\u{2018}", "\u{2019}", "\u{300C}", "\u{300D}"]
    while s.count >= 2, let f = s.first, let l = s.last, quotes.contains(f), quotes.contains(l) {
        s = String(s.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    // Strip a trailing slash (e.g. pasted "fm.app/")
    while s.count > 1 && s.hasSuffix("/") { s.removeLast() }
    guard !s.isEmpty else { return "" }
    if s.hasPrefix("~") { s = (s as NSString).expandingTildeInPath }
    if !s.contains("/") { s = applicationsDir + "/" + s }
    if !s.lowercased().hasSuffix(".app") { s += ".app" }
    return (s as NSString).standardizingPath
}

struct CommandResult {
    let status: Int32
    let output: String
}

func runProcess(_ executable: String, _ args: [String]) -> CommandResult {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: executable)
    p.arguments = args
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = pipe
    p.standardInput = FileHandle.nullDevice
    do {
        try p.run()
    } catch {
        return CommandResult(status: -1, output: "Could not launch \(executable): \(error.localizedDescription)")
    }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return CommandResult(status: p.terminationStatus, output: String(data: data, encoding: .utf8) ?? "")
}

func shellQuote(_ s: String) -> String {
    return "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
}

func appleScriptStringLiteral(_ s: String) -> String {
    let escaped = s.replacingOccurrences(of: "\\", with: "\\\\")
                   .replacingOccurrences(of: "\"", with: "\\\"")
    return "\"" + escaped + "\""
}

func isPermissionError(_ output: String) -> Bool {
    let o = output.lowercased()
    return o.contains("permission denied") || o.contains("operation not permitted") || o.contains("not permitted")
}

enum SignOutcome {
    case success(elevated: Bool)
    case cancelled
    case failure(String)
}

func signApp(at path: String) -> SignOutcome {
    let xattr = runProcess("/usr/bin/xattr", ["-cr", path])
    var failed: CommandResult? = xattr.status == 0 ? nil : xattr
    if failed == nil {
        let sign = runProcess("/usr/bin/codesign", ["--force", "--deep", "--sign", "-", path])
        if sign.status != 0 { failed = sign }
    }
    guard let failure = failed else { return .success(elevated: false) }

    if isPermissionError(failure.output) {
        let q = shellQuote(path)
        let shellCmd = "/usr/bin/xattr -cr \(q) && /usr/bin/codesign --force --deep --sign - \(q)"
        let script = "do shell script " + appleScriptStringLiteral(shellCmd) + " with administrator privileges"
        let admin = runProcess("/usr/bin/osascript", ["-e", script])
        if admin.status == 0 { return .success(elevated: true) }
        if admin.output.contains("-128") || admin.output.lowercased().contains("user canceled") {
            return .cancelled
        }
        let msg = admin.output.trimmingCharacters(in: .whitespacesAndNewlines)
        return .failure(msg.isEmpty ? failure.output : msg)
    }
    let msg = failure.output.trimmingCharacters(in: .whitespacesAndNewlines)
    return .failure(msg.isEmpty ? "Command exited with status \(failure.status)." : msg)
}

// MARK: - App delegate / UI

final class AppDelegate: NSObject, NSApplicationDelegate, NSTextFieldDelegate, NSWindowDelegate {
    var window: NSWindow!
    var inputField: NSTextField!
    var chooseButton: NSButton!
    var signButton: NSButton!
    var spinner: NSProgressIndicator!
    var statusLabel: NSTextField!
    var isRunning = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        buildWindow()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(inputField)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        window.makeKeyAndOrderFront(nil)
        return true
    }

    // MARK: Menu

    func buildMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About AppSigner", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide AppSigner", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit AppSigner", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Delete", action: #selector(NSText.delete(_:)), keyEquivalent: "")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu

        let windowItem = NSMenuItem()
        mainMenu.addItem(windowItem)
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Minimise", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowItem.submenu = windowMenu
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    // MARK: Window

    func buildWindow() {
        let width: CGFloat = 460, height: CGFloat = 210
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                          styleMask: [.titled, .closable, .miniaturizable],
                          backing: .buffered, defer: false)
        window.title = "AppSigner"
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()

        let content = window.contentView!

        let title = NSTextField(labelWithString: "Clear quarantine & re-sign an app")
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 20, y: 170, width: 420, height: 22)
        content.addSubview(title)

        let hint = NSTextField(labelWithString: "Enter the app name (e.g. fm.app), or choose it from /Applications.")
        hint.font = .systemFont(ofSize: 12)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 20, y: 150, width: 420, height: 17)
        content.addSubview(hint)

        inputField = NSTextField(frame: NSRect(x: 20, y: 112, width: 296, height: 26))
        inputField.placeholderString = "e.g. fm.app"
        inputField.font = .systemFont(ofSize: 13)
        inputField.delegate = self
        inputField.target = self
        inputField.action = #selector(signPressed(_:))
        content.addSubview(inputField)

        chooseButton = NSButton(title: "Choose App…", target: self, action: #selector(choosePressed(_:)))
        chooseButton.bezelStyle = .rounded
        chooseButton.frame = NSRect(x: 322, y: 109, width: 118, height: 32)
        content.addSubview(chooseButton)

        signButton = NSButton(title: "Sign", target: self, action: #selector(signPressed(_:)))
        signButton.bezelStyle = .rounded
        signButton.keyEquivalent = "\r"
        signButton.frame = NSRect(x: 350, y: 70, width: 90, height: 32)
        content.addSubview(signButton)

        spinner = NSProgressIndicator(frame: NSRect(x: 20, y: 76, width: 18, height: 18))
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        content.addSubview(spinner)

        statusLabel = NSTextField(wrappingLabelWithString: "")
        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.isSelectable = true
        statusLabel.frame = NSRect(x: 20, y: 12, width: 420, height: 54)
        content.addSubview(statusLabel)
    }

    // MARK: Status

    func setStatus(_ text: String, color: NSColor) {
        statusLabel.stringValue = text
        statusLabel.textColor = color
    }

    func setBusy(_ busy: Bool) {
        isRunning = busy
        inputField.isEnabled = !busy
        chooseButton.isEnabled = !busy
        signButton.isEnabled = !busy
        if busy { spinner.startAnimation(nil) } else { spinner.stopAnimation(nil) }
    }

    // MARK: Actions

    @objc func choosePressed(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.title = "Choose an app"
        panel.prompt = "Choose"
        panel.directoryURL = URL(fileURLWithPath: applicationsDir, isDirectory: true)
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.treatsFilePackagesAsDirectories = false
        panel.allowedContentTypes = [.applicationBundle]
        panel.beginSheetModal(for: window) { [weak self] response in
            guard let self = self, response == .OK, let url = panel.url else { return }
            let parent = url.deletingLastPathComponent().standardizedFileURL.path
            if parent == applicationsDir {
                self.inputField.stringValue = url.lastPathComponent
            } else {
                self.inputField.stringValue = url.path
            }
            self.setStatus("", color: .labelColor)
            self.window.makeFirstResponder(self.inputField)
        }
    }

    @objc func signPressed(_ sender: Any?) {
        guard !isRunning else { return }
        let raw = inputField.stringValue
        let path = normalizeAppPath(raw)
        guard !path.isEmpty else {
            setStatus("Please enter an app name or choose an app first.", color: .systemRed)
            NSSound.beep()
            return
        }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else {
            setStatus("Not found: \(path)", color: .systemRed)
            NSSound.beep()
            return
        }

        let name = (path as NSString).lastPathComponent
        setBusy(true)
        setStatus("Working on \(name)…", color: .secondaryLabelColor)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let outcome = signApp(at: path)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.setBusy(false)
                switch outcome {
                case .success(let elevated):
                    let suffix = elevated ? " (with administrator privileges)" : ""
                    self.setStatus("Success — \(name) cleared and re-signed.\(suffix)", color: .systemGreen)
                case .cancelled:
                    self.setStatus("Cancelled — administrator authorisation was not given.", color: .systemOrange)
                case .failure(let message):
                    self.setStatus("Failed — \(name):\n\(message)", color: .systemRed)
                }
                self.window.makeFirstResponder(self.inputField)
            }
        }
    }

    func controlTextDidChange(_ obj: Notification) {
        if !isRunning { setStatus("", color: .labelColor) }
    }
}

// MARK: - Entry point

let args = CommandLine.arguments
if args.count >= 3 && args[1] == "--normalize" {
    print(normalizeAppPath(args[2]))
    exit(0)
}
if args.count >= 3 && args[1] == "--sign" {
    // Headless mode (testing): same logic as the Sign button.
    let path = normalizeAppPath(args[2])
    var isDir: ObjCBool = false
    guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else {
        print("Not found: \(path)"); exit(2)
    }
    switch signApp(at: path) {
    case .success(let e): print("Success — \((path as NSString).lastPathComponent) cleared and re-signed.\(e ? " (elevated)" : "")"); exit(0)
    case .cancelled: print("Cancelled"); exit(3)
    case .failure(let m): print("Failed: \(m)"); exit(1)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
