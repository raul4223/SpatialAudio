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
    }
}
