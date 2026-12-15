import CoreGraphics
import Foundation

enum WidgetLayout {
    static let standard = CGSize(width: 374, height: 180)
    static let compact = CGSize(width: 144, height: 144)
    static let minimum = CGSize(width: 104, height: 104)

    static func isCompact(_ size: CGSize) -> Bool {
        size.width < 300 || size.height < 148
    }

    static func iconOnly(_ size: CGSize) -> Bool {
        size.width < 184
    }

    static func constrained(_ size: CGSize, to bounds: CGSize) -> CGSize {
        CGSize(width: min(bounds.width, max(minimum.width, size.width)),
               height: min(bounds.height, max(minimum.height, size.height)))
    }
}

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

    static func widget(origin: CGPoint?, screens: [CGRect], size: CGSize) -> CGRect? {
        guard let primary = screens.first else { return nil }
        // Leave room for a small system widget at the upper-left of the desktop.
        let start = CGPoint(x: primary.minX + 202, y: primary.maxY - size.height - 8)
        let saved = CGRect(origin: origin ?? start, size: size)
        func overlap(_ screen: CGRect) -> CGFloat {
            let part = screen.intersection(saved)
            return part.width * part.height
        }
        let candidate = screens.max { overlap($0) < overlap($1) }
        let screen = candidate.flatMap { overlap($0) > 0 ? $0 : nil } ?? primary
        let point = overlap(screen) > 0 ? saved.origin : start
        let size = WidgetLayout.constrained(size, to: screen.size)
        let x = max(screen.minX, min(point.x, screen.maxX - size.width))
        let y = max(screen.minY, min(point.y, screen.maxY - size.height))
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }
}
