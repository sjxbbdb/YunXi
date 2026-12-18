import SwiftUI
import AppKit

extension Notification.Name {
    static let yunxiNewChat = Notification.Name("yunxi.newChat")
    static let yunxiOpenCapabilities = Notification.Name("yunxi.openCapabilities")
}

@main
struct YunXiChatApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("云熙") {
            ChatView()
        }
        .windowStyle(.hiddenTitleBar)

        Window("云熙的能力", id: "capabilities") {
            CapabilityView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.applicationIconImage = Self.makeIcon()
        buildMenu()
        ChatService.shared.start()
        if let text = ProcessInfo.processInfo.environment["YUNXI_AUTOSEND"], !text.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                ChatService.shared.send(text)
            }
        }
        Self.snapshotForDebugIfNeeded()
    }

    /// 调试用：设置 YUNXI_SNAPSHOT=/path.png 时，启动 2.5s 后把自身窗口内容渲染到该 PNG（不需要屏幕录制权限）。
    private static func snapshotForDebugIfNeeded() {
        guard let path = ProcessInfo.processInfo.environment["YUNXI_SNAPSHOT"], !path.isEmpty else { return }
        let delay = Double(ProcessInfo.processInfo.environment["YUNXI_SNAPSHOT_DELAY"] ?? "") ?? 2.5
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard let window = NSApp.windows.first(where: { $0.isVisible }),
                  let view = window.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            if let data = rep.representation(using: .png, properties: [:]) {
                try? data.write(to: URL(fileURLWithPath: path))
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        ChatService.shared.stop()
    }

    // MARK: 菜单

    private func buildMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        appMenu.addItem(
            withTitle: "关于 云熙",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: "新会话",
            action: #selector(newChat),
            keyEquivalent: "n"
        ).target = self
        appMenu.addItem(
            withTitle: "能力面板",
            action: #selector(openCapabilities),
            keyEquivalent: "i"
        ).target = self
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: "退出 云熙",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        NSApp.mainMenu = mainMenu
    }

    @objc private func newChat() {
        ChatService.shared.newChat()
    }

    @objc private func openCapabilities() {
        NotificationCenter.default.post(name: .yunxiOpenCapabilities, object: nil)
    }

    // MARK: 图标

    private static func makeIcon() -> NSImage {
        let size = NSSize(width: 512, height: 512)
        let image = NSImage(size: size)
        image.lockFocus()
        defer { image.unlockFocus() }
        let rect = NSRect(origin: .zero, size: size)
        let path = NSBezierPath(roundedRect: rect.insetBy(dx: 26, dy: 26), xRadius: 112, yRadius: 112)
        let gradient = NSGradient(colors: [
            NSColor(calibratedRed: 0.30, green: 0.12, blue: 0.17, alpha: 1),
            NSColor(calibratedRed: 0.62, green: 0.28, blue: 0.38, alpha: 1),
            NSColor(calibratedRed: 0.80, green: 0.45, blue: 0.52, alpha: 1),
        ])
        gradient?.draw(in: path, angle: -70)
        let text = "熙" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 250, weight: .thin),
            .foregroundColor: NSColor.white.withAlphaComponent(0.94),
        ]
        let textSize = text.size(withAttributes: attrs)
        text.draw(
            at: NSPoint(x: (size.width - textSize.width) / 2, y: (size.height - textSize.height) / 2 - 6),
            withAttributes: attrs
        )
        return image
    }
}
