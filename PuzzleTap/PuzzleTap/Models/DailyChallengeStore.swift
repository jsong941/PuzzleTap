import Foundation
import Combine

@MainActor
class DailyChallengeStore: ObservableObject {
    static let shared = DailyChallengeStore()

    let maxAttempts = 3

    @Published private(set) var attemptsUsed: Int = 0
    @Published private(set) var isCompleted: Bool = false
    @Published private(set) var completionTimeSeconds: Double? = nil
    @Published private(set) var completionAttempt: Int? = nil

    private init() { load() }

    // MARK: - Persistence keys (date-scoped so state resets each day)

    static func todayKey() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return "daily_\(f.string(from: Date()))"
    }

    private func load() {
        let key = Self.todayKey()
        attemptsUsed = UserDefaults.standard.integer(forKey: "\(key)_attempts")
        isCompleted = UserDefaults.standard.bool(forKey: "\(key)_completed")
        let t = UserDefaults.standard.double(forKey: "\(key)_time")
        completionTimeSeconds = t > 0 ? t : nil
        let a = UserDefaults.standard.integer(forKey: "\(key)_completionAttempt")
        completionAttempt = a > 0 ? a : nil
    }

    // MARK: - State queries

    var canPlay: Bool { !isCompleted && attemptsUsed < maxAttempts }
    var attemptsRemaining: Int { max(0, maxAttempts - attemptsUsed) }

    // Day number starting from launch date (April 24 2026 = Day 1)
    var dayNumber: Int {
        let cal = Calendar.current
        guard let epoch = cal.date(from: DateComponents(year: 2026, month: 4, day: 24)) else { return 1 }
        return max(1, (cal.dateComponents([.day], from: epoch, to: Date()).day ?? 0) + 1)
    }

    // MARK: - Mutations

    func recordAttemptStart() {
        guard canPlay else { return }
        let key = Self.todayKey()
        attemptsUsed += 1
        UserDefaults.standard.set(attemptsUsed, forKey: "\(key)_attempts")
    }

    func resetForTesting() {
        let key = Self.todayKey()
        for suffix in ["_attempts", "_completed", "_time", "_completionAttempt"] {
            UserDefaults.standard.removeObject(forKey: key + suffix)
        }
        attemptsUsed = 0
        isCompleted = false
        completionTimeSeconds = nil
        completionAttempt = nil
    }

    func recordCompletion(timeSeconds: Double) {
        guard !isCompleted else { return }
        let key = Self.todayKey()
        isCompleted = true
        completionTimeSeconds = timeSeconds
        completionAttempt = attemptsUsed
        UserDefaults.standard.set(true, forKey: "\(key)_completed")
        UserDefaults.standard.set(timeSeconds, forKey: "\(key)_time")
        UserDefaults.standard.set(attemptsUsed, forKey: "\(key)_completionAttempt")
    }

    // MARK: - Share text

    func shareText() -> String {
        guard let time = completionTimeSeconds, let attempt = completionAttempt else { return "" }
        let mins = Int(time) / 60
        let secs = Int(time) % 60
        let timeStr = String(format: "%d:%02d", mins, secs)
        let bolts = String(repeating: "⚡", count: max(1, maxAttempts - attempt + 1))
        return "PuzzleTap Daily #\(dayNumber)\n\(bolts) Cleared in \(timeStr) (attempt \(attempt)/\(maxAttempts))\nPlay at puzzletap.app"
    }
}
