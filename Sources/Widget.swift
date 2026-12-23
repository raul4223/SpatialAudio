import SwiftUI

// Resolve the property wrapper explicitly on Command Line Tools without SwiftUIMacros.
private typealias LocalState<Value> = SwiftUI.State<Value>

struct DesktopWidget: View {
    @ObservedObject var model: Model
    let settings: DisplaySettings
    let openPanel: () -> Void
    var resize: ((CGSize) -> Void)? = nil
    @LocalState private var hovering = false

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let shape = RoundedRectangle(cornerRadius: min(36, min(size.width, size.height) * 0.22),
                                         style: .continuous)
            ZStack {
                // WindowServer passes fully transparent pixels through to the desktop
                // before SwiftUI can evaluate contentShape. Keep the glass draggable.
                shape.fill(Color.black.opacity(0.02))
                    .contentShape(shape)
                    .gesture(WindowDragGesture())
                if WidgetLayout.isCompact(size) {
                    compact(size)
                } else {
                    expanded(size)
                }
            }
            .frame(width: size.width, height: size.height)
            .contentShape(shape)
            .contextMenu { DisplayMenuItems(settings: settings, openPanel: openPanel, resize: resize) }
            .onHover { hovering = $0 }
            .buttonStyle(.glass)
            .background { WidgetGlass(shape: shape) }
            .controlSize(.large)
            .environment(\.appearsActive, true)
            .materialActiveAppearance(.active)
            .environment(\.colorScheme, .dark)
        }
    }

    private var options: some View {
        DisplayMenu(settings: settings, openPanel: openPanel, resize: resize)
    }

    private func artwork(_ diameter: CGFloat) -> some View {
        Group {
            if diameter < 40 {
                SmallArtwork(active: model.active)
            } else {
                LiveWidgetArtwork(meter: model.meter, active: model.active)
                    .scaleEffect(diameter / 170)
            }
        }
            .frame(width: diameter, height: diameter)
            .contentShape(Rectangle())
            .gesture(WindowDragGesture())
            .help(tr("Arraste para mover o widget"))
    }

    private func compact(_ size: CGSize) -> some View {
        let side = min(size.width, size.height)
        let diameter = min(36, side * 0.24)
        let buttonSize = min(68, side * 0.46)
        return ZStack(alignment: .topLeading) {
            HStack {
                artwork(diameter)
                Spacer()
                options.opacity(hovering ? 1 : 0)
            }
            .padding(.horizontal, 9).padding(.top, 7)
            Group {
                if WidgetLayout.iconOnly(size) {
                    PowerButton(model: model, iconDiameter: buttonSize)
                        .buttonStyle(.plain)
                } else {
                    PowerButton(model: model)
                        .frame(width: min(166, size.width * 0.68))
                }
            }
            .position(x: size.width / 2, y: size.height / 2 + 6)
            .help(model.hint)
            // The compact widget has no text, so a badge tells the state apart.
            if let badge = StateBadge(phase: model.phase) {
                Button(action: openPanel) { badge }
                    .buttonStyle(.plain)
                    .help(model.hint)
                    .position(x: size.width / 2 + buttonSize * 0.38, y: size.height / 2 + 6 + buttonSize * 0.38)
            }
        }
    }

    private func expanded(_ size: CGSize) -> some View {
        let diameter = min(size.height - 10, size.width * 0.455, 360)
        return HStack(spacing: 6) {
            artwork(diameter)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    Text("SpatialAudio")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .gesture(WindowDragGesture())
                    options
                }
                Spacer(minLength: 4)
                Text(model.output.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1).truncationMode(.middle).help(model.output.name)
                if model.phase == .problem || !model.usable && !model.interrupted {
                    Button(tr("Verificar saída…"), action: openPanel)
                        .buttonStyle(.link)
                        .help(model.hint)
                } else {
                    HStack(spacing: 5) {
                        Circle().fill(model.phase.color)
                            .frame(width: 7, height: 7)
                        Text(model.status).font(.subheadline).lineLimit(1)
                    }
                    .foregroundStyle(.secondary)
                    .padding(.top, 3)
                }
                Spacer(minLength: 4)
                PowerButton(model: model)
            }
            .frame(maxWidth: 300, maxHeight: 200)
            .padding(.vertical, min(20, size.height * 0.1))
        }
        .padding(.leading, 6).padding(.trailing, 20)
    }
}

struct StateBadge: View {
    let phase: Model.Phase
    private let symbol: String

    init?(phase: Model.Phase) {
        self.phase = phase
        switch phase {
        case .problem: symbol = "exclamationmark"
        case .interrupted: symbol = "pause.fill"
        case .native: symbol = "waveform"
        default: return nil
        }
    }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.black)
            .frame(width: 20, height: 20)
            .background(Circle().fill(phase.color))
            .accessibilityLabel(tr("Abrir painel"))
    }
}

// Keep the desktop glass dark independently of the menu panel and macOS theme.
private struct WidgetGlass: View {
    let shape: RoundedRectangle

    var body: some View {
        let edge = LinearGradient(stops: [
            .init(color: .white.opacity(0.31), location: 0),
            .init(color: .white.opacity(0.09), location: 0.15),
            .init(color: .white.opacity(0.025), location: 0.5),
            .init(color: .white.opacity(0.08), location: 0.86),
            .init(color: .white.opacity(0.26), location: 1)
        ], startPoint: .top, endPoint: .bottom)
        shape.fill(Color(white: 0.17).opacity(0.36))
            .glassEffect(.clear, in: shape)
            .overlay {
                shape.strokeBorder(edge, lineWidth: 0.7)
                shape.strokeBorder(edge, lineWidth: 2.5)
                    .blur(radius: 2.5)
                    .opacity(0.38)
                    .clipShape(shape)
            }
            .allowsHitTesting(false)
    }
}

final class WidgetWindow: NSPanel, NSWindowDelegate {
    private let settings: DisplaySettings
    private let model: Model

    init(model: Model, settings: DisplaySettings, openPanel: @escaping () -> Void) {
        self.settings = settings
        self.model = model
        super.init(contentRect: CGRect(origin: .zero, size: WidgetLayout.standard),
                   styleMask: [.borderless, .nonactivatingPanel, .resizable], backing: .buffered, defer: false)
        title = tr("SpatialAudio na Mesa")
        appearance = NSAppearance(named: .darkAqua)
        minSize = WidgetLayout.minimum
        acceptsMouseMovedEvents = true
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        hidesOnDeactivate = false
        isExcludedFromWindowsMenu = true
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        let view = DesktopWidget(model: model, settings: settings, openPanel: openPanel,
                                 resize: { [weak self] size in self?.resizeWidget(to: size) })
        let host = NSHostingView(rootView: view)
        host.sizingOptions = []
        host.autoresizingMask = [.width, .height]
        host.frame = CGRect(origin: .zero, size: WidgetLayout.standard)
        contentView = host
        delegate = self
    }

    func restorePosition() {
        let screens = NSScreen.screens.map(\.visibleFrame)
        guard let rect = Placement.widget(origin: settings.widgetOrigin, screens: screens, size: settings.widgetSize) else { return }
        setFrame(rect, display: true)
    }

    func resizeWidget(to size: CGSize) {
        let origin = CGPoint(x: frame.minX, y: frame.maxY - size.height)
        guard let screen, let rect = Placement.widget(origin: origin, screens: [screen.visibleFrame], size: size) else { return }
        setFrame(rect, display: true)
    }

    func windowDidResize(_ notification: Notification) {
        guard isVisible else { return }
        settings.widgetSize = frame.size
        reportVisibility()
        settings.widgetOrigin = frame.origin
    }

    // The widget is usually behind other windows. Stop its animation there.
    func windowDidChangeOcclusionState(_ notification: Notification) { reportVisibility() }

    override func orderOut(_ sender: Any?) {
        super.orderOut(sender)
        reportVisibility()
    }

    private func reportVisibility() {
        let animated = min(frame.height - 10, frame.width * 0.455) >= 40 && !WidgetLayout.isCompact(frame.size)
        model.setVisible(self, isVisible && occlusionState.contains(.visible) && animated)
    }

    func windowDidMove(_ notification: Notification) {
        guard isVisible else { return }
        settings.widgetOrigin = frame.origin
    }
}
