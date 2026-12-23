import ServiceManagement
import SwiftUI

enum DisplayMode: String, CaseIterable {
    case menu, desktop, both

    var title: String {
        switch self {
        case .menu: tr("Apenas barra de menus")
        case .desktop: tr("Apenas widget na Mesa")
        case .both: tr("Ambos")
        }
    }

    var showsMenu: Bool { self != .desktop }
    var showsWidget: Bool { self != .menu }
}

final class DisplaySettings: ObservableObject {
    private let defaults: UserDefaults
    @Published var mode: DisplayMode {
        didSet { defaults.set(mode.rawValue, forKey: "displayMode") }
    }
    @Published var startsOnConnect: Bool {
        didSet { defaults.set(startsOnConnect, forKey: "startsOnConnect") }
    }
    @Published var shortcut: Bool {
        didSet { defaults.set(shortcut, forKey: "shortcut") }
    }
    // The welcome window opens by itself until the person closes it once.
    @Published var introduced: Bool {
        didSet { defaults.set(introduced, forKey: "introduced") }
    }
    var openWelcome: (() -> Void)?
    @Published private(set) var loginStatus = SMAppService.mainApp.status

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        mode = defaults.string(forKey: "displayMode").flatMap(DisplayMode.init) ?? .both
        startsOnConnect = defaults.bool(forKey: "startsOnConnect")
        shortcut = defaults.object(forKey: "shortcut") as? Bool ?? true
        introduced = defaults.bool(forKey: "introduced")
    }

    var widgetOrigin: CGPoint? {
        get {
            guard let xy = defaults.array(forKey: "widgetOrigin") as? [CGFloat],
                  xy.count == 2, xy.allSatisfy(\.isFinite) else { return nil }
            return CGPoint(x: xy[0], y: xy[1])
        }
        set { defaults.set(newValue.map { [$0.x, $0.y] }, forKey: "widgetOrigin") }
    }

    var widgetSize: CGSize {
        get {
            guard let wh = defaults.array(forKey: "widgetSize") as? [CGFloat],
                  wh.count == 2, wh.allSatisfy({ $0.isFinite && $0 > 0 }) else { return WidgetLayout.standard }
            return CGSize(width: wh[0], height: wh[1])
        }
        set { defaults.set([newValue.width, newValue.height], forKey: "widgetSize") }
    }

    func refreshLoginStatus() {
        let status = SMAppService.mainApp.status
        if loginStatus != status { loginStatus = status }
    }

    func toggleLogin() {
        let service = SMAppService.mainApp
        defer { refreshLoginStatus() }
        do {
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default:
                try service.register()
                if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            }
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}

// The ⋯ button and the widget's secondary click share these items.
struct DisplayMenuItems: View {
    @ObservedObject var settings: DisplaySettings
    var openPanel: (() -> Void)? = nil
    var resize: ((CGSize) -> Void)? = nil

    var body: some View {
        if let openPanel {
            Button(tr("Abrir painel"), action: openPanel)
            if let resize {
                Menu(tr("Tamanho do widget")) {
                    Button(tr("Mínimo")) { resize(WidgetLayout.minimum) }
                    Button(tr("Compacto")) { resize(WidgetLayout.compact) }
                    Button(tr("Padrão")) { resize(WidgetLayout.standard) }
                }
            }
            Divider()
        }
        Picker(tr("Exibição"), selection: $settings.mode) {
            ForEach(DisplayMode.allCases, id: \.self) { mode in
                Text(mode.title).tag(mode)
            }
        }.pickerStyle(.inline)
        Divider()
        Toggle(tr("Ligar ao conectar os fones"), isOn: $settings.startsOnConnect)
        Toggle(tr("Atalho ⌃⌥⌘S para ligar e desligar"), isOn: $settings.shortcut)
        if settings.loginStatus == .requiresApproval {
            Button(tr("Permitir início nos Ajustes…"), action: settings.toggleLogin)
        } else {
            Toggle(tr("Abrir ao iniciar sessão"), isOn: Binding(
                get: { settings.loginStatus == .enabled },
                set: { _ in settings.toggleLogin() }))
        }
        Divider()
        Button(tr("Mostrar introdução")) { settings.openWelcome?() }
        if openPanel != nil {
            Button(tr("Sair do SpatialAudio")) { NSApp.terminate(nil) }
        }
    }
}

struct DisplayMenu: View {
    let settings: DisplaySettings
    var openPanel: (() -> Void)? = nil
    var resize: ((CGSize) -> Void)? = nil

    var body: some View {
        Menu {
            DisplayMenuItems(settings: settings, openPanel: openPanel, resize: resize)
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 16, weight: .medium))
                .frame(width: 24, height: 24)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(tr("Exibição e opções do SpatialAudio"))
        .accessibilityLabel(tr("Exibição e opções"))
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification)) { _ in
            settings.refreshLoginStatus()
        }
    }
}
