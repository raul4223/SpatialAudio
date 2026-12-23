#if UPDATES
import Sparkle
import SwiftUI

// Only release builds join the update channel. A fork can build locally
// without ever contacting the upstream repository.
@MainActor
final class Updates: NSObject, ObservableObject, @MainActor SPUStandardUserDriverDelegate {
    static let shared = Updates()
    private lazy var controller = SPUStandardUpdaterController(
        startingUpdater: false, updaterDelegate: nil, userDriverDelegate: self)
    @Published private(set) var available = false
    @Published private(set) var automatic = false
    @Published private(set) var canCheck = false

    func start() {
        controller.startUpdater()
        controller.updater.publisher(for: \.automaticallyChecksForUpdates).assign(to: &$automatic)
        controller.updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheck)
    }

    func setAutomatic(_ enabled: Bool) {
        controller.updater.automaticallyChecksForUpdates = enabled
    }

    func check() {
        NSApp.activate()
        controller.checkForUpdates(nil)
    }

    // A background check should not steal focus while music or video plays.
    var supportsGentleScheduledUpdateReminders: Bool { true }
    func standardUserDriverShouldHandleShowingScheduledUpdate(
        _ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool
    ) -> Bool { false }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState
    ) {
        available = !handleShowingUpdate
    }

    func standardUserDriverWillFinishUpdateSession() { available = false }
}

struct UpdatesMenu: View {
    @ObservedObject private var updates = Updates.shared
    var body: some View {
        Menu {
            Button(updates.available ? tr("Ver nova versão…") : tr("Buscar Atualizações…")) {
                updates.check()
            }.disabled(!updates.canCheck && !updates.available)
            Toggle(tr("Buscar automaticamente"),
                   isOn: Binding(get: { updates.automatic }, set: updates.setAutomatic))
            Divider()
            Text("SpatialAudio " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""))
        } label: {
            Text(updates.available ? tr("Atualizar") : tr("Atualizações"))
                .foregroundStyle(updates.available ? Color.accentColor : Color.primary)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }
}
#endif
