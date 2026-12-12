import AppKit
import SwiftUI
import Combine

final class StatusPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { orderOut(nil) }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSStatusItemExpandedInterfaceDelegate {
    private let model = Model()
    private var item: NSStatusItem!
    private var subscription: AnyCancellable?
    private var dismissing = false
    private var pendingShow: DispatchWorkItem?
    private var lastAnchor: CGRect = .zero
    private var outsideClick: Any?
    private var localClick: Any?
    private lazy var host = NSHostingView(rootView: Panel(model: model))
    private lazy var panel: StatusPanel = {
        let window = StatusPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
        window.title = "SpatialAudio"
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isReleasedWhenClosed = false
        window.level = .popUpMenu
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
        window.hidesOnDeactivate = false
        window.isExcludedFromWindowsMenu = true
        window.delegate = self
        let glass = NSGlassEffectView()
        glass.style = .regular
        glass.cornerRadius = 24
        host.sizingOptions = []
        glass.contentView = host
        window.contentView = glass
        return window
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--preview") {
            preview(model)
            return
        }
        #if UPDATES
        if !CommandLine.arguments.contains("--check-panel") { Updates.shared.start() }
        #endif
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = item.button else { return }
        item.expandedInterfaceDelegate = self
        let symbol = NSImage(systemSymbolName: "person.spatialaudio.fill", accessibilityDescription: "SpatialAudio")
        button.image = symbol?.withSymbolConfiguration(.init(pointSize: 15, weight: .regular)) ?? symbol
        subscription = model.$active.sink { [weak button] active in
            button?.toolTip = active ? "SpatialAudio ligado" : "SpatialAudio desligado"
            button?.contentTintColor = active ? .controlAccentColor : nil
        }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleep), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(dismiss), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(dismiss),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            self.show()
            if CommandLine.arguments.contains("--check-panel") {
                DispatchQueue.main.async { self.checkPanel() }
                return
            }
            if CommandLine.arguments.contains("--check-apple") { checkOutput(self.model) }
            if CommandLine.arguments.contains("--check-short") { checkOutput(self.model, seconds: 4) }
        }
    }

    func statusItem(_ statusItem: NSStatusItem, didBegin session: NSStatusItemExpandedInterfaceSession) {
        if panel.isVisible { dismiss() } else { show() }
    }

    func statusItemDidEndExpandedInterfaceSession(_ statusItem: NSStatusItem, animated: Bool) {
        dismiss()
    }

    @objc private func sleep() { dismiss(); model.stop() }
    @objc private func dismiss() {
        guard !dismissing else { return }
        pendingShow?.cancel()
        pendingShow = nil
        dismissing = true
        defer { dismissing = false }
        item.expandedInterfaceSession?.cancel()
        panel.orderOut(nil)
        item.button?.highlight(false)
        if let outsideClick { NSEvent.removeMonitor(outsideClick); self.outsideClick = nil }
        if let localClick { NSEvent.removeMonitor(localClick); self.localClick = nil }
    }

    private func show() {
        guard let button = item.button, let source = button.window else { return }
        let pointer = NSEvent.mouseLocation
        let clicked = item.expandedInterfaceSession != nil
        let cursorScreen = NSScreen.screens.first { $0.frame.contains(pointer) }
        guard let screen = (clicked ? cursorScreen : nil) ?? source.screen ?? NSScreen.main else { return }
        // The status item can initially be a remote view with a zero-height frame.
        // In that case constrain the panel to the menu bar on the chosen display.
        let barHeight = max(NSStatusBar.system.thickness, screen.safeAreaInsets.top)
        let nearBar = screen.frame.maxY - pointer.y <= barHeight + 4
        let x = clicked && nearBar ? pointer.x : screen.visibleFrame.maxX - Panel.size.width / 2 - 6
        let fallback = CGRect(x: x - 19, y: screen.frame.maxY - barHeight, width: 38, height: barHeight)
        let anchor = Placement.isReady(source.frame, on: screen.frame) ? source.frame : fallback
        lastAnchor = anchor
        let window = panel
        let frame = Placement.frame(button: anchor, visible: screen.visibleFrame, size: Panel.size)
        window.setFrame(frame, display: true)
        host.frame = CGRect(origin: .zero, size: frame.size)
        window.makeKeyAndOrderFront(nil)
        button.highlight(true)
        if anchor == fallback { alignWhenReady(on: screen) }
        guard outsideClick == nil else { return }
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        outsideClick = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in self?.dismiss() }
        localClick = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53 { self.dismiss(); return nil }
                if event.modifierFlags.contains(.command) && event.charactersIgnoringModifiers == "q" {
                    NSApp.terminate(nil)
                    return nil
                }
            } else if event.window !== self.panel && event.window !== self.item.button?.window && event.window?.level != .popUpMenu {
                self.dismiss()
            }
            return event
        }
    }
    private func alignWhenReady(on screen: NSScreen, remaining: Int = 20) {
        pendingShow?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.panel.isVisible, let anchor = self.item.button?.window?.frame else { return }
            if Placement.isReady(anchor, on: screen.frame) {
                self.lastAnchor = anchor
                let rect = Placement.frame(button: anchor, visible: screen.visibleFrame, size: Panel.size)
                self.panel.setFrame(rect, display: true)
            } else if remaining > 1 {
                self.alignWhenReady(on: screen, remaining: remaining - 1)
            }
        }
        pendingShow = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: work)
    }

    // Exercise the actual AppKit panel on its display without starting capture.
    private func checkPanel() {
        guard let button = item.button, let source = button.window, let screen = source.screen else {
            print("FAIL: status item is not on a display")
            NSApp.terminate(nil)
            return
        }
        let anchor = lastAnchor
        print("status=\(source.frame)")
        let rect = panel.frame
        let gap = anchor.minY - rect.maxY
        let valid = panel.isVisible && screen.visibleFrame.contains(rect) &&
            gap >= 4 && gap < 12 && host.frame.size == Panel.size && rect.size == Panel.size
        print("panel=\(rect) visible=\(screen.visibleFrame) button=\(anchor) gap=\(gap)")
        print("visible=\(panel.isVisible) host=\(host.frame) valid=\(valid)")
        dismiss()
        let closed = !panel.isVisible && outsideClick == nil && localClick == nil
        show()
        let reopened = panel.isVisible && panel.frame == rect
        print("closed=\(closed) reopened=\(reopened) frame=\(panel.frame)")
        print(valid && closed && reopened && !model.active ? "PASS: visible, dismissed, reopened" : "FAIL: panel")
        dismiss()
        NSApp.terminate(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        if panel.isVisible { dismiss() }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return true
    }
    func applicationWillTerminate(_ notification: Notification) { model.stop() }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
