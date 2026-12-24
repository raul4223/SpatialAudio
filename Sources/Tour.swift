import Combine
import Foundation

// The introduction, one step at a time. A step that completes by itself stays
// on screen for a moment and moves on. None of them is required.
final class Tour: ObservableObject {
    enum Step: Int, CaseIterable { case connect, turnOn, play, effect, ready }

    @Published private(set) var step = Step.connect
    // The headphones shown inside the sphere. Empty while looking for them.
    @Published private(set) var headphones: Headphones?

    // Nothing moves while the window is covered.
    @Published var visible = true

    private let model: Model
    private let pause: TimeInterval
    private var searching = true
    private var pending: DispatchWorkItem?
    private var subscription: AnyCancellable?

    init(model: Model, search: TimeInterval = 1.2, pause: TimeInterval = 2.2) {
        self.model = model
        self.pause = pause
        // Headphones that are already connected also make an entrance.
        DispatchQueue.main.asyncAfter(deadline: .now() + search) { [weak self] in
            self?.searching = false
            self?.update()
        }
        // objectWillChange arrives before the new values, so read them on the next turn.
        subscription = model.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] in self?.update() }
    }

    var done: Bool {
        switch step {
        case .connect: headphones != nil
        case .turnOn: model.active
        case .play: model.active && !model.waiting
        // macOS does not tell apps whether the effect is on, so the person confirms it.
        case .effect, .ready: false
        }
    }

    func next() {
        pending?.cancel()
        pending = nil
        guard let following = Step(rawValue: step.rawValue + 1) else { return }
        step = following
        update()
    }

    private func update() {
        let found = !searching && model.headphones.supportsSpatialAudio ? model.headphones : nil
        if headphones != found { headphones = found }
        guard done else {
            pending?.cancel()
            pending = nil
            return
        }
        guard pending == nil else { return }
        let work = DispatchWorkItem { [weak self] in self?.next() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + pause, execute: work)
    }
}
