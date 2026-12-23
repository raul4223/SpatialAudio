import AppKit
import SwiftUI

/// The app icon: the symbol from Sources/Mark.swift on a plain blue tile.
/// Small sizes keep one pair of waves so it stays readable.
struct SpatialMark: View {
    let compact: Bool

    var body: some View {
        let tile = RoundedRectangle(cornerRadius: 185, style: .continuous)
        tile.fill(LinearGradient(colors: [Color(red: 0.30, green: 0.67, blue: 1), Color(red: 0.03, green: 0.32, blue: 0.86)],
                                 startPoint: .top, endPoint: .bottom))
        .overlay {
            Canvas { context, size in
                context.translateBy(x: size.width / 2, y: size.height / 2)
                let scale = compact ? 760.0 : 640.0
                let fit = CGAffineTransform(scaleX: scale, y: scale)
                context.fill(Mark.person.applying(fit), with: .color(.white))
                let line = StrokeStyle(lineWidth: compact ? 66 : 44, lineCap: .round)
                context.stroke(Mark.wave(radius: compact ? 0.42 : 0.40).applying(fit), with: .color(.white.opacity(0.92)), style: line)
                if !compact {
                    context.stroke(Mark.wave(radius: 0.53).applying(fit), with: .color(.white.opacity(0.45)), style: line)
                }
            }
        }
        .overlay(tile.strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.05)],
                                                  startPoint: .top, endPoint: .bottom), lineWidth: 5))
        .frame(width: 824, height: 824)
        .shadow(color: .black.opacity(0.22), radius: 14, y: 12)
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
