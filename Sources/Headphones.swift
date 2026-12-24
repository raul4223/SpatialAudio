import AppKit
import UniformTypeIdentifiers

// Identifies the connected headphones and finds their picture in macOS.
struct Headphones: Equatable {
    // Models on Apple's Spatial Audio list, support.apple.com/102596.
    // macOS declares each product as a type such as com.apple.airpods-pro-gen2.
    private static let compatible = [
        "com.apple.airpods-pro", "com.apple.airpods-max", "com.apple.airpods-gen3",
        "com.apple.airpods-gen4", "com.apple.airpods-gen5", "com.apple.beats-360",
        "com.apple.beats-fit-pro", "com.apple.beats-studio-pro", "com.apple.beats-solo-4",
        "com.apple.power-beats-pro-gen2"
    ]
    private static let earlier = ["com.apple.airpods", "com.apple.airpods-gen2"]

    let product: Int?
    let type: String?

    // Core Audio reports "2024 4c": product and vendor in hexadecimal.
    init(model: String) {
        let parts = model.split(separator: " ")
        if parts.count == 2, let product = Int(parts[0], radix: 16), Int(parts[1], radix: 16) == 0x4c {
            self.product = product
            let tag = UTType(tag: "76:\(product)", tagClass: .init(rawValue: "public.bluetooth-vendor-product-id"),
                             conformingTo: nil)
            type = tag?.isDeclared == true ? tag?.identifier : nil
        } else {
            product = nil
            // AirPods Max connected by cable appear as a USB device.
            type = model.contains("AirPods Max") ? "com.apple.airpods-max" : nil
        }
    }

    var supportsSpatialAudio: Bool {
        guard let type else { return false }
        if Self.compatible.contains(where: { type == $0 || type.hasPrefix($0 + "-") }) { return true }
        // Every AirPods since the third generation is compatible, including future ones.
        return type.hasPrefix("com.apple.airpods") && !Self.earlier.contains(type)
    }

    var symbol: String {
        guard let type else { return "headphones" }
        let names = [("airpods-pro-2025", "airpods.pro.gen3"), ("airpods-pro", "airpods.pro"),
                     ("airpods-max", "airpods.max"), ("airpods-gen3", "airpods.gen3"),
                     ("airpods-gen4", "airpods.gen4"), ("airpods-gen5", "airpods.gen4"),
                     ("airpods", "airpods"), ("beats-fit-pro", "beats.fit.pro"),
                     ("power-beats-pro", "beats.powerbeats.pro"), ("beats", "beats.headphones")]
        return names.first { type.hasPrefix("com.apple." + $0.0) }?.1 ?? "headphones"
    }

    // The full turn macOS plays in its own connection banner. Also read from the
    // system, so it may be missing. Variants of a model share the same look.
    var turntable: URL? {
        guard let product, let type else { return nil }
        let similar = [("airpods-pro-2025", 8231), ("airpods-pro-gen2", 8212), ("airpods-pro", 8206), ("airpods-max", 8223),
                       ("airpods-gen3", 8211), ("airpods-gen4", 8217), ("airpods-gen5", 8217)]
            .first { type.hasPrefix("com.apple." + $0.0) }?.1
        return [product, similar].compactMap { $0 }.lazy.map {
            URL(fileURLWithPath: "/System/Library/CoreServices/BluetoothUIService.app/Contents/Resources/Banner-PID-\($0)-mov/Banner-PID-\($0)-Loop.mov")
        }.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    enum Picture {
        case pair(NSImage, NSImage)
        case large(NSImage)
        case small(NSImage)
    }

    // The pictures stay in macOS and are read from there. They are not part of
    // the app or the SDK, so a missing one falls back to the system symbol.
    var picture: Picture? {
        guard let type else { return nil }
        if let assets = Bundle(path: "/System/Library/PrivateFrameworks/HeadphoneAssets.framework") {
            if type.hasPrefix("com.apple.airpods-max"), let image = assets.image(forResource: "B515d-Default") {
                return .large(image)
            }
            let prefix = type == "com.apple.airpods-pro-2025" ? "B788_" : type.hasPrefix("com.apple.airpods-pro-gen2") ? "" : nil
            if let prefix, let left = assets.image(forResource: prefix + "airpod_left"),
               let right = assets.image(forResource: prefix + "airpod_right") {
                return .pair(left, right)
            }
        }
        guard let product, let folder = Bundle(path: "/System/Library/PrivateFrameworks/CoreBluetoothUI.framework")?.resourceURL,
              let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        else { return nil }
        let key = String(format: "0x%04X", product)
        for file in files where file.lastPathComponent.hasPrefix("AssetPaths") {
            if let entry = NSDictionary(contentsOf: file)?[key] as? [String: Any], let name = entry["ImageName"] as? String,
               let image = NSImage(contentsOf: folder.appendingPathComponent(name)) { return .small(image) }
        }
        return nil
    }
}
