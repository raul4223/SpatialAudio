@main struct PriorityTests {
    static func main() {
        var rule = NativePriority()
        // Stereo only: the capture is left alone.
        precondition(!rule.update(native: [], paused: false, now: 0) && rule.processes.isEmpty)
        // Atmos starts: its app leaves the capture once, not on every check.
        precondition(rule.update(native: [7, 8], paused: false, now: 1) && rule.processes == [7, 8])
        precondition(!rule.update(native: [7, 8], paused: false, now: 2))
        precondition(!rule.update(native: [7], paused: false, now: 3))
        // A short gap between two Atmos tracks keeps the native output.
        precondition(!rule.update(native: [], paused: false, now: 3.5) && rule.processes == [7, 8])
        precondition(!rule.update(native: [7], paused: false, now: 3.9))
        // A pause of any length keeps it too, and the hold restarts on resume.
        precondition(!rule.update(native: [], paused: true, now: 60))
        precondition(!rule.update(native: [], paused: false, now: 60.5) && rule.processes == [7, 8])
        // The same app moves on to stereo: it returns to the capture once.
        precondition(rule.update(native: [], paused: false, now: 61.1) && rule.processes.isEmpty)
        precondition(!rule.update(native: [], paused: false, now: 62))
        // Another app takes over the native output.
        precondition(rule.update(native: [7], paused: false, now: 63))
        precondition(rule.update(native: [9], paused: false, now: 64) && rule.processes == [9])
        print("PASS: native multichannel audio has priority over the capture")
    }
}
