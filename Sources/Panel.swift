import SwiftUI

struct Panel: View {
    static let size = CGSize(width: 308, height: 368)
    @ObservedObject var model: Model
    let settings: DisplaySettings

    private var hint: String {
        if let note = model.notice { return note }
        if model.busy { return "Permita a captura do áudio do sistema se o macOS solicitar." }
        if !model.output.available { return "Use uma saída estéreo de 44,1 ou 48 kHz." }
        if !model.active { return "Depois de ligar, ative o Áudio Espacial no menu dos AirPods." }
        if model.native { return "Dolby Atmos ou multicanal detectado. O macOS está tocando o áudio nativo." }
        if model.waiting { return "Reproduza uma música ou vídeo. Se já estiver tocando, confira as permissões." }
        return "No menu dos AirPods, escolha Fixo ou Cabeça Rastreada para o SpatialAudio."
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("SpatialAudio").font(.headline)
                Spacer()
                if model.active && !model.waiting {
                    Image(systemName: "waveform").foregroundStyle(.tint)
                }
                Text(model.status).font(.subheadline).foregroundStyle(.secondary)
                DisplayMenu(settings: settings)
            }.frame(height: 20)
            Artwork(active: model.active, level: model.level).frame(height: 170)
            Text(model.output.name)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(1).truncationMode(.middle).help(model.output.name)
            Text(model.output.available ? "Estéreo · \(model.output.rate == 48000 ? "48" : "44,1") kHz" : "Saída incompatível")
                .font(.subheadline).foregroundStyle(.secondary).padding(.top, 2)
            PowerButton(model: model)
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .padding(.top, 12)
            Text(hint).font(.subheadline).multilineTextAlignment(.center)
                .foregroundStyle(model.notice == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                .lineLimit(3).minimumScaleFactor(0.90)
                .frame(maxWidth: .infinity, minHeight: 44)
            Spacer(minLength: 0)
            Divider()
            HStack {
                let needsPermission = model.notice != nil || (model.waiting && !model.native)
                Button(needsPermission ? "Permissões…" : "Ajustes de Som…") {
                    let target = needsPermission ? "com.apple.preference.security?Privacy_ScreenCapture" :
                        "com.apple.Sound-Settings.extension"
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:\(target)")!)
                }
                Spacer()
                #if UPDATES
                UpdatesMenu()
                Spacer()
                #endif
                Button("Sair") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
            .buttonStyle(.borderless).padding(.top, 10)
        }
        .padding(.horizontal, 16).padding(.top, 15).padding(.bottom, 13)
        .frame(width: Self.size.width, height: Self.size.height)
    }
}

struct PowerButton: View {
    @ObservedObject var model: Model
    @Environment(\.colorScheme) private var scheme
    var iconDiameter: CGFloat? = nil

    private var powerColor: Color {
        guard model.active else { return .primary }
        return scheme == .dark ? Color(red: 0.38, green: 1, blue: 0.71)
                               : Color(red: 0, green: 0.37, blue: 0.22)
    }

    var body: some View {
        let title = model.busy ? "Ligando…" : model.active ? "Desligar" : "Ligar"
        Button(action: model.toggle) {
            if let diameter = iconDiameter {
                Image(systemName: "power")
                    .font(.system(size: diameter * 0.43, weight: .semibold))
                    .foregroundStyle(powerColor)
                    .frame(width: diameter, height: diameter)
                    .contentShape(Circle())
                    .glassEffect(.regular.interactive(), in: .circle)
                    .overlay {
                        if model.active { Circle().strokeBorder(powerColor.opacity(0.7), lineWidth: 1.5) }
                    }
            } else {
                Label(title, systemImage: "power")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 24)
            }
        }
        .accessibilityLabel(title)
        .disabled(model.busy || (!model.output.available && !model.active))
    }
}
