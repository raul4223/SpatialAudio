import AppKit
import SwiftUI

// Explicit launch flags only. Neither check stores microphone or system audio.
func checkOutput(_ model: Model, seconds: Int = 30) {
    guard model.usable else {
        print("No compatible stereo headphones")
        NSApp.terminate(nil)
        return
    }
    model.setVisible(model, true)
    model.turnOn()
    var ticks = 0
    var signal = 0
    Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { timer in
        if model.busy { return }
        ticks += 1
        if model.meter.level > 0.0001 { signal += 1 }
        print("blocks=\(model.blocks) t=\(Double(ticks)/2) signal=\(signal) \(model.notice ?? "")")
        fflush(stdout)
        if ticks >= seconds * 2 || !model.active {
            timer.invalidate()
            model.turnOff()
            print("Capture stopped. Same output available: \(SpatialOutput.current().identifier == model.output.identifier)")
            fflush(stdout)
            NSApp.terminate(nil)
        }
    }
}

func preview(_ model: Model) {
    let dark = CommandLine.arguments.contains("--dark")
    let widget = CommandLine.arguments.contains("--widget")
    let settings = DisplaySettings()
    let widgetSize = CommandLine.arguments.contains("--minimum") ? WidgetLayout.minimum :
        CommandLine.arguments.contains("--compact") ? WidgetLayout.compact : WidgetLayout.standard
    let size = widget ? widgetSize : Panel.size
    let content = widget ? AnyView(DesktopWidget(model: model, settings: settings, openPanel: {}))
                         : AnyView(Panel(model: model, settings: settings))
    let view = NSHostingView(rootView: content
        .background(Color(nsColor: .windowBackgroundColor))
        .environment(\.colorScheme, dark ? .dark : .light))
    view.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
    window.appearance = view.appearance
    window.contentView = view
    view.frame.size = size
    view.layoutSubtreeIfNeeded()
    if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
        view.cacheDisplay(in: view.bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) {
            FileHandle.standardOutput.write(png)
        }
    }
    NSApp.terminate(nil)
}
