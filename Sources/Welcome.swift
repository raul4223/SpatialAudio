import AppKit
import SwiftUI

// First launch: a short tour that follows what happens on the Mac.
final class Welcome: NSObject, NSWindowDelegate {
    private let model: Model
    private let settings: DisplaySettings
    private var window: NSWindow?
    private var tour: Tour?

    init(model: Model, settings: DisplaySettings) {
        self.model = model
        self.settings = settings
    }

    func present() {
        if window == nil {
            let tour = Tour(model: model)
            self.tour = tour
            let content = NSHostingView(rootView: WelcomeView(model: model, tour: tour) { [weak self] in
                self?.window?.close()
            })
            let window = NSWindow(contentRect: CGRect(origin: .zero, size: content.fittingSize),
                                  styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            window.title = tr("Boas-vindas ao SpatialAudio")
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.isReleasedWhenClosed = false
            window.contentView = content
            window.delegate = self
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    // The sphere follows the sound only while the window can be seen.
    func windowDidChangeOcclusionState(_ notification: Notification) {
        guard let window else { return }
        let visible = window.occlusionState.contains(.visible)
        model.setVisible(window, visible)
        if tour?.visible != visible { tour?.visible = visible }
    }

    func windowWillClose(_ notification: Notification) {
        settings.introduced = true
        if let window { model.setVisible(window, false) }
        window = nil
        tour = nil
    }
}

struct WelcomeView: View {
    @ObservedObject var model: Model
    @ObservedObject var tour: Tour
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Stage(meter: model.meter, headphones: tour.headphones,
                  searching: tour.step == .connect && tour.headphones == nil, paused: !tour.visible)
            ZStack {
                message.id(tour.step).transition(.asymmetric(
                    insertion: .offset(x: 40).combined(with: .opacity), removal: .offset(x: -40).combined(with: .opacity)))
            }
            .frame(maxWidth: .infinity).frame(height: 80, alignment: .top)
            Spacer(minLength: 0)
            actions.controlSize(.large)
            dots.padding(.top, 18)
        }
        .padding(.horizontal, 32).padding(.top, 22).padding(.bottom, 20)
        .frame(width: 400, height: 520)
        .animation(.smooth(duration: 0.45), value: tour.step)
        .animation(.smooth(duration: 0.45), value: tour.done)
    }

    // MARK: Text

    private var title: String {
        switch tour.step {
        case .connect: tour.headphones == nil ? tr("Conecte os fones") : model.output.name
        case .turnOn: tr("Ligue o SpatialAudio")
        case .play: tr("Toque uma música ou vídeo")
        case .effect: tr("Ative o efeito")
        case .ready: model.active ? tr("Tudo pronto") : tr("Ligue quando quiser")
        }
    }

    private var detail: String {
        switch tour.step {
        case .connect:
            tour.headphones == nil ? tr("AirPods ou Beats compatíveis aparecem aqui assim que se conectam ao Mac.")
                                   : tr("Fones conectados")
        case .turnOn: model.notice ?? (model.usable ? tr("Permita a captura de áudio se o macOS pedir.") : model.hint)
        case .play: tr("Pode ser em qualquer app ou site.")
        case .effect: tr("Na barra de menus, abra o menu dos AirPods e escolha Fixo ou Cabeça Rastreada.")
        case .ready: tr("O SpatialAudio fica na barra de menus. Se não vir o ícone, procure na seta ‹.")
        }
    }

    private var message: some View {
        VStack(spacing: 6) {
            HStack(spacing: 7) {
                if tour.done {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        .transition(.scale.combined(with: .opacity))
                }
                Text(title).lineLimit(1).truncationMode(.middle)
            }.font(.title2.bold())
            Text(detail).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    // MARK: Controls

    @ViewBuilder private var actions: some View {
        switch tour.step {
        case .connect:
            if tour.headphones == nil { secondary(tr("Continuar sem fones"), tour.next) } else { primary(tr("Continuar"), tour.next) }
        case .turnOn:
            if model.active {
                primary(tr("Continuar"), tour.next)
            } else {
                HStack {
                    secondary(tr("Agora não"), tour.next)
                    primary(model.busy ? tr("Ligando…") : tr("Ligar"), model.turnOn).disabled(model.busy || !model.usable)
                }
            }
        case .play:
            if tour.done { primary(tr("Continuar"), tour.next) } else { secondary(tr("Continuar"), tour.next) }
        case .effect:
            HStack {
                secondary(tr("Agora não"), tour.next)
                primary(tr("Já ativei"), tour.next)
            }
        case .ready: primary(tr("Concluir"), close)
        }
    }

    private func primary(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).frame(maxWidth: .infinity) }
            .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
    }

    private func secondary(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).frame(maxWidth: .infinity) }.buttonStyle(.bordered)
    }

    private var dots: some View {
        HStack(spacing: 6) {
            ForEach(Tour.Step.allCases, id: \.self) { step in
                Capsule().fill(step == tour.step ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                    .frame(width: step == tour.step ? 18 : 6, height: 6)
            }
        }.accessibilityHidden(true)
    }
}

// The sphere, and one wave that leaves it when the headphones arrive.
private struct Stage: View {
    let meter: Meter
    let headphones: Headphones?
    let searching: Bool
    let paused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Orb(meter: meter, headphones: headphones, searching: searching, paused: paused)
            .background { ripple }
            .frame(width: 300, height: 300)
    }

    private var ripple: some View {
        Circle().stroke(Color.cyan, lineWidth: 3)
            .phaseAnimator([0, 1, 2], trigger: headphones != nil) { ring, phase in
                ring.scaleEffect(phase == 2 ? 1.05 : 0.7)
                    .opacity(phase == 1 && headphones != nil && !reduceMotion ? 0.7 : 0)
            } animation: { phase in
                phase == 0 ? nil : .easeOut(duration: phase == 1 ? 0.25 : 0.8)
            }
    }
}
