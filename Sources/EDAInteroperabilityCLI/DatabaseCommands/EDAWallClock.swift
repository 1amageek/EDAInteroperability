import Database
import Foundation

struct EDAWallClock: WallClock {
    var now: Timestamp { Timestamp(secondsSinceUnixEpoch: Int64(Date().timeIntervalSince1970)) }
}
