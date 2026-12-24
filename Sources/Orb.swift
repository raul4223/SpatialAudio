import AVFoundation
import SceneKit
import SwiftUI

// The sphere of the introduction and the panel, a real 3D scene. Grains of sand cover it and jump
// with the sound. Five speakers send waves that spread over the surface, and
// everything turns around the headphones in the middle.
struct Orb: View {
    @ObservedObject var meter: Meter
    let headphones: Headphones?
    var searching = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @StateObject private var scene = OrbScene()

    var body: some View {
        OrbView(scene: scene, headphones: headphones, dark: scheme == .dark,
                input: .init(level: meter.level, searching: searching, still: reduceMotion))
            .overlay {
                GeometryReader { proxy in
                    Color.clear.contentShape(Circle()).onContinuousHover { phase in
                        if case .active(let point) = phase {
                            scene.point(x: point.x / proxy.size.width * 2 - 1, y: point.y / proxy.size.height * 2 - 1)
                        } else {
                            scene.point(x: 0, y: 0)
                        }
                    }
                }
            }
            .accessibilityHidden(true)
    }
}

private struct OrbView: NSViewRepresentable {
    let scene: OrbScene
    let headphones: Headphones?
    let dark: Bool
    let input: OrbScene.Input

    func makeNSView(context: Context) -> SCNView {
        let view = Surface()
        view.scene = scene.scene
        view.pointOfView = scene.camera
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.delegate = scene
        return view
    }

    func updateNSView(_ view: SCNView, context: Context) {
        scene.set(input)
        scene.setDark(dark)
        scene.show(headphones)
    }

    // Draws only while its window can be seen.
    private final class Surface: SCNView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let center = NotificationCenter.default, name = NSWindow.didChangeOcclusionStateNotification
            center.removeObserver(self, name: name, object: nil)
            if let window { center.addObserver(self, selector: #selector(update), name: name, object: window) }
            update()
        }

        @objc private func update() { isPlaying = window?.occlusionState.contains(.visible) == true }
    }
}

final class OrbScene: NSObject, ObservableObject, SCNSceneRendererDelegate {
    struct Input { var level: Float = 0, searching = true, still = false }

    let scene = SCNScene()
    let camera = SCNNode()
    private let globe = SCNNode()  // The grains and the waves.
    private let center = SCNNode() // Headphones, or a person while looking for them.
    private let grains = SCNMaterial(), waves = SCNMaterial()
    private var shown: Headphones?? // Nothing yet, a person, or headphones.
    private var isDark: Bool?
    private var loading: Task<Void, Never>?

    // Written by the interface and read by the thread that draws.
    private let lock = NSLock()
    private var input = Input(), pointer = SIMD2<Float>.zero, turntable: Turntable?

    // Used only by the thread that draws.
    private var last: TimeInterval = 0
    private var turn: Float = 0.5, speed: Float = 1.1, energy: Float = 0, clock: Float = 0, flow: Float = 0, heading: Float = 0, spin: Float = 0.7, lean = SIMD2<Float>.zero

    // One speaker on top and four around.
    private static let speakers: [SIMD3<Float>] = [SIMD3(0, 1, 0)] + (0..<4).map { index in
        let angle = Float(index) * .pi / 2
        return simd_normalize(SIMD3(sin(angle), -0.29, cos(angle)))
    }

    override init() {
        super.init()
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 36
        camera.position = SCNVector3(0, 0, 4.2)
        scene.rootNode.addChildNode(camera)
        scene.rootNode.addChildNode(globe)
        scene.rootNode.addChildNode(center)
        scene.lightingEnvironment.contents = Self.studio()
        scene.lightingEnvironment.intensity = 1.7
        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 500
        key.eulerAngles = SCNVector3(-0.9, -0.5, 0)
        scene.rootNode.addChildNode(key)
        addGrains(15000)
        addWaves()
    }

    // MARK: Interface

    func set(_ value: Input) { lock.withLock { input = value } }
    func point(x: Double, y: Double) { lock.withLock { pointer = SIMD2(Float(x), Float(y)) } }

    func setDark(_ dark: Bool) {
        guard isDark != dark else { return }
        isDark = dark
        grains.diffuse.contents = dark ? NSColor(srgbRed: 0.14, green: 0.40, blue: 0.80, alpha: 1) : NSColor(srgbRed: 0.04, green: 0.40, blue: 0.80, alpha: 1)
        grains.blendMode = dark ? .add : .alpha
        // Stronger than the sand. Never added up, which would turn the lines white.
        waves.diffuse.contents = dark ? NSColor(srgbRed: 0.30, green: 0.68, blue: 1, alpha: 1) : NSColor(srgbRed: 0, green: 0.22, blue: 0.62, alpha: 1)
        waves.blendMode = .alpha
    }

    func show(_ headphones: Headphones?) {
        guard shown != .some(headphones) else { return }
        let first = shown == nil
        shown = .some(headphones)
        loading?.cancel()
        loading = Task { @MainActor [weak self] in
            // Half of the frames load at once. The rest arrives while they already turn.
            let url = headphones?.turntable
            var turntable: Turntable?
            if let url, let sheet = await Turntable.load(url, frames: 180) { turntable = Turntable(sheet) }
            guard !Task.isCancelled else { return }
            self?.lock.withLock { self?.turntable = turntable }
            self?.place(turntable?.node ?? headphones.map(Self.card) ?? Self.person(), arriving: !first || headphones != nil)
            if let url, let turntable, let full = await Turntable.load(url, frames: 360) {
                self?.lock.withLock { turntable.sheet = full }
            }
        }
    }

    deinit { loading?.cancel() }

    // The new object spins into the center as the previous one shrinks away.
    private func place(_ node: SCNNode, arriving: Bool) {
        let still = lock.withLock { input.still }
        for old in center.childNodes {
            old.runAction(.group([.fadeOut(duration: 0.25), .scale(to: 0.001, duration: still ? 0 : 0.3)])) { old.removeFromParentNode() }
        }
        let holder = SCNNode()
        holder.addChildNode(node)
        center.addChildNode(holder)
        guard arriving else { return }
        holder.opacity = 0
        holder.runAction(.fadeIn(duration: 0.3))
        guard !still else { return }
        holder.scale = SCNVector3(0.2, 0.2, 0.2)
        let grow = SCNAction.scale(to: 1, duration: 1.1)
        // Slightly past the final size, then back.
        grow.timingFunction = { t in let u = t - 1; return 1 + 2.4 * u * u * u + 1.4 * u * u }
        holder.runAction(grow)
    }

    // MARK: Frames

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let (input, pointer, turntable, sheet) = lock.withLock { (self.input, self.pointer, self.turntable, self.turntable?.sheet) }
        let step = Float(min(0.1, max(0, time - last)))
        last = time
        if !input.still {
            // Fast while looking for the headphones, calm once they are here.
            speed += ((input.searching ? 1.1 : 0.3) - speed) * min(1, step * 2)
            turn += speed * step
            clock += step
            let target = input.searching ? 0.55 * pow(sin(clock * 2.6), 2) : max(0, min(1, input.level)).squareRoot()
            energy += (target - energy) * min(1, step * 12)
            flow = (flow + (1.8 + 7 * energy) * step).truncatingRemainder(dividingBy: 2 * .pi)
            lean += (pointer - lean) * min(1, step * 6)
            // The headphones arrive spinning and slow down.
            if turntable == nil { heading = -2.4; spin = 8 } else { spin += (0.7 - spin) * min(1, step * 2.6); heading += spin * step }
        }
        globe.simdOrientation = simd_quatf(angle: 0.38 + lean.y * 0.4, axis: SIMD3(1, 0, 0)) * simd_quatf(angle: turn + lean.x * 0.5, axis: SIMD3(0, 1, 0))
        // The turntable already shows each angle. Other objects turn a little by themselves.
        if let turntable, let sheet { turntable.show(sheet, angle: input.still ? 0 : heading + lean.x * 0.8) }
        let sway = turntable == nil ? sin(clock * 0.9) * 0.5 + lean.x * 0.5 : 0
        center.simdOrientation = simd_quatf(angle: lean.y * 0.25, axis: SIMD3(1, 0, 0)) * simd_quatf(angle: sway, axis: SIMD3(0, 1, 0))
        center.simdPosition.y = sin(clock * 1.3) * 0.02
        for material in [grains, waves] {
            material.setValue(energy, forKey: "energy")
            material.setValue(clock, forKey: "clock")
            material.setValue(flow, forKey: "flow")
        }
    }

    // MARK: Parts

    // Distance between waves, and how many each speaker has on the way, in radians
    // over the sphere. The last one fades where it meets the waves of its neighbors.
    private static let spacing: Float = 0.27
    private static let waveCount = 5

    private func addGrains(_ count: Int) {
        // Even spacing over the sphere, then a random nudge so it looks like sand.
        let points = (0..<count).map { index -> SIMD3<Float> in
            let y = 1 - 2 * (Float(index) + 0.5) / Float(count), angle = Float(index) * 2.399963
            let around = (1 - y * y).squareRoot()
            return simd_normalize(SIMD3(cos(angle) * around, y, sin(angle) * around) + SIMD3<Float>.random(in: -0.03...0.03))
        }
        let seeds = points.map { _ in CGPoint(x: .random(in: 0...1), y: .random(in: 0...1)) }
        let list = Self.speakers.map { "float3(\($0.x), \($0.y), \($0.z))" }.joined(separator: ", ")
        // The grains slide toward the closest wave, which leaves a clear margin on
        // both sides of it. Loud sound raises them and throws some up.
        addCloud(points, seeds, material: grains, size: 0.011, body: """
        float2 seed = _geometry.texcoords[0];
        float3 drift = float3(sin(clock * 0.7 + seed.x * 40.0), sin(clock * 0.6 + seed.y * 40.0), cos(clock * 0.5 + seed.x * 23.0));
        float3 p = normalize(_geometry.position.xyz + drift * (0.015 + 0.03 * energy));
        float3 speakers[5] = { \(list) };
        float near = 10.0;
        float3 speaker = speakers[0];
        for (int i = 0; i < 5; i++) {
            float away = acos(clamp(dot(p, speakers[i]), -1.0, 1.0));
            if (away < near) { near = away; speaker = speakers[i]; }
        }
        float strength = 1.0 - smoothstep(0.35, 0.95, near);
        float phase = near * 6.2832 / spacing - flow;
        float moved = near - strength * sin(phase) * 0.8 * spacing / 6.2832;
        p = speaker * cos(moved) + normalize(p - speaker * dot(p, speaker) + 1e-5) * sin(moved);
        float crest = strength * pow(0.5 + 0.5 * cos(phase), 3.0);
        float jump = seed.y * seed.y * seed.y * abs(sin(clock * (5.0 + 6.0 * seed.x) + seed.x * 50.0));
        p *= 1.0 + crest * (0.02 + 0.07 * energy) + energy * 0.16 * jump;
        float glow = (0.45 + 0.55 * seed.x) * (1.0 - 0.25 * strength);
        """)
    }

    // Each wave is a fine line of grains. It is born at a speaker, grows over the
    // sphere and fades away, always on the crest that the sand slides toward.
    private func addWaves() {
        let perWave = 460
        var points: [SIMD3<Float>] = [], places: [CGPoint] = []
        for speaker in Self.speakers {
            for wave in 0..<Self.waveCount {
                for grain in 0..<perWave {
                    points.append(speaker)
                    places.append(CGPoint(x: Double(grain) / Double(perWave) * 2 * .pi, y: Double(wave)))
                }
            }
        }
        addCloud(points, places, material: waves, size: 0.013, body: """
        float angle = _geometry.texcoords[0].x;
        float3 speaker = normalize(_geometry.position.xyz);
        float3 side = normalize(cross(speaker, abs(speaker.y) > 0.9 ? float3(1.0, 0.0, 0.0) : float3(0.0, 1.0, 0.0)));
        float3 other = cross(speaker, side);
        float seed = fract(sin(angle * 91.7 + _geometry.texcoords[0].y * 17.3) * 4375.5);
        float away = spacing * (_geometry.texcoords[0].y + flow / 6.2832);
        float reach = away / (spacing * \(Self.waveCount).0);
        float strength = smoothstep(0.0, 0.12, reach) * pow(1.0 - reach, 0.8);
        away += (seed - 0.5) * 0.010;
        float3 p = speaker * cos(away) + (side * cos(angle) + other * sin(angle)) * sin(away);
        p *= 1.0 + strength * (0.02 + 0.07 * energy);
        float glow = strength * (0.75 + 0.25 * seed) * (1.0 + 0.5 * energy);
        """)
    }

    // Points placed by a piece of shader that leaves their position in p and their
    // brightness in glow.
    private func addCloud(_ points: [SIMD3<Float>], _ values: [CGPoint], material: SCNMaterial, size: CGFloat, body: String) {
        let element = SCNGeometryElement(indices: (0..<Int32(points.count)).map { $0 }, primitiveType: .point)
        element.pointSize = size
        element.minimumPointScreenSpaceRadius = 0.6
        element.maximumPointScreenSpaceRadius = 1.8
        let geometry = SCNGeometry(sources: [.init(vertices: points.map { SCNVector3($0) }), .init(textureCoordinates: values)], elements: [element])
        material.shaderModifiers = [.geometry: """
        #pragma arguments
        float energy;
        float clock;
        float flow;
        #pragma varyings
        float fade;
        #pragma body
        const float spacing = \(Self.spacing);
        \(body)
        _geometry.position.xyz = p;
        float3 seen = (scn_node.modelViewTransform * float4(p, 1.0)).xyz;
        float depth = seen.z - scn_node.modelViewTransform[3].z;
        // Dense at the rim and clear in the middle, so nothing covers the headphones.
        float rim = mix(depth > 0.0 ? 0.0 : 0.35, 1.0, smoothstep(0.45, 0.85, length(seen.xy)));
        out.fade = glow * rim * mix(0.25, 0.95, smoothstep(-1.0, 1.0, depth));
        """, .fragment: "if (in.fade < 0.08) { discard_fragment(); }\n_output.color *= min(in.fade, 1.0);"]
        // Plain color, hidden behind the headphones but never hiding them.
        material.lightingModel = .constant
        material.writesToDepthBuffer = false
        geometry.materials = [material]
        let node = SCNNode(geometry: geometry)
        node.renderingOrder = 2
        globe.addChildNode(node)
    }

    private static func person() -> SCNNode {
        let path = NSBezierPath(cgPath: Mark.person.applying(CGAffineTransform(scaleX: 1.25, y: -1.25)).cgPath)
        path.flatness = 0.002
        let shape = SCNShape(path: path, extrusionDepth: 0.16)
        shape.chamferRadius = 0.06
        shape.firstMaterial?.lightingModel = .physicallyBased
        shape.firstMaterial?.roughness.contents = 0.3
        shape.firstMaterial?.diffuse.contents = NSColor(srgbRed: 0.16, green: 0.50, blue: 0.93, alpha: 1)
        return SCNNode(geometry: shape)
    }

    // Models without a turntable show the picture from macOS.
    private static func card(_ headphones: Headphones) -> SCNNode {
        let images: [NSImage] = switch headphones.picture {
        case .pair(let left, let right): [left, right]
        case .large(let image), .small(let image): [image]
        case nil: [NSImage(systemSymbolName: headphones.symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 160, weight: .regular).applying(.init(paletteColors: [.systemGray])))].compactMap { $0 }
        }
        let node = SCNNode()
        for (index, image) in images.enumerated() {
            let height = 0.85, plane = SCNPlane(width: height * image.size.width / max(1, image.size.height), height: height)
            plane.firstMaterial?.diffuse.contents = image
            plane.firstMaterial?.lightingModel = .constant
            plane.firstMaterial?.isDoubleSided = true
            let child = SCNNode(geometry: plane)
            child.position.x = images.count == 2 ? (index == 0 ? -0.35 : 0.35) : 0
            node.addChildNode(child)
        }
        return node
    }

    // Soft lights of a photo studio, reflected by the person.
    private static func studio() -> NSImage {
        NSImage(size: CGSize(width: 512, height: 256), flipped: false) { rect in
            NSGradient(colors: [NSColor(white: 0.10, alpha: 1), NSColor(white: 0.32, alpha: 1), NSColor(white: 0.75, alpha: 1)])?.draw(in: rect, angle: 90)
            NSColor.white.setFill()
            for light in [CGRect(x: 60, y: 120, width: 70, height: 90), CGRect(x: 330, y: 140, width: 120, height: 60)] {
                NSBezierPath(roundedRect: light, xRadius: 20, yRadius: 20).fill()
            }
            return true
        }
    }
}

// Every frame of the turntable side by side in one texture. Choosing a frame
// by its angle lets the headphones follow the scene and the pointer.
private final class Turntable {
    // Kept only as a texture, so the frames take memory once.
    struct Sheet { let image: MTLTexture, frames, rows: Int }
    private static let columns = 20

    let node: SCNNode
    var sheet: Sheet
    private let material = SCNMaterial()
    private var drawn: MTLTexture?

    init(_ sheet: Sheet) {
        self.sheet = sheet
        material.lightingModel = .constant
        material.diffuse.mipFilter = .none
        // Only the headphones hide the grains behind them, not the empty square around.
        material.shaderModifiers = [.fragment: "if (_output.color.a < 0.1) { discard_fragment(); }"]
        let plane = SCNPlane(width: 1.42, height: 1.42)
        plane.materials = [material]
        node = SCNNode(geometry: plane)
        show(sheet, angle: 0)
    }

    func show(_ sheet: Sheet, angle: Float) {
        if drawn !== sheet.image { drawn = sheet.image; material.diffuse.contents = sheet.image }
        let part = angle / (2 * .pi)
        let index = Int((part - part.rounded(.down)) * Float(sheet.frames)) % sheet.frames
        let width = 1 / CGFloat(Self.columns), height = 1 / CGFloat(sheet.rows)
        material.diffuse.contentsTransform = SCNMatrix4Translate(SCNMatrix4MakeScale(width, height, 1),
            CGFloat(index % Self.columns) * width, CGFloat(index / Self.columns) * height, 0)
    }

    // Decodes away from the main thread.
    static func load(_ url: URL, frames: Int) async -> Sheet? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        guard let duration = try? await generator.asset.load(.duration).seconds, duration > 0 else { return nil }
        let times = (0..<frames).map { CMTime(seconds: duration * (Double($0) + 0.5) / Double(frames), preferredTimescale: 6000) }
        let rows = (frames + columns - 1) / columns
        var canvas: CGContext?
        for await frame in generator.images(for: times) {
            guard !Task.isCancelled else { return nil }
            guard let image = try? frame.image, let index = times.firstIndex(of: frame.requestedTime) else { continue }
            let size = min(image.width, 256)
            if canvas == nil {
                canvas = CGContext(data: nil, width: size * columns, height: size * rows, bitsPerComponent: 8, bytesPerRow: 0,
                                   space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            }
            canvas?.draw(image, in: CGRect(x: index % columns * size, y: (rows - 1 - index / columns) * size, width: size, height: size))
        }
        guard let canvas, let pixels = canvas.data, let device = MTLCreateSystemDefaultDevice() else { return nil }
        let format = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm_srgb, width: canvas.width, height: canvas.height, mipmapped: false)
        guard let texture = device.makeTexture(descriptor: format) else { return nil }
        texture.replace(region: MTLRegionMake2D(0, 0, canvas.width, canvas.height), mipmapLevel: 0, withBytes: pixels, bytesPerRow: canvas.bytesPerRow)
        return Sheet(image: texture, frames: frames, rows: rows)
    }
}
