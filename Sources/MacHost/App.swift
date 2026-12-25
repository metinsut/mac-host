import AppKit
import SwiftUI

@main
struct MacHostApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let store = ServerStore()
    private let loginItem = LoginItem()
    private let popover = NSPopover()
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = MenuBarIcon.make()
        item.button?.toolTip = "Açık sunucular"
        item.button?.target = self
        item.button?.action = #selector(togglePopover)
        statusItem = item

        let controller = NSHostingController(
            rootView: ServerListView(store: store, loginItem: loginItem) { [weak self] in self?.popover.performClose(nil) }
        )
        controller.sizingOptions = .preferredContentSize
        popover.contentViewController = controller
        popover.behavior = .transient
        popover.delegate = self

        loginItem.enableOnFirstLaunch()
    }

    @objc private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
        } else if let button = statusItem?.button {
            NSApp.activate()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func popoverWillShow(_ notification: Notification) {
        loginItem.reload()
        store.startPolling()
    }

    func popoverDidClose(_ notification: Notification) { store.stopPolling() }
}
