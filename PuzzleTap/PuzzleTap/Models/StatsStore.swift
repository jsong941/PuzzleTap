import Foundation
import Combine

@MainActor
final class StatsStore: ObservableObject {
    static let shared = StatsStore()

    @Published private(set) var totalPlayed: Int = 0
    @Published private(set) var totalWins: Int = 0
    @Published private(set) var bestTimes: [Int: Double] = [:]

    var overallBestTime: Double? { bestTimes.values.min() }

    private init() {
        totalPlayed = UserDefaults.standard.integer(forKey: "stats_played")
        totalWins   = UserDefaults.standard.integer(forKey: "stats_wins")
        var times: [Int: Double] = [:]
        for i in 0..<8 {
            let t = UserDefaults.standard.double(forKey: "stats_bestTime_\(i)")
            if t > 0 { times[i] = t }
        }
        bestTimes = times
    }

    func recordGameStart() {
        totalPlayed += 1
        UserDefaults.standard.set(totalPlayed, forKey: "stats_played")
    }

    func recordWin(shapeIndex: Int, time: Double) {
        totalWins += 1
        UserDefaults.standard.set(totalWins, forKey: "stats_wins")
        if let prev = bestTimes[shapeIndex], time >= prev { return }
        bestTimes[shapeIndex] = time
        UserDefaults.standard.set(time, forKey: "stats_bestTime_\(shapeIndex)")
    }
}
