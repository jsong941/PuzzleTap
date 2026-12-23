import Foundation
import Combine

@MainActor
final class StatsStore: ObservableObject {
    static let shared = StatsStore()

    @Published private(set) var totalPlayed: Int = 0
    @Published private(set) var totalWins: Int = 0
    @Published private(set) var bestTimes: [Int: Double] = [:]

    var overallBestTime: Double? { bestTimes.values.min() }

    private static let shapeCount = 8
    private static let playedPrefix = "stats_played_"
    private static let winsPrefix = "stats_wins_"

    private let defaults: UserDefaults
    private let cloud: CloudStorage
    // Each device writes only its own counters, so totals add up without sync conflicts.
    private let deviceID: String
    private var ownPlayed: Int
    private var ownWins: Int

    init(defaults: UserDefaults = .standard, cloud: CloudStorage = NSUbiquitousKeyValueStore.default) {
        self.defaults = defaults
        self.cloud = cloud
        if let id = defaults.string(forKey: "stats_deviceID") {
            deviceID = id
        } else {
            deviceID = UUID().uuidString
            defaults.set(deviceID, forKey: "stats_deviceID")
        }
        ownPlayed = defaults.integer(forKey: "stats_played")
        ownWins = defaults.integer(forKey: "stats_wins")
        for i in 0..<Self.shapeCount {
            let t = defaults.double(forKey: "stats_bestTime_\(i)")
            if t > 0 { bestTimes[i] = t }
        }
        mergeCloud()
    }

    func recordGameStart() {
        ownPlayed += 1
        totalPlayed += 1
        saveCounters()
    }

    func recordWin(shapeIndex: Int, time: Double) {
        ownWins += 1
        totalWins += 1
        saveCounters()
        if let prev = bestTimes[shapeIndex], time >= prev { return }
        saveBestTime(time, shapeIndex: shapeIndex)
    }

    func mergeCloud() {
        let values = cloud.dictionaryRepresentation
        ownPlayed = max(ownPlayed, values[Self.playedPrefix + deviceID] as? Int ?? 0)
        ownWins = max(ownWins, values[Self.winsPrefix + deviceID] as? Int ?? 0)
        saveCounters()
        totalPlayed = ownPlayed + otherDevicesTotal(Self.playedPrefix, in: values)
        totalWins = ownWins + otherDevicesTotal(Self.winsPrefix, in: values)

        for i in 0..<Self.shapeCount {
            let remote = values["stats_bestTime_\(i)"] as? Double
            let best = [bestTimes[i], remote].compactMap { $0 }.filter { $0 > 0 }.min()
            if let best, best != bestTimes[i] || best != remote {
                saveBestTime(best, shapeIndex: i)
            }
        }
    }

    private func otherDevicesTotal(_ prefix: String, in values: [String: Any]) -> Int {
        values
            .filter { $0.key.hasPrefix(prefix) && $0.key != prefix + deviceID }
            .compactMap { $0.value as? Int }
            .reduce(0, +)
    }

    private func saveCounters() {
        defaults.set(ownPlayed, forKey: "stats_played")
        defaults.set(ownWins, forKey: "stats_wins")
        saveToCloud(ownPlayed, forKey: Self.playedPrefix + deviceID)
        saveToCloud(ownWins, forKey: Self.winsPrefix + deviceID)
    }

    private func saveToCloud(_ count: Int, forKey key: String) {
        guard count > 0, cloud.object(forKey: key) as? Int != count else { return }
        cloud.set(count, forKey: key)
    }

    private func saveBestTime(_ time: Double, shapeIndex: Int) {
        bestTimes[shapeIndex] = time
        defaults.set(time, forKey: "stats_bestTime_\(shapeIndex)")
        cloud.set(time, forKey: "stats_bestTime_\(shapeIndex)")
    }
}
