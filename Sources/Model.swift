import AppKit

final class Model: ObservableObject {
    @Published private(set) var output = SpatialOutput.current()
    @Published private(set) var active = false
    @Published private(set) var busy = false
    @Published private(set) var level: Float = 0
    @Published private(set) var notice: String?
    @Published private(set) var waiting = false
    private let audio = SpatialSession()
    var blocks: UInt32 { audio.cycles }
    private var cycles: UInt32 = 0
    private var lastCycle: TimeInterval = 0
    private var nextCheck: TimeInterval = 0
    private var lastSignal: TimeInterval = 0
    private var clock: Timer?
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    init() {
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.poll() }
        timer.tolerance = 0.025
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
    }

    var status: String {
        if busy { return "Ligando…" }
        if !active { return "Desligado" }
        return waiting ? "Aguardando áudio" : "Em reprodução"
    }

    func poll() {
        guard !busy else { return }
        let t = now
        if t >= nextCheck {
            nextCheck = t + (!active ? 1.5 : 0.5)
            let current = SpatialOutput.current()
            if current.identifier != output.identifier || current.rate != output.rate ||
                current.available != output.available || current.name != output.name {
                output = current
                if active {
                    stop()
                    notice = "A saída mudou. Clique em Ligar para retomar."
                } else {
                    notice = nil
                }
            }
        }
        guard active else { return }
        let count = audio.cycles
        if count != cycles { cycles = count; lastCycle = t }
        if audio.failed || t - lastCycle > 3 {
            stop()
            notice = "Falha na reprodução. O som original foi restaurado. Verifique as permissões e tente novamente."
            return
        }
        let peak = audio.peak
        if peak > 0.0001 { lastSignal = t }
        if abs(peak - level) > 0.001 || (peak == 0 && level > 0) { level = peak }
        let silent = t - lastSignal > 2
        if waiting != silent { waiting = silent }
    }

    func toggle() {
        guard !busy else { return }
        if active { stop(); return }
        busy = true
        notice = nil
        DispatchQueue.main.async { [self] in
            defer { busy = false }
            output = SpatialOutput.current()
            if let message = audio.start(on: output) {
                notice = message
                return
            }
            cycles = 0
            lastCycle = now
            lastSignal = now - 3
            waiting = true
            nextCheck = 0
            active = true
        }
    }

    func stop() {
        audio.stop()
        active = false
        level = 0
        waiting = false
        notice = nil
    }
}
