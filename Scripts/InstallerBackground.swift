// Finder uses the 1x and 2x representations of the same 660 × 390 pt canvas.
import AppKit

let size = CGSize(width: 660, height: 390)
let image = NSImage(size: size)
for scale in [1, 2] {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 660 * scale, pixelsHigh: 390 * scale,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let bounds = CGRect(origin: .zero, size: size)
    let ink = NSColor(srgbRed: 0.07, green: 0.16, blue: 0.28, alpha: 1)
    let blue = NSColor(srgbRed: 0.10, green: 0.43, blue: 0.85, alpha: 1)
    NSGradient(colors: [NSColor(srgbRed: 0.82, green: 0.90, blue: 1, alpha: 1),
                        NSColor(srgbRed: 0.96, green: 0.98, blue: 1, alpha: 1),
                        NSColor(srgbRed: 0.81, green: 0.97, blue: 0.94, alpha: 1)])!
        .draw(in: bounds, angle: 15)

    // Align the two wavefronts and arrow with Finder's icon centers.
    for x in [174.0, 486.0] {
        for radius in [79.0, 91.0, 104.0] {
            let ring = NSBezierPath(ovalIn: CGRect(x: x - radius, y: 181 - radius,
                                                   width: radius * 2, height: radius * 2))
            blue.withAlphaComponent((120 - radius) / 270).setStroke()
            ring.lineWidth = 1
            ring.stroke()
        }
    }
    let arrow = NSBezierPath()
    arrow.move(to: CGPoint(x: 305, y: 181))
    arrow.line(to: CGPoint(x: 355, y: 181))
    arrow.move(to: CGPoint(x: 338, y: 198))
    arrow.line(to: CGPoint(x: 355, y: 181))
    arrow.line(to: CGPoint(x: 338, y: 164))
    arrow.lineWidth = 4
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    blue.setStroke()
    arrow.stroke()

    func center(_ text: String, y: CGFloat, font: NSFont, color: NSColor) {
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let x = (size.width - text.size(withAttributes: attributes).width) / 2
        text.draw(at: CGPoint(x: x, y: y), withAttributes: attributes)
    }
    center("SpatialAudio", y: 319, font: .systemFont(ofSize: 34, weight: .bold), color: ink)
    center("Arraste o SpatialAudio para a pasta Aplicativos.", y: 292,
           font: .systemFont(ofSize: 16, weight: .medium), color: ink)
    center("Depois, abra o app em Aplicativos e escolha onde exibir os controles.", y: 43,
           font: .systemFont(ofSize: 13), color: ink.withAlphaComponent(0.78))
    NSGraphicsContext.restoreGraphicsState()
    image.addRepresentation(rep)
}
let data = image.tiffRepresentation(using: .lzw, factor: 1)!
try data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
