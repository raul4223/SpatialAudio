import Foundation

// Chooses which processes stay out of the capture so macOS can play
// their Dolby Atmos or multichannel audio directly.
struct NativePriority {
    static let hold: TimeInterval = 1
    private(set) var processes: [UInt32] = []
    private var lastSeen: TimeInterval = 0

    // Returns true when the capture has to restart with the new list.
    mutating func update(native: [UInt32], paused: Bool, now: TimeInterval) -> Bool {
        if !native.isEmpty {
            lastSeen = now
            if Set(native).isSubset(of: processes) { return false }
            processes = native
            return true
        }
        if processes.isEmpty { return false }
        // Keep a paused app native. Track changes also leave a short gap.
        if paused { lastSeen = now }
        if now - lastSeen < Self.hold { return false }
        processes = []
        return true
    }
}
