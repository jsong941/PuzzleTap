import Foundation

struct StreakRecord: Equatable {
    var current = 0
    var longest = 0
    var lastWin = ""

    private var lastWinIndex: Int? { GameDay.index(of: lastWin) }

    mutating func recordWin(on day: String) {
        guard let today = GameDay.index(of: day) else { return }
        if let last = lastWinIndex {
            guard last < today else { return }
            current = last == today - 1 ? current + 1 : 1
        } else {
            current = 1
        }
        longest = max(longest, current)
        lastWin = day
    }

    mutating func recordFailure(on day: String) {
        guard lastWin != day else { return }
        current = 0
    }

    mutating func expire(asOf day: String) {
        guard let last = lastWinIndex, let today = GameDay.index(of: day), last < today - 1 else { return }
        current = 0
    }

    // A streak covers the days (lastWin - current + 1)...lastWin, so records from two devices
    // combine when those ranges touch. A zero with the same last win means the streak was lost since.
    func merged(with other: StreakRecord) -> StreakRecord {
        var result = self
        if let mine = lastWinIndex, let theirs = other.lastWinIndex {
            let (newer, newerEnd, older, olderEnd) = mine >= theirs
                ? (self, mine, other, theirs)
                : (other, theirs, self, mine)
            result = newer
            if newerEnd == olderEnd, older.current == 0 {
                result.current = 0
            } else if newer.current > 0, older.current > 0, olderEnd >= newerEnd - newer.current {
                let start = min(newerEnd - newer.current, olderEnd - older.current)
                result.current = newerEnd - start
            }
        } else if lastWinIndex == nil {
            result = other
        }
        result.longest = max(longest, other.longest, result.current)
        return result
    }
}

extension StreakRecord {
    init?(cloudValue: Any?) {
        guard let dict = cloudValue as? [String: Any],
              let current = dict["current"] as? Int,
              let longest = dict["longest"] as? Int,
              let lastWin = dict["lastWin"] as? String else { return nil }
        self.init(current: current, longest: longest, lastWin: lastWin)
    }

    var cloudValue: [String: Any] {
        ["current": current, "longest": longest, "lastWin": lastWin]
    }
}
