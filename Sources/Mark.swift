import AppKit
import SwiftUI

// The app's own symbol: a listener between sound waves. The app icon, the
// menu bar and the small widget draw the same shapes at different weights.
enum Mark {
    // Unit coordinates with the origin at the center and y pointing down.
    static var person: Path {
        var path = Path()
        path.addEllipse(in: CGRect(x: -0.15, y: -0.32, width: 0.30, height: 0.30))
        path.move(to: CGPoint(x: -0.27, y: 0.25))
        path.addCurve(to: CGPoint(x: 0.27, y: 0.25), control1: CGPoint(x: -0.27, y: -0.03),
                      control2: CGPoint(x: 0.27, y: -0.03))
        path.addQuadCurve(to: CGPoint(x: 0.22, y: 0.30), control: CGPoint(x: 0.27, y: 0.30))
        path.addLine(to: CGPoint(x: -0.22, y: 0.30))
        path.addQuadCurve(to: CGPoint(x: -0.27, y: 0.25), control: CGPoint(x: -0.27, y: 0.30))
        path.closeSubpath()
        return path
    }

    static func wave(radius: Double, spread: Double = 38) -> Path {
        var path = Path()
        for side in [0.0, 180.0] {
            path.move(to: CGPoint(x: radius * cos((side - spread) * .pi / 180), y: radius * sin((side - spread) * .pi / 180)))
            path.addArc(center: .zero, radius: radius, startAngle: .degrees(side - spread),
                        endAngle: .degrees(side + spread), clockwise: false)
        }
        return path
    }

    // Template image: macOS picks the color for the menu bar.
    static func menuBar(on: Bool, alert: Bool) -> NSImage {
        let size = CGSize(width: 22, height: 16)
        let image = NSImage(size: size, flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.translateBy(x: rect.midX, y: rect.midY + 0.2)
            let scale = 23.0
            var fit = CGAffineTransform(scaleX: scale, y: scale)
            context.setFillColor(.black)
            context.addPath(person.cgPath.copy(using: &fit)!)
            context.fillPath()
            context.setLineCap(.round)
            context.setLineWidth(1.6)
            context.setStrokeColor(CGColor(gray: 0, alpha: on ? 1 : 0.38))
            context.addPath(wave(radius: 0.405).cgPath.copy(using: &fit)!)
            context.strokePath()
            if alert {
                let dot = CGRect(x: 5.2, y: -8, width: 5, height: 5)
                context.setBlendMode(.clear)
                context.fillEllipse(in: dot.insetBy(dx: -1.4, dy: -1.4))
                context.setBlendMode(.normal)
                context.fillEllipse(in: dot)
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
