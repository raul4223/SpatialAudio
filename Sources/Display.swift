import ServiceManagement
import SwiftUI

enum DisplayMode: String, CaseIterable {
    case menu, desktop, both

    var title: String {
        switch self {
        case .menu: "Apenas barra de menus"
        case .desktop: "Apenas widget na Mesa"
        case .both: "Ambos"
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
    @Published private(set) var loginStatus = SMAppService.mainApp.status

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        mode = defaults.string(forKey: "displayMode").flatMap(DisplayMode.init) ?? .both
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

struct DisplayMenu: View {
    @ObservedObject var settings: DisplaySettings
    var openPanel: (() -> Void)? = nil
    var resize: ((CGSize) -> Void)? = nil

    var body: some View {
        Menu {
            if let openPanel {
                Button("Abrir painel", action: openPanel)
                if let resize {
                    Menu("Tamanho do widget") {
                        Button("Mínimo") { resize(WidgetLayout.minimum) }
                        Button("Compacto") { resize(WidgetLayout.compact) }
                        Button("Padrão") { resize(WidgetLayout.standard) }
                    }
                }
                Divider()
            }
            Picker("Exibição", selection: $settings.mode) {
                ForEach(DisplayMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }.pickerStyle(.inline)
            Divider()
            if settings.loginStatus == .requiresApproval {
                Button("Permitir início nos Ajustes…", action: settings.toggleLogin)
            } else {
                Toggle("Abrir ao iniciar sessão", isOn: Binding(
                    get: { settings.loginStatus == .enabled },
                    set: { _ in settings.toggleLogin() }))
            }
            if openPanel != nil {
                Divider()
                Button("Sair do SpatialAudio") { NSApp.terminate(nil) }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 16, weight: .medium))
                .frame(width: 24, height: 24)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Exibição e opções do SpatialAudio")
        .accessibilityLabel("Exibição e opções")
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification)) { _ in
            settings.refreshLoginStatus()
        }
    }
}
