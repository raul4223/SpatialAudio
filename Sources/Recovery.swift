import Foundation

// Decides when an interrupted session starts again, without touching audio.
struct Recovery {
    // 100 ms keeps about 95 ms of slack over what the renderer consumes on
    // AirPods Pro. After a failure, use the original 200 ms.
    static let shortLead = 0.1
    static let safeLead = 0.2
    static let delays: [TimeInterval] = [0.3, 1, 2]
    static let stable: TimeInterval = 60

    private(set) var lead = shortLead
    // Headphones that were playing when the output changed or the Mac slept.
    private(set) var waitingFor: String?
    private var attempts = 0
    private var lastFailure: TimeInterval = -.infinity

    // Returns the wait before the next attempt, or nil to give up.
    mutating func failed(now: TimeInterval) -> TimeInterval? {
        if now - lastFailure > Self.stable { attempts = 0 }
        lastFailure = now
        lead = Self.safeLead
        guard attempts < Self.delays.count else { return nil }
        defer { attempts += 1 }
        return Self.delays[attempts]
    }

    mutating func interrupted(_ uid: String) { waitingFor = uid }

    func shouldResume(on uid: String, usable: Bool) -> Bool {
        usable && !uid.isEmpty && uid == waitingFor
    }

    mutating func clearWait() { waitingFor = nil }

    // A manual start gets every attempt back but keeps the lead that worked.
    mutating func restarted() {
        waitingFor = nil
        attempts = 0
    }
}
