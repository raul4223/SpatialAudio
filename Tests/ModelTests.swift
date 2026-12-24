import AppKit

// Runs the real model against simulated audio, with real timers.
@main struct ModelTests {
    static func wait(_ seconds: TimeInterval) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }

    static func main() {
        for (model, compatible) in [("2024 4c", true), ("2014 4c", true), ("200e 4c", true), ("2027 4c", true),
            ("200a 4c", true), ("202d 4c", true), ("2013 4c", true), ("2019 4c", true), ("2030 4c", true),
            ("2012 4c", true), ("202f 4c", true), ("2017 4c", true), ("2025 4c", true), ("201d 4c", true), ("2038 4c", true),
            ("2002 4c", false), ("200f 4c", false), ("200b 4c", false), ("2011 4c", false), ("2026 4c", false),
            ("201a 4c", false), ("2024 57e", false), ("", false), ("BuiltInSpeakerDevice", false),
            ("AirPods Max USB Audio", true)] {
            precondition(Headphones(model: model).supportsSpatialAudio == compatible, model)
        }
        print("PASS: headphones compatible with Spatial Audio")

        var rule = Recovery()
        precondition(rule.lead == 0.1 && rule.failed(now: 0) == 0.3 && rule.lead == 0.2)
        precondition(rule.failed(now: 1) == 1 && rule.failed(now: 3) == 2 && rule.failed(now: 6) == nil)
        precondition(rule.failed(now: 100) == 0.3, "a stable minute restores the attempts")

        let model = Model()
        precondition(model.phase == .off && Simulation.starts == 0)
        model.turnOn(); wait(0.8)
        precondition(model.phase == .playing && Simulation.lead == 0.1)

        // The level only runs while a window shows it.
        precondition(model.meter.level == 0)
        model.setVisible(model, true); wait(0.4)
        precondition(model.meter.level > 0)
        model.setVisible(model, false)
        precondition(model.meter.level == 0)

        // Unrelated notifications do not restart the audio.
        Simulation.notify(); wait(0.2)
        precondition(Simulation.starts == 1 && model.active)

        // Headphones leave and come back.
        Simulation.uid = "speakers"; Simulation.model = ""; Simulation.notify()
        precondition(model.phase == .interrupted && !Simulation.running); wait(1.3)
        precondition(Simulation.starts == 1, "never plays on another output")
        Simulation.uid = "pods"; Simulation.model = "2024 4c"; Simulation.notify(); wait(1.8)
        precondition(model.active && Simulation.starts == 2)

        // A call moves the same headphones to an unsupported format for a while.
        Simulation.available = false; Simulation.notify()
        precondition(model.phase == .interrupted)
        Simulation.available = true; Simulation.notify(); wait(1.8)
        precondition(model.active && Simulation.starts == 3)

        // Sleep and wake.
        model.willSleep(); Simulation.notify(); wait(1.3)
        precondition(!Simulation.running && Simulation.starts == 3)
        model.didWake(); wait(1.8)
        precondition(model.active && Simulation.starts == 4)

        // Canceling the wait, or turning off, is final.
        Simulation.available = false; Simulation.notify(); model.toggle()
        precondition(model.phase == .off)
        Simulation.available = true; Simulation.notify(); wait(1.3)
        precondition(!model.active && Simulation.starts == 4)
        print("PASS: resumes after reconnection, calls and sleep, never after turning off")

        // One failure recovers with the safer lead. Repeated ones give up.
        model.turnOn(); wait(0.2)
        Simulation.broken = true; wait(0.65); Simulation.broken = false; wait(1)
        precondition(model.active && Simulation.lead == 0.2 && Simulation.starts == 6)
        Simulation.broken = true; wait(5.5)
        precondition(!model.active && model.phase == .problem && !Simulation.running)
        Simulation.broken = false
        print("PASS: retries a failed session and then reports it")

        // Native multichannel restarts the capture without that app.
        model.turnOn(); wait(0.3)
        let before = Simulation.starts
        Simulation.native = [7]; Simulation.notify(); wait(0.1)
        precondition(model.phase == .native && Simulation.starts == before + 1)
        Simulation.native = []; wait(2)
        precondition(!model.native && model.active && Simulation.starts == before + 2)
        model.turnOff()

        // Refused permission is reported at once.
        Simulation.startError = "x"; model.turnOn(); wait(0.2)
        precondition(model.phase == .problem && model.notice == "x")
        Simulation.startError = nil

        // Optional start on connection, once per connection.
        model.turnOff(); model.startsOnConnect = true
        Simulation.notify(); wait(1.2)
        precondition(!model.active)
        Simulation.uid = "speakers"; Simulation.model = ""; Simulation.notify()
        Simulation.uid = "pods"; Simulation.model = "2024 4c"; Simulation.notify(); wait(1.6)
        precondition(model.active)
        model.turnOff()
        print("PASS: native priority, permission errors and start on connection")

        // The introduction waits for headphones, then follows each step by itself.
        Simulation.uid = "speakers"; Simulation.model = ""; Simulation.silent = true
        let person = Model()
        let tour = Tour(model: person, search: 0.1, pause: 0.4)
        wait(0.8)
        precondition(tour.step == .connect && tour.headphones == nil)
        Simulation.uid = "pods"; Simulation.model = "2024 4c"; Simulation.notify(); wait(0.1)
        precondition(tour.step == .connect && tour.done && tour.headphones == person.headphones)
        Simulation.uid = "speakers"; Simulation.model = ""; Simulation.notify(); wait(0.6)
        precondition(tour.step == .connect && tour.headphones == nil, "headphones left before moving on")
        Simulation.uid = "pods"; Simulation.model = "2024 4c"; Simulation.notify(); wait(0.6)
        precondition(tour.step == .turnOn && !person.active, "never turns on by itself")
        person.turnOn(); wait(0.8)
        precondition(tour.step == .play && !tour.done)
        Simulation.silent = false; wait(1.2)
        precondition(tour.step == .effect); wait(0.6)
        precondition(tour.step == .effect, "only the person confirms the effect")
        tour.next(); tour.next()
        precondition(tour.step == .ready)
        person.turnOff()

        // Every step can be passed without headphones.
        Simulation.uid = "speakers"; Simulation.model = ""; Simulation.notify()
        let skipping = Tour(model: person, search: 0, pause: 0.1)
        for _ in 0..<4 { skipping.next() }
        wait(0.3)
        precondition(skipping.step == .ready && skipping.headphones == nil)
        print("PASS: introduction follows the headphones and never requires them")
    }
}
