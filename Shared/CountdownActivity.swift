import ActivityKit
import Foundation

struct CountdownAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var name: String
        var nextWire: String?
    }
    var goalID: UUID
    var end: Date
    /// iOS keeps a live countdown on the lock screen for at most this long.
    static let window: TimeInterval = 8 * 3600
}
