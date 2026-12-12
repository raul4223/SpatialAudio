import AppKit
import SwiftUI

/// The app icon uses the panel's transparent wave layers and an original
/// geometric mark. The menu bar and panel keep their native system symbols.
struct SpatialMark: View {
    let compact: Bool
    private static let waves = ["Globe.png", "Overhead.webp", "Sides.webp", "Front.webp"].map {
        NSImage(contentsOfFile: "Resources/" + $0)!
    }

    var body: some View {
        let tile = RoundedRectangle(cornerRadius: 185, style: .continuous)
        tile.fill(LinearGradient(colors: [
            Color(red: 0.08, green: 0.32, blue: 0.62),
            Color(red: 0.025, green: 0.11, blue: 0.31),
            Color(red: 0.015, green: 0.04, blue: 0.17)
        ], startPoint: .top, endPoint: .bottom))
        .overlay {
            ZStack {
                ForEach(0..<(compact ? 3 : 2), id: \.self) { _ in
                    ForEach(Self.waves.indices, id: \.self) { i in
                        Image(nsImage: Self.waves[i]).resizable().interpolation(.high)
                    }
                }
            }
            .blendMode(.screen)
            .frame(width: 864, height: 864)
            .mask(RadialGradient(colors: [.white, .clear], center: .center,
                                 startRadius: 377, endRadius: 412))
            .shadow(color: .cyan.opacity(0.5), radius: 12)
            Canvas { ctx, size in
                ctx.translateBy(x: size.width / 2, y: size.height / 2 + 12)
                if compact { ctx.scaleBy(x: 1.10, y: 1.10) }
                var person = Path()
                person.addEllipse(in: .init(x: -82, y: -174, width: 164, height: 164))
                person.move(to: .init(x: -168, y: 146))
                person.addCurve(to: .init(x: 168, y: 146),
                                control1: .init(x: -158, y: -25), control2: .init(x: 158, y: -25))
                person.addQuadCurve(to: .init(x: 139, y: 174), control: .init(x: 168, y: 174))
                person.addLine(to: .init(x: -139, y: 174))
                person.addQuadCurve(to: .init(x: -168, y: 146), control: .init(x: -168, y: 174))
                ctx.fill(person, with: .linearGradient(.init(colors: [
                    .white, Color(red: 0.70, green: 0.93, blue: 1),
                    Color(red: 0.30, green: 0.72, blue: 1)
                ]), startPoint: .init(x: 0, y: -170), endPoint: .init(x: 0, y: 180)))
            }.shadow(color: .cyan.opacity(0.45), radius: 24)
        }
        .clipShape(tile)
        .overlay(tile.strokeBorder(.white.opacity(0.32), lineWidth: 5))
        .frame(width: 824, height: 824)
        .shadow(color: .black.opacity(0.18), radius: 14, y: 12)
        .frame(width: 1024, height: 1024)
    }
}

@main struct Icon {
    @MainActor static func main() throws {
        let root = URL(fileURLWithPath: ".build/SpatialAudio.iconset")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        for size in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let n = size * scale
                let renderer = ImageRenderer(content: SpatialMark(compact: n < 48))
                renderer.scale = CGFloat(n)/1024
                guard let image = renderer.cgImage,
                      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                else { fatalError("Não foi possível gerar o ícone") }
                let file = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
                try png.write(to: root.appendingPathComponent(file))
            }
        }
    }
}
