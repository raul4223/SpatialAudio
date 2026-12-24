import AppKit
import SwiftUI
import Combine

final class StatusPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { orderOut(nil) }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model = Model()
    private var item: NSStatusItem!
    private let checking = CommandLine.arguments.contains("--check-panel")
    private lazy var preferences = checking ? UserDefaults(suiteName: "br.raul.SpatialAudio.check")! : .standard
    private lazy var settings = DisplaySettings(defaults: preferences)
    private var subscriptions = Set<AnyCancellable>()
    private lazy var widget = WidgetWindow(model: model, settings: settings) { [weak self] in
        self?.show(fromWidget: true)
    }
    private lazy var welcome = Welcome(model: model, settings: settings)
    private var dismissing = false
    private var closedAt: TimeInterval = 0
    private var pendingShow: DispatchWorkItem?
    private var lastAnchor: CGRect = .zero
    private var shownPhase: Model.Phase?
    private lazy var shortcut = Shortcut { [weak self] in self?.model.toggle() }
    private var outsideClick: Any?
    private var localClick: Any?
    private lazy var host = NSHostingView(rootView: Panel(model: model, settings: settings, open: false))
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
        // The glass draws a faint square around itself. Clip it to the rounded
        // shape, which the window shadow then follows.
        let clip = NSView()
        clip.wantsLayer = true
        clip.layer?.cornerRadius = 24
        clip.layer?.cornerCurve = .continuous
        clip.layer?.masksToBounds = true
        glass.autoresizingMask = [.width, .height]
        clip.addSubview(glass)
        window.contentView = clip
        return window
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--preview") {
            preview(model)
            return
        }
        #if UPDATES
        if !checking { Updates.shared.start() }
        #endif
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        // A plain button action. An expanded interface session gets stuck when the
        // menu bar hides the icon while closing, and later clicks never arrive.
        item.button?.target = self
        item.button?.action = #selector(iconClicked)
        if checking {
            item.autosaveName = "SpatialAudioCheck"
            settings.mode = .both
            settings.widgetOrigin = nil
            settings.widgetSize = WidgetLayout.standard
        }
        // objectWillChange arrives before the new values, so read them on the next turn.
        model.objectWillChange.receive(on: DispatchQueue.main).prepend(()).sink { [weak self] in
            guard let self, let button = item.button, model.phase != shownPhase else { return }
            shownPhase = model.phase
            Self.configure(button, phase: model.phase, status: model.status)
        }.store(in: &subscriptions)
        settings.$mode.removeDuplicates().sink { [weak self] mode in
            self?.apply(mode)
        }.store(in: &subscriptions)
        if !checking {
            settings.$startsOnConnect.removeDuplicates().sink { [weak self] in self?.model.startsOnConnect = $0 }
                .store(in: &subscriptions)
            settings.$shortcut.removeDuplicates().sink { [weak self] in self?.shortcut.setEnabled($0) }
                .store(in: &subscriptions)
            settings.openWelcome = { [weak self] in self?.dismiss(); self?.welcome.present() }
            model.startIfConnected()
        }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
        center.addObserver(self, selector: #selector(sleep), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(dismiss), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            if !self.checking && !self.settings.introduced {
                self.welcome.present()
            } else if self.checking || self.settings.mode == .menu {
                self.show()
            }
            if self.checking {
                DispatchQueue.main.async { self.checkPanel() }
                return
            }
            if CommandLine.arguments.contains("--check-apple") { checkOutput(self.model) }
            if CommandLine.arguments.contains("--check-short") { checkOutput(self.model, seconds: 4) }
        }
    }

    private static func configure(_ button: NSStatusBarButton, phase: Model.Phase, status: String) {
        let on = [.playing, .waiting, .native].contains(phase)
        let image = Mark.menuBar(on: on, alert: phase == .problem || phase == .interrupted)
        image.accessibilityDescription = "SpatialAudio"
        button.image = image
        button.toolTip = "SpatialAudio · " + status + "\n" + tr("Option-clique para ligar ou desligar")
        button.setAccessibilityValue(status)
    }

    // spatialaudio://toggle, on, off and open, for the Shortcuts app and scripts.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme == "spatialaudio" {
            switch url.host() {
            case "toggle": model.toggle()
            case "on": model.turnOn()
            case "off": model.turnOff()
            case "open": DispatchQueue.main.async { self.show() }
            default: break
            }
        }
    }

    private func apply(_ mode: DisplayMode) {
        if mode.showsWidget && !widget.isVisible {
            widget.restorePosition()
            widget.orderFront(nil)
        }
        if !mode.showsMenu && item.isVisible { dismiss() }
        item.isVisible = mode.showsMenu
        if !mode.showsWidget { widget.orderOut(nil) }
    }

    @objc private func screensChanged() {
        dismiss()
        if settings.mode.showsWidget { widget.restorePosition() }
    }

    @objc private func iconClicked() {
        // Pressing the icon already closed an open panel. Do not open it again.
        let justClosed = ProcessInfo.processInfo.systemUptime - closedAt < 0.4
        if NSEvent.modifierFlags.contains(.option) {
            dismiss()
            model.toggle()
        } else if panel.isVisible {
            dismiss()
        } else if !justClosed {
            show(fromClick: true)
        }
    }

    @objc private func sleep() { dismiss(); model.willSleep() }
    @objc private func wake() { model.didWake() }
    @objc private func dismiss() {
        guard !dismissing else { return }
        pendingShow?.cancel()
        pendingShow = nil
        dismissing = true
        defer { dismissing = false }
        if panel.isVisible { closedAt = ProcessInfo.processInfo.systemUptime }
        panel.orderOut(nil)
        host.rootView.open = false
        host.layoutSubtreeIfNeeded() // A hidden window would put this off.
        model.setVisible(panel, false)
        item.button?.highlight(false)
        if let outsideClick { NSEvent.removeMonitor(outsideClick); self.outsideClick = nil }
        if let localClick { NSEvent.removeMonitor(localClick); self.localClick = nil }
    }

    private func show(fromWidget: Bool = false, fromClick clicked: Bool = false) {
        guard item != nil, let button = item.button else { return }
        let useWidget = fromWidget || !item.isVisible
        let source = useWidget ? widget : button.window
        let pointer = NSEvent.mouseLocation
        let cursorScreen = NSScreen.screens.first { $0.frame.contains(pointer) }
        guard let screen = (clicked ? cursorScreen : nil) ?? source?.screen ?? NSScreen.main else { return }
        // The status item can initially be a remote view with a zero-height frame.
        // In that case constrain the panel to the menu bar on the chosen display.
        let barHeight = max(NSStatusBar.system.thickness, screen.safeAreaInsets.top)
        let nearBar = screen.frame.maxY - pointer.y <= barHeight + 4
        let x = clicked && nearBar ? pointer.x : screen.visibleFrame.maxX - Panel.size.width / 2 - 6
        let fallback = CGRect(x: x - 19, y: screen.frame.maxY - barHeight, width: 38, height: barHeight)
        let anchor: CGRect
        if useWidget {
            let rect = widget.frame
            let below = rect.minY - screen.visibleFrame.minY >= Panel.size.height + 4
            anchor = CGRect(x: rect.minX, y: below ? rect.minY : rect.maxY + Panel.size.height + 8,
                            width: rect.width, height: 1)
        } else if let frame = source?.frame, Placement.isReady(frame, on: screen.frame) {
            anchor = frame
        } else {
            anchor = fallback
        }
        lastAnchor = anchor
        let window = panel
        let frame = Placement.frame(button: anchor, visible: screen.visibleFrame, size: Panel.size)
        window.setFrame(frame, display: true)
        host.frame = CGRect(origin: .zero, size: frame.size)
        host.rootView.open = true
        window.makeKeyAndOrderFront(nil)
        model.setVisible(window, true)
        // The button clears its highlight when the click ends, so set it after that.
        if !useWidget { DispatchQueue.main.async { button.highlight(window.isVisible) } }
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
        // The icon has to answer every click, however many times it is used.
        var answers = true
        for press in 0..<40 {
            closedAt = 0
            let before = panel.isVisible
            button.performClick(nil)
            answers = answers && panel.isVisible != before
            if press == 20 { screensChanged() }
        }
        // The press that closes the panel must not reopen it on release.
        if !panel.isVisible { show() }
        dismiss()
        button.performClick(nil)
        answers = answers && !panel.isVisible
        print("clicks=\(answers)")
        let modesValid = answers && checkModes(button)
        print(valid && closed && reopened && modesValid && !model.active ? "PASS: panel, modes, widget, icon" : "FAIL: panel or modes")
        dismiss()
        NSApp.terminate(nil)
    }

    private func checkModes(_ button: NSStatusBarButton) -> Bool {
        Self.configure(button, phase: .playing, status: "")
        let icon = button.image?.isTemplate == true && button.contentTintColor == nil
        Self.configure(button, phase: .off, status: "")
        let both = item.isVisible && widget.isVisible && widget.level.rawValue < NSWindow.Level.normal.rawValue
        settings.mode = .desktop
        let desktop = !item.isVisible && !panel.isVisible && widget.isVisible
        let top = widget.frame.maxY
        widget.resizeWidget(to: WidgetLayout.minimum)
        let minimum = widget.frame.size == WidgetLayout.minimum && widget.frame.maxY == top
        widget.resizeWidget(to: WidgetLayout.standard)
        let expanded = widget.frame.size == WidgetLayout.standard && widget.frame.maxY == top
        let custom = CGSize(width: 158, height: 141)
        widget.resizeWidget(to: custom)
        let moved = widget.frame.origin.applying(CGAffineTransform(translationX: -12, y: -16))
        widget.setFrameOrigin(moved)
        let saved = DisplaySettings(defaults: preferences)
        let persisted = saved.mode == .desktop && saved.widgetOrigin == moved && saved.widgetSize == custom
        show(fromWidget: true)
        let accessible = panel.isVisible && panel.screen?.visibleFrame.contains(panel.frame) == true
        dismiss()
        settings.mode = .menu
        let menu = item.isVisible && !widget.isVisible
        settings.mode = .both
        let restored = item.isVisible && widget.isVisible && widget.frame == CGRect(origin: moved, size: custom) &&
            widget.screen?.visibleFrame.contains(widget.frame) == true
        print("icon=\(icon) both=\(both) desktop=\(desktop) persisted=\(persisted) accessible=\(accessible) menu=\(menu) restored=\(restored)")
        print("minimum=\(minimum) expanded=\(expanded) size=\(widget.frame.size)")
        return icon && both && desktop && minimum && expanded && persisted && accessible && menu && restored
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
