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
    @Published private(set) var currentStreak: Int = 0
    @Published private(set) var longestStreak: Int = 0
    private(set) var lastWinDate: String = ""

    // MARK: - Regular tier
    @Published private(set) var regularAttemptsUsed: Int = 0
    @Published private(set) var regularIsCompleted: Bool = false
    @Published private(set) var regularCompletionTimeSeconds: Double? = nil
    @Published private(set) var regularCompletionAttempt: Int? = nil
    @Published private(set) var regularCurrentStreak: Int = 0
    @Published private(set) var regularLongestStreak: Int = 0
    private(set) var regularLastWinDate: String = ""

    private static let kCurrentStreak        = "streak_current"
    private static let kLongestStreak        = "streak_longest"
    private static let kLastWinDate          = "streak_lastWinDate"
    private static let kRegularCurrentStreak = "streak_reg_current"
    private static let kRegularLongestStreak = "streak_reg_longest"
    private static let kRegularLastWinDate   = "streak_reg_lastWinDate"

    // The day the published state belongs to. A game that runs past midnight still counts for this day.
    private var loadedDay = Date()

    private init() { load() }

    func refreshIfNewDay() {
        guard Self.dayString(Date()) != today else { return }
        loadedDay = Date()
        load()
    }

    // MARK: - Persistence keys (date-scoped so state resets each day)

    // Fixed Gregorian calendar: device calendars such as Buddhist or Hebrew would otherwise
    // change the daily seed, the day number and the storage keys.
    private static let calendar = Calendar(identifier: .gregorian)

    private static func format(_ date: Date, _ dateFormat: String) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = dateFormat
        return f.string(from: date)
    }

    private static func dayString(_ date: Date) -> String { format(date, "yyyyMMdd") }

    private var storageKey: String { "daily_\(Self.format(loadedDay, "yyyy-MM-dd"))" }
    private var today: String { Self.dayString(loadedDay) }
    private var yesterday: String {
        Self.dayString(Self.calendar.date(byAdding: .day, value: -1, to: loadedDay)!)
    }

    var daySeed: UInt64 { UInt64(today)! }

    private func load() {
        let key = storageKey

        // Hard tier
        attemptsUsed = UserDefaults.standard.integer(forKey: "\(key)_attempts")
        isCompleted = UserDefaults.standard.bool(forKey: "\(key)_completed")
        let t = UserDefaults.standard.double(forKey: "\(key)_time")
        completionTimeSeconds = t > 0 ? t : nil
        let a = UserDefaults.standard.integer(forKey: "\(key)_completionAttempt")
        completionAttempt = a > 0 ? a : nil

        currentStreak = UserDefaults.standard.integer(forKey: Self.kCurrentStreak)
        longestStreak = UserDefaults.standard.integer(forKey: Self.kLongestStreak)
        lastWinDate   = UserDefaults.standard.string(forKey: Self.kLastWinDate) ?? ""
        if !lastWinDate.isEmpty && lastWinDate != today && lastWinDate != yesterday {
            currentStreak = 0
            UserDefaults.standard.set(0, forKey: Self.kCurrentStreak)
        }

        // Regular tier
        regularAttemptsUsed = UserDefaults.standard.integer(forKey: "\(key)_reg_attempts")
        regularIsCompleted = UserDefaults.standard.bool(forKey: "\(key)_reg_completed")
        let rt = UserDefaults.standard.double(forKey: "\(key)_reg_time")
        regularCompletionTimeSeconds = rt > 0 ? rt : nil
        let ra = UserDefaults.standard.integer(forKey: "\(key)_reg_completionAttempt")
        regularCompletionAttempt = ra > 0 ? ra : nil

        regularCurrentStreak = UserDefaults.standard.integer(forKey: Self.kRegularCurrentStreak)
        regularLongestStreak = UserDefaults.standard.integer(forKey: Self.kRegularLongestStreak)
        regularLastWinDate   = UserDefaults.standard.string(forKey: Self.kRegularLastWinDate) ?? ""
        if !regularLastWinDate.isEmpty && regularLastWinDate != today && regularLastWinDate != yesterday {
            regularCurrentStreak = 0
            UserDefaults.standard.set(0, forKey: Self.kRegularCurrentStreak)
        }
    }

    // MARK: - State queries

    var canPlay: Bool { attemptsUsed < maxAttempts }
    var attemptsRemaining: Int { max(0, maxAttempts - attemptsUsed) }
    var canPlayRegular: Bool { regularAttemptsUsed < maxAttempts }
    var regularAttemptsRemaining: Int { max(0, maxAttempts - regularAttemptsUsed) }

    // Day number starting from launch date (April 24 2026 = Day 1)
    var dayNumber: Int {
        let cal = Self.calendar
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
            UserDefaults.standard.set(regularAttemptsUsed, forKey: "\(key)_reg_attempts")
        } else {
            guard canPlay else { return }
            attemptsUsed += 1
            UserDefaults.standard.set(attemptsUsed, forKey: "\(key)_attempts")
        }
    }

    func recordCompletion(timeSeconds: Double, regular: Bool = false) {
        let key = storageKey
        if regular {
            guard !regularIsCompleted else { return }
            regularIsCompleted = true
            regularCompletionTimeSeconds = timeSeconds
            regularCompletionAttempt = regularAttemptsUsed
            UserDefaults.standard.set(true, forKey: "\(key)_reg_completed")
            UserDefaults.standard.set(timeSeconds, forKey: "\(key)_reg_time")
            UserDefaults.standard.set(regularAttemptsUsed, forKey: "\(key)_reg_completionAttempt")
            recordStreakWin(regular: true)
        } else {
            guard !isCompleted else { return }
            isCompleted = true
            completionTimeSeconds = timeSeconds
            completionAttempt = attemptsUsed
            UserDefaults.standard.set(true, forKey: "\(key)_completed")
            UserDefaults.standard.set(timeSeconds, forKey: "\(key)_time")
            UserDefaults.standard.set(attemptsUsed, forKey: "\(key)_completionAttempt")
            recordStreakWin()
        }
    }

    func recordStreakWin(regular: Bool = false) {
        if regular {
            guard regularLastWinDate != today else { return }
            regularCurrentStreak = (regularLastWinDate == yesterday) ? regularCurrentStreak + 1 : 1
            if regularCurrentStreak > regularLongestStreak {
                regularLongestStreak = regularCurrentStreak
                UserDefaults.standard.set(regularLongestStreak, forKey: Self.kRegularLongestStreak)
            }
            regularLastWinDate = today
            UserDefaults.standard.set(regularCurrentStreak, forKey: Self.kRegularCurrentStreak)
            UserDefaults.standard.set(today, forKey: Self.kRegularLastWinDate)
        } else {
            guard lastWinDate != today else { return }
            currentStreak = (lastWinDate == yesterday) ? currentStreak + 1 : 1
            if currentStreak > longestStreak {
                longestStreak = currentStreak
                UserDefaults.standard.set(longestStreak, forKey: Self.kLongestStreak)
            }
            lastWinDate = today
            UserDefaults.standard.set(currentStreak, forKey: Self.kCurrentStreak)
            UserDefaults.standard.set(today, forKey: Self.kLastWinDate)
        }
    }

    func recordStreakFailure(regular: Bool = false) {
        if regular {
            guard regularCurrentStreak > 0 else { return }
            regularCurrentStreak = 0
            UserDefaults.standard.set(0, forKey: Self.kRegularCurrentStreak)
        } else {
            guard currentStreak > 0 else { return }
            currentStreak = 0
            UserDefaults.standard.set(0, forKey: Self.kCurrentStreak)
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
