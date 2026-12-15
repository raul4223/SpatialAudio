import CoreGraphics
import Foundation

@main struct PlacementTests {
    static func main() {
        let display = CGRect(x: 0, y: 0, width: 1512, height: 982)
        precondition(!Placement.isReady(CGRect(x: 0, y: -14, width: 38, height: 29), on: display))
        precondition(Placement.isReady(CGRect(x: 927, y: 949, width: 38, height: 33), on: display))
        var count = 0
        for screen in [CGRect(x: 0, y: 73, width: 1512, height: 877),
                       CGRect(x: -1920, y: -144, width: 1920, height: 1056),
                       CGRect(x: 1550, y: 1100, width: 1024, height: 741)] {
            for x in [screen.minX, screen.midX, screen.maxX - 36] {
                for gap in [-9.0, 0.0, 4.0] {
                    let anchor = CGRect(x: x, y: screen.maxY + gap, width: 36, height: 32)
                    let size = CGSize(width: 308, height: 368)
                    let rect = Placement.frame(button: anchor, visible: screen, size: size)
                    precondition(screen.contains(rect) && rect.size == size)
                    precondition(rect.maxY <= anchor.minY - 4 && rect.maxY <= screen.maxY - 4)
                    count += 1
                }
            }
        }
        print("PASS: \(count) menu placements")
        let size = WidgetLayout.standard
        let left = CGRect(x: -1920, y: -144, width: 1920, height: 1056)
        let screens = [display, left]
        func widget(_ point: CGPoint?, on displays: [CGRect]) -> CGRect {
            Placement.widget(origin: point, screens: displays, size: size)!
        }
        let start = widget(nil, on: screens)
        precondition(start.size == size && display.contains(start))
        precondition(Placement.widget(origin: nil, screens: [], size: size) == nil)
        let moved = CGPoint(x: -1220, y: 45)
        precondition(widget(moved, on: screens).origin == moved)
        precondition(widget(moved, on: [display]) == start)
        precondition(left.contains(widget(CGPoint(x: -220, y: -180), on: screens)))
        precondition(display.contains(widget(CGPoint(x: -70, y: 930), on: screens)))
        precondition(display.contains(widget(CGPoint(x: 1480, y: 60), on: screens)))
        for small in [WidgetLayout.minimum, WidgetLayout.compact] {
            precondition(small.width == small.height && WidgetLayout.isCompact(small) && WidgetLayout.iconOnly(small))
        }
        precondition(!WidgetLayout.isCompact(WidgetLayout.standard))
        precondition(WidgetLayout.isCompact(CGSize(width: 374, height: 120)))
        precondition(!WidgetLayout.iconOnly(CGSize(width: 210, height: 142)))
        for value in [CGSize.zero, WidgetLayout.minimum, CGSize(width: 198, height: 149),
                      CGSize(width: 2000, height: 1250)] {
            let fitted = Placement.widget(origin: moved, screens: [display], size: value)!
            precondition(display.contains(fitted))
            precondition(fitted.width >= WidgetLayout.minimum.width && fitted.height >= WidgetLayout.minimum.height)
            if value.width == 198 { precondition(fitted.size == value) }
        }
        print("PASS: widget placement, missing display, edges and overlapping screens")
    }
}
