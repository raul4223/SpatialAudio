import AppKit
import SwiftUI

// The app's own symbols. The app icon and the menu bar share a sphere with five
// speakers around it, in perspective. The smallest widget draws the listener.
enum Mark {
    // Listener in unit coordinates, with the origin at the center and y pointing down.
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

    // A sphere seen from slightly above. The origin is the center, y points
    // down, and the drawing fits in 22 by 16.
    struct Ball { let x, y, radius: Double }
    static let sphere = Ball(x: 0, y: -1.6, radius: 3.4)
    static let nearest = Ball(x: 0, y: 5.4, radius: 2.4)
    // Farther speakers are smaller, and the nearest passes in front of the sphere.
    static func sides(_ side: Double) -> [Ball] {
        [Ball(x: side * 4.6, y: -5.6, radius: 1.2), Ball(x: side * 8.4, y: 0, radius: 1.7)]
    }
    static let gap = 1.1

    // Template image: macOS picks the color for the menu bar.
    static func menuBar(on: Bool, alert: Bool) -> NSImage {
        let image = NSImage(size: CGSize(width: 22, height: 16), flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.translateBy(x: rect.midX, y: rect.midY)
            func fill(_ ball: Ball, alpha: Double = 1, grow: Double = 0) {
                let radius = ball.radius + grow
                context.setFillColor(CGColor(gray: 0, alpha: alpha))
                context.fillEllipse(in: CGRect(x: ball.x - radius, y: ball.y - radius, width: radius * 2, height: radius * 2))
            }
            // The speakers fade when off.
            let speakers = on ? 1 : 0.4
            // An exclamation mark takes the place of the right side on alert.
            for side in alert ? [-1.0] : [-1.0, 1] {
                for ball in sides(side) { fill(ball, alpha: speakers) }
            }
            fill(sphere)
            context.setBlendMode(.clear)
            fill(nearest, grow: gap)
            context.setBlendMode(.normal)
            fill(nearest, alpha: speakers)
            if alert {
                context.setFillColor(.black)
                context.addPath(CGPath(roundedRect: CGRect(x: 6.7, y: -7, width: 2.2, height: 8.4),
                                       cornerWidth: 1.1, cornerHeight: 1.1, transform: nil))
                context.fillPath()
                fill(Ball(x: 7.8, y: 4.2, radius: 1.3))
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
