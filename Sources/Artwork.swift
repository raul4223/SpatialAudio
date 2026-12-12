import ImageIO
import SwiftUI

struct Artwork: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    let active: Bool
    let level: Float

    var body: some View {
        let energy = active && !reduceMotion ? sqrt(Double(max(0, min(1, level)))) : 0
        ZStack {
            Layers.globe
            Image(systemName: "person.fill")
                .resizable()
                .scaledToFit()
                .frame(width: 68, height: 74)
                .foregroundStyle(LinearGradient(
                    colors: scheme == .dark
                        ? [Color(red: 0.66, green: 0.90, blue: 1), Color(red: 0.20, green: 0.57, blue: 0.88)]
                        : [Color(red: 0.17, green: 0.60, blue: 0.92), Color(red: 0.04, green: 0.24, blue: 0.56)],
                    startPoint: .top, endPoint: .bottom))
                .shadow(color: .cyan.opacity(0.20), radius: 5)
                .offset(y: 7)
            Layers.overhead.offset(y: -2 * energy)
            Layers.sides.scaleEffect(x: 1 + 0.035 * energy, y: 1)
            Layers.front.scaleEffect(1 + 0.026 * energy)
        }
        .frame(width: 178, height: 178)
        // Fade the export grain at the outer edges into the native glass.
        .mask(RadialGradient(colors: [.white, .clear], center: .center,
                             startRadius: 79, endRadius: 89))
        .frame(width: 170, height: 170)
        .animation(.easeOut(duration: 0.16), value: energy)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private enum Layers {
    static let globe = load("Globe", type: "png")
    static let overhead = load("Overhead")
    static let sides = load("Sides")
    static let front = load("Front")

    // Decode just once at panel resolution, independently of audio updates.
    private static func load(_ name: String, type: String = "webp") -> Image? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 512,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let url = Bundle.main.url(forResource: name, withExtension: type),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else {
            assertionFailure("Missing artwork layer: \(name)")
            return nil
        }
        return Image(decorative: image, scale: 1).resizable().interpolation(.high)
    }
}
