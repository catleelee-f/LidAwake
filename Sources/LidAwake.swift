import AppKit
import Foundation

struct PowerStatus {
    var disableSleep: Bool?
    var acSleepMinutes: Int?
    var raw: String
}

final class Shell {
    static func run(_ launchPath: String, arguments: [String]) -> (code: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return (1, error.localizedDescription)
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: data, encoding: .utf8) ?? ""
        return (process.terminationStatus, output.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    static func runAsAdmin(_ command: String) -> (code: Int32, output: String) {
        let script = "do shell script \(appleScriptString(command)) with administrator privileges"
        return run("/usr/bin/osascript", arguments: ["-e", script])
    }

    private static func appleScriptString(_ value: String) -> String {
        "\"" + value.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}

final class PowerManager {
    static func loadStatus() -> PowerStatus {
        let general = Shell.run("/usr/bin/pmset", arguments: ["-g"]).output
        let custom = Shell.run("/usr/bin/pmset", arguments: ["-g", "custom"]).output
        let raw = [general, custom].filter { !$0.isEmpty }.joined(separator: "\n\n")
        return PowerStatus(
            disableSleep: parseDisableSleep(from: general),
            acSleepMinutes: parseACSleepMinutes(from: custom),
            raw: raw
        )
    }

    static func setDisableSleep(_ enabled: Bool) -> (success: Bool, message: String) {
        let value = enabled ? "1" : "0"
        let result = Shell.runAsAdmin("/usr/bin/pmset -a disablesleep \(value)")
        return result.code == 0
            ? (true, enabled ? "已开启全局禁睡眠。" : "已恢复全局睡眠。")
            : (false, result.output.isEmpty ? "操作被取消或失败。" : result.output)
    }

    static func setACSleepDisabled(_ enabled: Bool) -> (success: Bool, message: String) {
        let value = enabled ? "0" : "10"
        let result = Shell.runAsAdmin("/usr/bin/pmset -c sleep \(value)")
        return result.code == 0
            ? (true, enabled ? "已设置插电时不睡眠。" : "已恢复插电睡眠为 10 分钟。")
            : (false, result.output.isEmpty ? "操作被取消或失败。" : result.output)
    }

    private static func parseDisableSleep(from output: String) -> Bool? {
        for line in output.components(separatedBy: .newlines) {
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            if let key = parts.first,
               ["disablesleep", "SleepDisabled"].contains(String(key)),
               let value = parts.dropFirst().first {
                return value == "1"
            }
        }
        return nil
    }

    private static func parseACSleepMinutes(from output: String) -> Int? {
        var inACSection = false

        for line in output.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("AC Power") {
                inACSection = true
                continue
            }
            if trimmed.hasSuffix("Power:") && !trimmed.hasPrefix("AC Power") {
                inACSection = false
            }
            guard inACSection else { continue }

            let parts = trimmed.split(whereSeparator: { $0 == " " || $0 == "\t" })
            if parts.first == "sleep", let value = parts.dropFirst().first {
                return Int(value)
            }
        }

        return nil
    }
}

final class MainWindowController: NSWindowController, NSWindowDelegate {
    private let globalSwitch = NSButton(checkboxWithTitle: "全局禁用系统睡眠（disablesleep 1）", target: nil, action: nil)
    private let acSwitch = NSButton(checkboxWithTitle: "仅插电时不睡眠（pmset -c sleep 0）", target: nil, action: nil)
    private let statusLabel = NSTextField(labelWithString: "正在读取状态...")
    private let rawText = NSTextView()
    private var isRefreshing = false

    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 430),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "合盖不休眠"
        window.center()
        self.init(window: window)
        window.delegate = self
        buildInterface()
        refreshStatus()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    private func buildInterface() {
        guard let contentView = window?.contentView else { return }

        let title = NSTextField(labelWithString: "Mac 合盖不休眠")
        title.font = .systemFont(ofSize: 24, weight: .semibold)

        let subtitle = NSTextField(labelWithString: "通过 pmset 切换系统睡眠策略。修改设置时会弹出管理员授权。")
        subtitle.textColor = .secondaryLabelColor

        globalSwitch.target = self
        globalSwitch.action = #selector(toggleGlobalSleep)
        acSwitch.target = self
        acSwitch.action = #selector(toggleACSleep)

        let refreshButton = NSButton(title: "刷新状态", target: self, action: #selector(refreshStatus))
        refreshButton.bezelStyle = .rounded

        let resetButton = NSButton(title: "恢复默认", target: self, action: #selector(resetDefaults))
        resetButton.bezelStyle = .rounded

        statusLabel.lineBreakMode = .byWordWrapping
        statusLabel.maximumNumberOfLines = 3

        rawText.isEditable = false
        rawText.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        rawText.textColor = .secondaryLabelColor
        rawText.backgroundColor = .textBackgroundColor

        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.documentView = rawText
        scrollView.borderType = .bezelBorder

        let buttonRow = NSStackView(views: [refreshButton, resetButton])
        buttonRow.orientation = .horizontal
        buttonRow.spacing = 10
        buttonRow.alignment = .leading

        let stack = NSStackView(views: [title, subtitle, globalSwitch, acSwitch, buttonRow, statusLabel, scrollView])
        stack.orientation = .vertical
        stack.spacing = 14
        stack.edgeInsets = NSEdgeInsets(top: 24, left: 24, bottom: 24, right: 24)
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            scrollView.heightAnchor.constraint(equalToConstant: 170)
        ])
    }

    @objc func refreshStatus() {
        guard !isRefreshing else { return }
        isRefreshing = true
        setControlsEnabled(false)
        statusLabel.stringValue = "正在读取 pmset 状态..."

        DispatchQueue.global(qos: .userInitiated).async {
            let status = PowerManager.loadStatus()
            DispatchQueue.main.async {
                self.apply(status)
                self.isRefreshing = false
                self.setControlsEnabled(true)
            }
        }
    }

    @objc private func toggleGlobalSleep() {
        let enabled = globalSwitch.state == .on
        runMutation { PowerManager.setDisableSleep(enabled) }
    }

    @objc private func toggleACSleep() {
        let enabled = acSwitch.state == .on
        runMutation { PowerManager.setACSleepDisabled(enabled) }
    }

    @objc private func resetDefaults() {
        runMutation {
            let disableResult = PowerManager.setDisableSleep(false)
            guard disableResult.success else { return disableResult }
            let acResult = PowerManager.setACSleepDisabled(false)
            return acResult.success ? (true, "已恢复：disablesleep 0，插电 sleep 10。") : acResult
        }
    }

    private func runMutation(_ mutation: @escaping () -> (success: Bool, message: String)) {
        setControlsEnabled(false)
        statusLabel.stringValue = "等待管理员授权..."

        DispatchQueue.global(qos: .userInitiated).async {
            let result = mutation()
            let status = PowerManager.loadStatus()
            DispatchQueue.main.async {
                self.apply(status)
                self.statusLabel.stringValue = result.message
                self.setControlsEnabled(true)
                if !result.success {
                    NSSound.beep()
                }
            }
        }
    }

    private func apply(_ status: PowerStatus) {
        globalSwitch.state = status.disableSleep == true ? .on : .off
        acSwitch.state = status.acSleepMinutes == 0 ? .on : .off

        let globalText = status.disableSleep.map { $0 ? "开启" : "关闭" } ?? "未发现 disablesleep 项"
        let acText = status.acSleepMinutes.map { $0 == 0 ? "不睡眠" : "\($0) 分钟后睡眠" } ?? "未读取到插电 sleep"
        statusLabel.stringValue = "当前状态：全局禁睡眠 \(globalText)；插电模式 \(acText)。"
        rawText.string = status.raw
    }

    private func setControlsEnabled(_ enabled: Bool) {
        globalSwitch.isEnabled = enabled
        acSwitch.isEnabled = enabled
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var mainWindowController: MainWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "☕"
        item.button?.toolTip = "合盖不休眠"

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "打开控制面板", action: #selector(showWindow), keyEquivalent: "o"))
        menu.addItem(NSMenuItem(title: "刷新状态", action: #selector(refreshWindow), keyEquivalent: "r"))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        menu.items.forEach { $0.target = self }
        item.menu = menu

        statusItem = item
        showWindow()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    @objc private func showWindow() {
        if mainWindowController == nil {
            mainWindowController = MainWindowController()
        }
        mainWindowController?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func refreshWindow() {
        showWindow()
        mainWindowController?.refreshStatus()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
