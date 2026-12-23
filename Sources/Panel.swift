import SwiftUI

extension Model {
    // One sentence about what is happening or what to do next.
    var hint: String {
        if let notice { return notice }
        switch phase {
        case .starting: return tr("Permita a captura do áudio do sistema se o macOS solicitar.")
        case .interrupted: return tr("O áudio volta sozinho quando os fones estiverem prontos.")
        case .native: return tr("Dolby Atmos ou multicanal detectado. O macOS está tocando o áudio nativo.")
        case .waiting:
            return blocked ? tr("Há um app tocando, mas o som não chega. Confira as permissões.")
                           : tr("Reproduza uma música ou vídeo.")
        case .playing: return tr("No menu dos AirPods, escolha Fixo ou Cabeça Rastreada para o SpatialAudio.")
        case .off, .problem:
            if !headphones.supportsSpatialAudio { return tr("Conecte AirPods ou Beats compatíveis com Áudio Espacial.") }
            if !output.available { return tr("Os fones estão em modo de chamada. Escolha outro microfone para liberar o estéreo.") }
            return tr("Depois de ligar, ative o Áudio Espacial no menu dos AirPods.")
        }
    }
}

extension Model.Phase {
    static let mint = Color(red: 0.38, green: 1, blue: 0.71)

    var color: Color {
        switch self {
        case .off, .starting: .secondary.opacity(0.6)
        case .playing, .native: .green
        case .waiting: .green.opacity(0.45)
        case .interrupted, .problem: .orange
        }
    }
}

struct Panel: View {
    static let size = CGSize(width: 308, height: 384)
    @ObservedObject var model: Model
    @ObservedObject var settings: DisplaySettings

    private var format: String {
        if !model.headphones.supportsSpatialAudio { return tr("Saída incompatível") }
        if !model.output.available { return tr("Formato indisponível") }
        return tr("Estéreo") + " · " + (model.output.rate / 1000).formatted() + " kHz"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text(verbatim: "SpatialAudio").font(.headline)
                Spacer()
                Circle().fill(model.phase.color).frame(width: 7, height: 7).accessibilityHidden(true)
                Text(model.status).font(.subheadline).foregroundStyle(.secondary)
                DisplayMenu(settings: settings)
            }.frame(height: 20)
            LiveArtwork(meter: model.meter, active: model.active, headphones: model.headphones).frame(height: 170)
            Text(model.output.name)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(1).truncationMode(.middle).help(model.output.name)
            Text(format).font(.subheadline).foregroundStyle(.secondary).padding(.top, 2)
            power.controlSize(.large).padding(.top, 12)
            Group {
                if settings.introduced || model.notice != nil {
                    Text(model.hint).font(.subheadline).multilineTextAlignment(.center)
                        .foregroundStyle(model.notice == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                        .lineLimit(3).minimumScaleFactor(0.90)
                } else {
                    FirstSteps(model: model, settings: settings)
                }
            }.frame(maxWidth: .infinity, minHeight: 60)
            Spacer(minLength: 0)
            Divider()
            HStack {
                let needsPermission = model.blocked || model.notice != nil && model.usable
                Button(needsPermission ? tr("Permissões…") : tr("Ajustes de Som…")) {
                    let target = needsPermission ? "com.apple.preference.security?Privacy_ScreenCapture" :
                        "com.apple.Sound-Settings.extension"
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:\(target)")!)
                }
                Spacer()
                #if UPDATES
                UpdatesMenu()
                Spacer()
                #endif
                Button(tr("Sair")) { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
            .buttonStyle(.borderless).padding(.top, 10)
        }
        .padding(.horizontal, 16).padding(.top, 15).padding(.bottom, 13)
        .frame(width: Self.size.width, height: Self.size.height)
    }

    // Blue invites to turn on. Once on, the button steps back and turns mint.
    @ViewBuilder private var power: some View {
        if model.active {
            PowerButton(model: model).buttonStyle(.glass)
        } else {
            PowerButton(model: model).buttonStyle(.glassProminent)
        }
    }
}

// Turning the effect on in the AirPods menu is the step people miss.
private struct FirstSteps: View {
    @ObservedObject var model: Model
    let settings: DisplaySettings

    private func step(_ number: Int, _ text: String, done: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: done ? "checkmark.circle.fill" : "\(number).circle")
                .foregroundStyle(done ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
            Text(text).lineLimit(1).minimumScaleFactor(0.85)
            Spacer(minLength: 0)
        }
    }

    var body: some View {
        VStack(spacing: 3) {
            step(1, tr("Ligue o SpatialAudio"), done: model.active)
            step(2, tr("Toque uma música ou vídeo"), done: model.active && !model.waiting)
            HStack(spacing: 6) {
                step(3, tr("Ative o efeito no menu dos AirPods"), done: false)
                Button(tr("Pronto")) { settings.introduced = true }.buttonStyle(.link)
            }
        }.font(.subheadline)
    }
}

struct PowerButton: View {
    @ObservedObject var model: Model
    @Environment(\.colorScheme) private var scheme
    var iconDiameter: CGFloat? = nil

    private var powerColor: Color {
        guard model.active else { return .primary }
        return scheme == .dark ? Model.Phase.mint : Color(red: 0, green: 0.37, blue: 0.22)
    }

    private var title: String {
        if model.busy { return tr("Ligando…") }
        if model.interrupted && !model.usable { return tr("Cancelar") }
        return model.active ? tr("Desligar") : tr("Ligar")
    }

    // Full ring while sound passes through, faint ring while waiting.
    private var ring: Double {
        switch model.phase {
        case .playing: 0.9
        case .waiting, .native: 0.3
        default: 0
        }
    }

    var body: some View {
        Button(action: model.toggle) {
            if let diameter = iconDiameter {
                Image(systemName: "power")
                    .font(.system(size: diameter * 0.43, weight: .semibold))
                    .foregroundStyle(powerColor)
                    .frame(width: diameter, height: diameter)
                    .contentShape(Circle())
                    .glassEffect(.regular.interactive(), in: .circle)
                    .overlay { Circle().strokeBorder(powerColor.opacity(ring), lineWidth: 2) }
            } else if model.active {
                label.foregroundStyle(powerColor)
            } else {
                label
            }
        }
        .accessibilityLabel(title)
        .accessibilityValue(model.status)
        .disabled(model.busy || (!model.usable && !model.active && !model.interrupted))
    }

    private var label: some View {
        Label(title, systemImage: "power")
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 24)
    }
}
