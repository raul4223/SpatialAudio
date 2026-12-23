import AppKit
import SwiftUI

// First launch: four steps that check themselves as they happen.
final class Welcome: NSObject, NSWindowDelegate {
    private let model: Model
    private let settings: DisplaySettings
    private var window: NSWindow?

    init(model: Model, settings: DisplaySettings) {
        self.model = model
        self.settings = settings
    }

    func present() {
        if window == nil {
            let content = NSHostingView(rootView: WelcomeView(model: model, effect: Confirmation()) { [weak self] in self?.window?.close() })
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

    func windowWillClose(_ notification: Notification) {
        settings.introduced = true
        window = nil
    }
}

// macOS does not tell apps whether the effect is on, so the person confirms it.
final class Confirmation: ObservableObject { @Published var given = false }

struct WelcomeView: View {
    @ObservedObject var model: Model
    @ObservedObject var effect: Confirmation
    let close: () -> Void

    private var done: [Bool] {
        let playing = model.active && !model.waiting
        return [model.headphones.supportsSpatialAudio, model.active, playing, effect.given]
    }
    private var finished: Bool { done.allSatisfy { $0 } }

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72)
            Text(tr("Boas-vindas ao SpatialAudio")).font(.title2.bold()).padding(.top, 8)
            Text(tr("Som espacial nos seus fones, em qualquer app.")).foregroundStyle(.secondary).padding(.top, 2)
            VStack(alignment: .leading, spacing: 16) {
                step(0, tr("Conecte os fones"), model.headphones.supportsSpatialAudio ? model.output.name
                     : tr("AirPods ou Beats compatíveis com Áudio Espacial."))
                step(1, tr("Ligue o SpatialAudio"), model.notice ?? tr("Permita a captura de áudio se o macOS pedir.")) {
                    Button(tr("Ligar"), action: model.turnOn).disabled(model.busy || !model.usable)
                }
                step(2, tr("Toque uma música ou vídeo"), tr("Pode ser em qualquer app ou site."))
                step(3, tr("Ative o efeito"),
                     tr("Na barra de menus, abra o menu dos AirPods e escolha Fixo ou Cabeça Rastreada.")) {
                    Button(tr("Já ativei")) { effect.given = true }
                }
            }.padding(.top, 24)
            Spacer(minLength: 20)
            Text(finished ? tr("Tudo pronto. Se não vir o ícone na barra de menus, procure na seta ‹.")
                          : tr("Se não vir o ícone na barra de menus, procure na seta ‹."))
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Group {
                if finished {
                    Button(action: close) { Text(tr("Concluir")).frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                } else {
                    Button(action: close) { Text(tr("Pular")).frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                }
            }.controlSize(.large).padding(.top, 12)
        }
        .padding(.horizontal, 28).padding(.top, 20).padding(.bottom, 24)
        .frame(width: 400, height: 500)
        .animation(.default, value: done)
    }

    private func step(_ index: Int, _ title: String, _ detail: String,
                      @ViewBuilder action: () -> some View = { EmptyView() }) -> some View {
        let current = done.firstIndex(of: false) == index
        return HStack(alignment: .center, spacing: 12) {
            Image(systemName: done[index] ? "checkmark.circle.fill" : "\(index + 1).circle\(current ? ".fill" : "")")
                .font(.title2)
                .foregroundStyle(done[index] ? AnyShapeStyle(.green) : current ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if !done[index] { action() }
        }.accessibilityElement(children: .contain)
    }
}
