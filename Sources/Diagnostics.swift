import AppKit
import SwiftUI

// Explicit launch flags only. Neither check stores microphone or system audio.
func checkOutput(_ model: Model, seconds: Int = 30) {
    guard model.output.bluetooth && model.output.available else {
        print("No stereo Bluetooth output")
        NSApp.terminate(nil)
        return
    }
    model.toggle()
    var ticks = 0
    var signal = 0
    Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { timer in
        if model.busy { return }
        ticks += 1
        if model.level > 0.0001 { signal += 1 }
        print("blocks=\(model.blocks) t=\(Double(ticks)/2) signal=\(signal) \(model.notice ?? "")")
        fflush(stdout)
        if ticks >= seconds * 2 || !model.active {
            timer.invalidate()
            model.stop()
            print("Capture stopped. Same output available: \(SpatialOutput.current().identifier == model.output.identifier)")
            fflush(stdout)
            NSApp.terminate(nil)
        }
    }
}

func preview(_ model: Model) {
    let dark = CommandLine.arguments.contains("--dark")
    let view = NSHostingView(rootView: Panel(model: model)
        .background(Color(nsColor: .windowBackgroundColor))
        .environment(\.colorScheme, dark ? .dark : .light))
    view.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: Panel.size), styleMask: [.borderless], backing: .buffered, defer: false)
    window.appearance = view.appearance
    window.contentView = view
    view.frame.size = Panel.size
    view.layoutSubtreeIfNeeded()
    if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
        view.cacheDisplay(in: view.bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) {
            FileHandle.standardOutput.write(png)
        }
    }
    NSApp.terminate(nil)
}
