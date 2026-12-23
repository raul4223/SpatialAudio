import AppKit
import SwiftUI

// The app's own symbols. The app icon draws a listener between sound waves.
// The menu bar draws a sphere with five speakers around it, in perspective.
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
        let image = NSImage(size: CGSize(width: 22, height: 16), flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.translateBy(x: rect.midX, y: rect.midY)
            func ball(_ x: Double, _ y: Double, _ radius: Double, alpha: Double = 1, gap: Double = 0) {
                let circle = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                if gap > 0 {
                    context.setBlendMode(.clear)
                    context.fillEllipse(in: circle.insetBy(dx: -gap, dy: -gap))
                    context.setBlendMode(.normal)
                }
                context.setFillColor(CGColor(gray: 0, alpha: alpha))
                context.fillEllipse(in: circle)
            }
            // The speakers fade when off. Farther ones are smaller, and the
            // nearest one passes in front of the sphere.
            let speakers = on ? 1 : 0.4
            // An exclamation mark takes the place of the right side on alert.
            for side in alert ? [-1.0] : [-1.0, 1] {
                ball(side * 4.6, -5.6, 1.2, alpha: speakers)
                ball(side * 8.4, 0, 1.7, alpha: speakers)
            }
            ball(0, -1.6, 3.4)
            ball(0, 5.4, 2.4, alpha: speakers, gap: 1.1)
            if alert {
                context.setFillColor(.black)
                context.addPath(CGPath(roundedRect: CGRect(x: 6.7, y: -7, width: 2.2, height: 8.4),
                                       cornerWidth: 1.1, cornerHeight: 1.1, transform: nil))
                context.fillPath()
                ball(7.8, 4.2, 1.3)
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
