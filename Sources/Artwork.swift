import ImageIO
import SwiftUI

struct Artwork: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    let active: Bool
    let level: Float
    // The panel shows the connected headphones in place of the silhouette.
    var headphones: Headphones? = nil

    // The widget reflection and the original artwork share this exact outline.
    fileprivate static var listener: some View {
        Image(systemName: "person.fill")
            .resizable()
            .scaledToFit()
            .frame(width: 68, height: 74)
            .offset(y: 7)
    }

    var body: some View {
        let energy = active && !reduceMotion ? sqrt(Double(max(0, min(1, level)))) : 0
        ZStack {
            Layers.globe
            if let headphones {
                HeadphonesPicture(headphones: headphones)
            } else {
                Self.listener
                    .foregroundStyle(LinearGradient(
                        colors: scheme == .dark
                            ? [Color(red: 0.66, green: 0.90, blue: 1), Color(red: 0.20, green: 0.57, blue: 0.88)]
                            : [Color(red: 0.17, green: 0.60, blue: 0.92), Color(red: 0.04, green: 0.24, blue: 0.56)],
                        startPoint: .top, endPoint: .bottom))
                    .shadow(color: .cyan.opacity(0.20), radius: 5)
            }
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

// Follows the level on its own so nothing around it is redrawn.
struct LiveArtwork: View {
    @ObservedObject var meter: Meter
    let active: Bool
    let headphones: Headphones

    var body: some View {
        Artwork(active: active, level: meter.level, headphones: headphones)
    }
}

struct LiveWidgetArtwork: View {
    @ObservedObject var meter: Meter
    let active: Bool

    var body: some View { WidgetArtwork(active: active, level: meter.level) }
}

struct HeadphonesPicture: View {
    let headphones: Headphones
    // Looking up the picture reads files, so do it once per model.
    private static var cache: (model: Headphones, picture: Headphones.Picture?)?

    private var picture: Headphones.Picture? {
        if let cache = Self.cache, cache.model == headphones { return cache.picture }
        let found = headphones.picture
        Self.cache = (headphones, found)
        return found
    }

    private func image(_ source: NSImage, height: CGFloat) -> some View {
        Image(nsImage: source).resizable().interpolation(.high).scaledToFit().frame(height: height)
    }

    var body: some View {
        Group {
            switch picture {
            case .pair(let left, let right):
                HStack(spacing: 5) { image(left, height: 50); image(right, height: 50) }
            case .large(let source): image(source, height: 62)
            case .small(let source): image(source, height: 42)
            case nil:
                Image(systemName: headphones.symbol).font(.system(size: 36)).foregroundStyle(.secondary)
            }
        }
        .shadow(color: .black.opacity(0.28), radius: 5, y: 3)
    }
}

// Below 40 points the thin lines of the full artwork turn into noise. This
// keeps the sphere, the five waves and the silhouette with bolder strokes.
struct SmallArtwork: View {
    let active: Bool

    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            let silver = Color(white: 0.86)
            let tint = active ? Color(red: 0.44, green: 1, blue: 0.77) : silver
            let radius = side * 0.46
            context.stroke(Path(ellipseIn: CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius)),
                           with: .color(tint.opacity(0.55)), lineWidth: side * 0.03)
            for angle in [-90.0, -18, 54, 126, 198] {
                var wave = context
                wave.rotate(by: .degrees(angle))
                wave.stroke(Path(ellipseIn: CGRect(x: radius * 0.80, y: -side * 0.13, width: side * 0.09, height: side * 0.26)),
                            with: .color(tint), lineWidth: side * 0.045)
            }
            context.fill(Mark.person.applying(CGAffineTransform(scaleX: side * 0.80, y: side * 0.80)), with: .color(silver))
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct WidgetArtwork: View {
    let active: Bool
    let level: Float

    private var listener: some View {
        Artwork.listener.frame(width: 170, height: 170)
    }

    // Subtract the softly blurred interior to keep the reflection on the rim.
    private var reflection: some View {
        ZStack {
            listener.foregroundStyle(LinearGradient(
                colors: [Color(red: 0.48, green: 1, blue: 0.85), Color(red: 0.11, green: 1, blue: 0.76)],
                startPoint: .top, endPoint: .bottom))
            listener.foregroundStyle(.black)
                .blur(radius: 3)
                .offset(x: 0.6, y: 0.3)
                .blendMode(.destinationOut)
        }.compositingGroup()
    }

    private func coloredArtwork(mint: Bool) -> some View {
        Artwork(active: active, level: level)
            .compositingGroup()
            .saturation(0)
            .brightness(mint ? 0.34 : 0.10)
            .colorMultiply(mint ? Color(red: 0.44, green: 1, blue: 0.77) : Color(white: 0.90))
    }

    var body: some View {
        coloredArtwork(mint: active)
            .overlay {
                if active {
                    coloredArtwork(mint: false).mask { listener }
                    reflection
                }
            }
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
