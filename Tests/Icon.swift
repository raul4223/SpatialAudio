import AppKit
import SwiftUI

/// The app icon: the menu bar symbol from Sources/Mark.swift in white on a black
/// tile, with light from above to give it volume. Small sizes draw it larger.
struct SpatialMark: View {
    let compact: Bool

    var body: some View {
        let tile = RoundedRectangle(cornerRadius: 185, style: .continuous)
        tile.fill(LinearGradient(colors: [Color(white: 0.21), Color(white: 0.03)], startPoint: .top, endPoint: .bottom))
        .overlay {
            Canvas { context, size in
                context.translateBy(x: size.width / 2, y: size.height / 2)
                let scale = compact ? 35.0 : 33.0
                context.scaleBy(x: scale, y: scale)
                context.translateBy(x: 0, y: -0.5) // The drawing is slightly lower than its center.
                context.drawLayer { layer in
                    for ball in Mark.sides(-1) + Mark.sides(1) { draw(ball, in: layer) }
                    draw(Mark.sphere, in: layer)
                    var hole = layer
                    hole.blendMode = .clear
                    hole.fill(circle(Mark.nearest, grow: Mark.gap), with: .color(.black))
                    draw(Mark.nearest, in: layer)
                }
            }
        }
        .overlay(tile.strokeBorder(LinearGradient(colors: [.white.opacity(0.38), .white.opacity(0.06)],
                                                  startPoint: .top, endPoint: .bottom), lineWidth: 5))
        .frame(width: 824, height: 824)
        .shadow(color: .black.opacity(0.22), radius: 14, y: 12)
        .frame(width: 1024, height: 1024)
    }

    private func circle(_ ball: Mark.Ball, grow: Double = 0) -> Path {
        let radius = ball.radius + grow
        return Path(ellipseIn: CGRect(x: ball.x - radius, y: ball.y - radius, width: radius * 2, height: radius * 2))
    }

    private func draw(_ ball: Mark.Ball, in context: GraphicsContext) {
        guard !compact else { return context.fill(circle(ball), with: .color(.white)) }
        let light = CGPoint(x: ball.x - ball.radius * 0.3, y: ball.y - ball.radius * 0.5)
        context.fill(circle(ball), with: .radialGradient(
            Gradient(stops: [.init(color: .white, location: 0), .init(color: Color(white: 0.95), location: 0.45),
                             .init(color: Color(white: 0.56), location: 1)]),
            center: light, startRadius: 0, endRadius: ball.radius * 1.6))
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
