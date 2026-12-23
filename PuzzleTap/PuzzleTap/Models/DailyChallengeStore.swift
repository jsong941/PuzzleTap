import Foundation
import Combine

@MainActor
class DailyChallengeStore: ObservableObject {
    static let shared = DailyChallengeStore()

    let maxAttempts = 3

    // MARK: - Hard tier
    @Published private(set) var attemptsUsed: Int = 0
    @Published private(set) var isCompleted: Bool = false
    @Published private(set) var completionTimeSeconds: Double? = nil
    @Published private(set) var completionAttempt: Int? = nil
    @Published private var hardStreak = StreakRecord()
    var currentStreak: Int { hardStreak.current }
    var longestStreak: Int { hardStreak.longest }

    // MARK: - Regular tier
    @Published private(set) var regularAttemptsUsed: Int = 0
    @Published private(set) var regularIsCompleted: Bool = false
    @Published private(set) var regularCompletionTimeSeconds: Double? = nil
    @Published private(set) var regularCompletionAttempt: Int? = nil
    @Published private var regularStreak = StreakRecord()
    var regularCurrentStreak: Int { regularStreak.current }
    var regularLongestStreak: Int { regularStreak.longest }

    private static let hardStreakKey = "streak"
    private static let regularStreakKey = "streak_reg"

    private let defaults: UserDefaults
    private let cloud: CloudStorage
    private let now: () -> Date

    // The day the published state belongs to. A game that runs past midnight still counts for this day.
    private var loadedDay: Date

    init(defaults: UserDefaults = .standard,
         cloud: CloudStorage = NSUbiquitousKeyValueStore.default,
         now: @escaping () -> Date = { Date() }) {
        self.defaults = defaults
        self.cloud = cloud
        self.now = now
        loadedDay = now()
        load()
    }

    func refreshIfNewDay() {
        let date = now()
        guard GameDay.format(date) != today else { return }
        loadedDay = date
        load()
    }

    // MARK: - Persistence (date-scoped keys so state resets each day)

    private var storageKey: String { "daily_\(GameDay.format(loadedDay, "yyyy-MM-dd"))" }
    private var today: String { GameDay.format(loadedDay) }

    var daySeed: UInt64 { UInt64(today)! }

    private func load() {
        let key = storageKey

        // Hard tier
        attemptsUsed = defaults.integer(forKey: "\(key)_attempts")
        isCompleted = defaults.bool(forKey: "\(key)_completed")
        let t = defaults.double(forKey: "\(key)_time")
        completionTimeSeconds = t > 0 ? t : nil
        let a = defaults.integer(forKey: "\(key)_completionAttempt")
        completionAttempt = a > 0 ? a : nil

        // Regular tier
        regularAttemptsUsed = defaults.integer(forKey: "\(key)_reg_attempts")
        regularIsCompleted = defaults.bool(forKey: "\(key)_reg_completed")
        let rt = defaults.double(forKey: "\(key)_reg_time")
        regularCompletionTimeSeconds = rt > 0 ? rt : nil
        let ra = defaults.integer(forKey: "\(key)_reg_completionAttempt")
        regularCompletionAttempt = ra > 0 ? ra : nil

        hardStreak = loadStreak(Self.hardStreakKey)
        regularStreak = loadStreak(Self.regularStreakKey)
        mergeCloud()
    }

    private func loadStreak(_ key: String) -> StreakRecord {
        StreakRecord(
            current: defaults.integer(forKey: "\(key)_current"),
            longest: defaults.integer(forKey: "\(key)_longest"),
            lastWin: defaults.string(forKey: "\(key)_lastWinDate") ?? ""
        )
    }

    private func save(_ streak: StreakRecord, _ key: String) {
        defaults.set(streak.current, forKey: "\(key)_current")
        defaults.set(streak.longest, forKey: "\(key)_longest")
        defaults.set(streak.lastWin, forKey: "\(key)_lastWinDate")
        if !streak.lastWin.isEmpty, StreakRecord(cloudValue: cloud.object(forKey: key)) != streak {
            cloud.set(streak.cloudValue, forKey: key)
        }
    }

    func mergeCloud() {
        hardStreak = mergedWithCloud(hardStreak, Self.hardStreakKey)
        regularStreak = mergedWithCloud(regularStreak, Self.regularStreakKey)
    }

    private func mergedWithCloud(_ local: StreakRecord, _ key: String) -> StreakRecord {
        var result = local
        if let remote = StreakRecord(cloudValue: cloud.object(forKey: key)) {
            result = local.merged(with: remote)
        }
        result.expire(asOf: today)
        save(result, key)
        return result
    }

    // MARK: - State queries

    var canPlay: Bool { attemptsUsed < maxAttempts }
    var attemptsRemaining: Int { max(0, maxAttempts - attemptsUsed) }
    var canPlayRegular: Bool { regularAttemptsUsed < maxAttempts }
    var regularAttemptsRemaining: Int { max(0, maxAttempts - regularAttemptsUsed) }

    // Day number starting from launch date (April 24 2026 = Day 1)
    var dayNumber: Int {
        let cal = GameDay.calendar
        guard let epoch = cal.date(from: DateComponents(year: 2026, month: 4, day: 24)) else { return 1 }
        return max(1, (cal.dateComponents([.day], from: epoch, to: loadedDay).day ?? 0) + 1)
    }

    // MARK: - Mutations

    func recordAttemptStart(regular: Bool = false) {
        refreshIfNewDay()
        let key = storageKey
        if regular {
            guard canPlayRegular else { return }
            regularAttemptsUsed += 1
            defaults.set(regularAttemptsUsed, forKey: "\(key)_reg_attempts")
        } else {
            guard canPlay else { return }
            attemptsUsed += 1
            defaults.set(attemptsUsed, forKey: "\(key)_attempts")
        }
    }

    func recordCompletion(timeSeconds: Double, regular: Bool = false) {
        let key = storageKey
        if regular {
            guard !regularIsCompleted else { return }
            regularIsCompleted = true
            regularCompletionTimeSeconds = timeSeconds
            regularCompletionAttempt = regularAttemptsUsed
            defaults.set(true, forKey: "\(key)_reg_completed")
            defaults.set(timeSeconds, forKey: "\(key)_reg_time")
            defaults.set(regularAttemptsUsed, forKey: "\(key)_reg_completionAttempt")
            recordStreakWin(regular: true)
        } else {
            guard !isCompleted else { return }
            isCompleted = true
            completionTimeSeconds = timeSeconds
            completionAttempt = attemptsUsed
            defaults.set(true, forKey: "\(key)_completed")
            defaults.set(timeSeconds, forKey: "\(key)_time")
            defaults.set(attemptsUsed, forKey: "\(key)_completionAttempt")
            recordStreakWin()
        }
    }

    private func recordStreakWin(regular: Bool = false) {
        if regular {
            regularStreak.recordWin(on: today)
            save(regularStreak, Self.regularStreakKey)
        } else {
            hardStreak.recordWin(on: today)
            save(hardStreak, Self.hardStreakKey)
        }
    }

    func recordStreakFailure(regular: Bool = false) {
        if regular {
            regularStreak.recordFailure(on: today)
            save(regularStreak, Self.regularStreakKey)
        } else {
            hardStreak.recordFailure(on: today)
            save(hardStreak, Self.hardStreakKey)
        }
    }

    // MARK: - Share text

    func shareText(regular: Bool = false) -> String {
        let tier = regular ? "REG" : "HARD"
        let time = regular ? regularCompletionTimeSeconds : completionTimeSeconds
        let attempt = regular ? regularCompletionAttempt : completionAttempt
        guard let time, let attempt else { return "" }
        let mins = Int(time) / 60
        let secs = Int(time) % 60
        let timeStr = String(format: "%d:%02d", mins, secs)
        let bolts = String(repeating: "⚡", count: max(1, maxAttempts - attempt + 1))
        return "PuzzleTap Daily #\(dayNumber) [\(tier)]\n\(bolts) Cleared in \(timeStr) (attempt \(attempt)/\(maxAttempts))"
    }
}
