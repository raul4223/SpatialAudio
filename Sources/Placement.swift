import CoreGraphics
import Foundation

enum Placement {
    static func isReady(_ anchor: CGRect, on screen: CGRect) -> Bool {
        !anchor.isEmpty && anchor.midX >= screen.minX && anchor.midX <= screen.maxX &&
            abs(anchor.maxY - screen.maxY) <= 8
    }

    // All coordinates are in AppKit screen points, including negative origins.
    static func frame(button: CGRect, visible: CGRect, size: CGSize) -> CGRect {
        let bounds = visible.insetBy(dx: 6, dy: 4)
        let width = min(size.width, bounds.width)
        let height = min(size.height, bounds.height)
        let x = min(max((button.midX - width / 2).rounded(), bounds.minX), bounds.maxX - width)
        let top = min(bounds.maxY, button.minY - 4)
        return CGRect(x: x, y: max(bounds.minY, floor(top - height)), width: width, height: height)
    }
}
