import AppKit

// Texts are written in Portuguese and translated by Resources/en.strings.
func tr(_ key: String) -> String { NSLocalizedString(key, comment: "") }

// The level changes many times per second. Only the artwork observes it, so
// the rest of the interface is not laid out again.
final class Meter: ObservableObject {
    @Published fileprivate(set) var level: Float = 0
}

final class Model: ObservableObject {
    enum Phase { case off, starting, playing, waiting, native, interrupted, problem }

    @Published private(set) var output = SpatialOutput.current()
    @Published private(set) var headphones = Headphones(model: "")
    @Published private(set) var active = false
    @Published private(set) var busy = false
    @Published private(set) var notice: String?
    @Published private(set) var waiting = false
    @Published private(set) var native = false
    @Published private(set) var interrupted = false
    // Another app is playing but the capture only receives silence.
    @Published private(set) var blocked = false
    let meter = Meter()
    // Start by itself when compatible headphones connect. Off by default.
    var startsOnConnect = false

    private let audio = SpatialSession()
    private var monitor: OutputMonitor?
    private var priority = NativePriority()
    private var recovery = Recovery()
    var blocks: UInt32 { audio.cycles }
    private var cycles: UInt32 = 0
    private var lastCycle: TimeInterval = 0
    private var lastSignal: TimeInterval = 0
    private var asleep = false
    private var clock: Timer?
    private var meterClock: Timer?
    private var pending: DispatchWorkItem?
    private var visible = Set<ObjectIdentifier>()
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    init() {
        headphones = Headphones(model: output.model)
        monitor = OutputMonitor { [weak self] in self?.outputChanged() }
    }

    var usable: Bool { output.available && headphones.supportsSpatialAudio }

    var phase: Phase {
        if busy { return .starting }
        if interrupted { return .interrupted }
        if notice != nil { return .problem }
        if !active { return .off }
        if native { return .native }
        return waiting ? .waiting : .playing
    }

    var status: String {
        switch phase {
        case .off: tr("Desligado")
        case .starting: tr("Ligando…")
        case .playing: tr("Em reprodução")
        case .waiting: tr("Aguardando áudio")
        case .native: tr("Áudio nativo")
        case .interrupted: tr("Em pausa")
        case .problem: tr("Verifique")
        }
    }

    // MARK: Controls

    func toggle() { active || interrupted && !usable ? turnOff() : turnOn() }

    func turnOff() {
        stop()
        recovery.restarted()
    }

    func turnOn() {
        guard !busy && !active else { return }
        refreshOutput()
        guard usable else {
            notice = tr("Conecte AirPods ou Beats compatíveis com Áudio Espacial.")
            return
        }
        recovery.restarted()
        begin()
    }

    private func begin() {
        pending?.cancel()
        interrupted = false
        notice = nil
        busy = true
        // Let the interface show the change before Core Audio blocks.
        DispatchQueue.main.async { [self] in
            guard busy else { return }
            defer { busy = false }
            _ = updatePriority(now)
            if let message = startAudio() {
                stop()
                notice = message
                return
            }
            lastSignal = now - 3
            waiting = true
            active = true
            runClock()
        }
    }

    func stop() {
        pending?.cancel()
        pending = nil
        clock?.invalidate()
        clock = nil
        audio.stop()
        priority = NativePriority()
        native = false
        active = false
        busy = false
        waiting = false
        blocked = false
        interrupted = false
        notice = nil
        updateMeter()
    }

    // MARK: Interruptions

    func willSleep() {
        asleep = true
        if active || busy { interrupt() }
    }

    func didWake() {
        asleep = false
        outputChanged()
    }

    private func interrupt() {
        let uid = output.uid
        stop()
        recovery.interrupted(uid)
        interrupted = true
    }

    private func refreshOutput() {
        output = SpatialOutput.current()
        let found = Headphones(model: output.model)
        if found != headphones { headphones = found }
    }

    func outputChanged() {
        let current = SpatialOutput.current()
        let changed = current.uid != output.uid || current.identifier != output.identifier ||
            current.rate != output.rate || current.available != output.available
        if changed && (active || busy) { interrupt() }
        let connected = !usable || current.uid != output.uid
        if changed || current.name != output.name { refreshOutput() }
        if changed && !interrupted { notice = nil }
        guard !active && !busy && !asleep else {
            // The same notification reports native multichannel audio.
            if active { check() }
            return
        }
        let resume = interrupted && recovery.shouldResume(on: output.uid, usable: usable)
        if resume || (startsOnConnect && connected && usable) { startLater(after: 1) }
    }

    // Opening the app with the headphones already connected.
    func startIfConnected() {
        if startsOnConnect && usable && !active && !busy { startLater(after: 1) }
    }

    // Bluetooth changes format a few times while it connects.
    private func startLater(after delay: TimeInterval) {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !active, !busy, !asleep else { return }
            refreshOutput()
            guard usable else { return }
            recovery.clearWait()
            begin()
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func retry(_ message: String) {
        let delay = recovery.failed(now: now)
        guard let delay else {
            stop()
            notice = message
            return
        }
        interrupt()
        startLater(after: delay)
    }

    // MARK: Session

    private func runClock() {
        clock?.invalidate()
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.check() }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
        updateMeter()
    }

    private func check() {
        guard active else { return }
        let t = now
        if updatePriority(t), let message = startAudio() { return retry(message) }
        let count = audio.cycles
        if count != cycles { cycles = count; lastCycle = t }
        if audio.failed || t - lastCycle > 3 {
            return retry(tr("Falha na reprodução. O som original foi restaurado. Tente ligar novamente."))
        }
        if audio.peak > 0.0001 { lastSignal = t }
        let silence = t - lastSignal
        if waiting != (silence > 2) { waiting.toggle(); updateMeter() }
        let isBlocked = silence > 6 && !native && SpatialOutput.otherAppPlaying()
        if blocked != isBlocked { blocked = isBlocked }
    }

    // Native Atmos and multichannel audio always wins over the stereo capture.
    private func updatePriority(_ t: TimeInterval) -> Bool {
        let playing = output.nativeProcesses().map(\.uint32Value)
        if playing.isEmpty && priority.processes.isEmpty { return false }
        let held = priority.processes.map { NSNumber(value: $0) }
        let changed = priority.update(native: playing, paused: SpatialOutput.paused(held), now: t)
        let isNative = !priority.processes.isEmpty
        if native != isNative { native = isNative; updateMeter() }
        return changed
    }

    // Restarting also drops the queued audio, which would echo over the native output.
    private func startAudio() -> String? {
        let excluded = priority.processes.map { NSNumber(value: $0) }
        if let message = audio.start(on: output, excluding: excluded, lead: recovery.lead) { return message }
        cycles = 0
        lastCycle = now
        return nil
    }

    // MARK: Level

    // Windows report whether their artwork can be seen. Nothing runs for hidden ones.
    func setVisible(_ window: AnyObject, _ isVisible: Bool) {
        if isVisible { visible.insert(ObjectIdentifier(window)) } else { visible.remove(ObjectIdentifier(window)) }
        updateMeter()
    }

    private func updateMeter() {
        let runs = active && !waiting && !native && !visible.isEmpty
        guard runs != (meterClock != nil) else { return }
        meterClock?.invalidate()
        meterClock = nil
        guard runs else { meter.level = 0; return }
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }
            let peak = audio.peak
            if abs(peak - meter.level) > 0.02 { meter.level = peak }
        }
        timer.tolerance = 0.03
        RunLoop.main.add(timer, forMode: .common)
        meterClock = timer
    }
}
