import Foundation
import Testing
@testable import PuzzleTap

struct StreakRecordTests {
    @Test func consecutiveWinsExtendAndGapsRestart() {
        var streak = StreakRecord()
        streak.recordWin(on: "20261230")
        streak.recordWin(on: "20261231")
        streak.recordWin(on: "20270101")
        #expect(streak == StreakRecord(current: 3, longest: 3, lastWin: "20270101"))
        streak.recordWin(on: "20270101")
        #expect(streak.current == 3)
        streak.recordWin(on: "20270105")
        #expect(streak == StreakRecord(current: 1, longest: 3, lastWin: "20270105"))
    }

    @Test func expiresOnlyAfterAMissedDay() {
        var streak = StreakRecord(current: 4, longest: 4, lastWin: "20261220")
        streak.expire(asOf: "20261221")
        #expect(streak.current == 4)
        streak.expire(asOf: "20261222")
        #expect(streak.current == 0)
        #expect(streak.longest == 4)
    }

    @Test func failingAfterTodaysWinKeepsTheStreak() {
        var streak = StreakRecord(current: 4, longest: 4, lastWin: "20261222")
        streak.recordFailure(on: "20261222")
        #expect(streak.current == 4)
        streak.recordFailure(on: "20261223")
        #expect(streak.current == 0)
    }

    @Test(arguments: [
        // Reinstalled and won today before iCloud caught up.
        (StreakRecord(current: 1, longest: 1, lastWin: "20261222"), StreakRecord(current: 10, longest: 12, lastWin: "20261221"),
         StreakRecord(current: 11, longest: 12, lastWin: "20261222")),
        // Overlapping days are not counted twice.
        (StreakRecord(current: 3, longest: 3, lastWin: "20261222"), StreakRecord(current: 3, longest: 3, lastWin: "20261221"),
         StreakRecord(current: 4, longest: 4, lastWin: "20261222")),
        // A gap between the two devices' wins.
        (StreakRecord(current: 1, longest: 1, lastWin: "20261222"), StreakRecord(current: 5, longest: 5, lastWin: "20261220"),
         StreakRecord(current: 1, longest: 5, lastWin: "20261222")),
        // Lost on one device since the shared last win.
        (StreakRecord(current: 0, longest: 5, lastWin: "20261221"), StreakRecord(current: 5, longest: 5, lastWin: "20261221"),
         StreakRecord(current: 0, longest: 5, lastWin: "20261221")),
        // Fresh device.
        (StreakRecord(current: 0, longest: 0, lastWin: ""), StreakRecord(current: 5, longest: 7, lastWin: "20261221"),
         StreakRecord(current: 5, longest: 7, lastWin: "20261221")),
    ])
    func merge(_ a: StreakRecord, _ b: StreakRecord, _ expected: StreakRecord) {
        #expect(a.merged(with: b) == expected)
        #expect(b.merged(with: a) == expected)
        #expect(expected.merged(with: a) == expected)
    }
}

struct DailyChallengeStoreTests {
    @Test func attemptsResetOnANewDay() {
        let device = TestDevice()
        let store = device.daily()
        for _ in 0..<5 { store.recordAttemptStart() }
        #expect(store.attemptsUsed == 3)
        #expect(!store.canPlay)
        #expect(store.canPlayRegular)
        device.date = TestDevice.noon("2026-12-23")
        store.refreshIfNewDay()
        #expect(store.attemptsUsed == 0)
    }

    @Test func gameFinishedAfterMidnightCountsForItsOwnDay() {
        let device = TestDevice()
        let store = device.daily()
        store.recordAttemptStart()
        device.date = TestDevice.noon("2026-12-23")
        store.recordCompletion(timeSeconds: 30)
        #expect(store.completionAttempt == 1)
        store.refreshIfNewDay()
        #expect(!store.isCompleted)
        #expect(store.currentStreak == 1)
    }

    @Test func dayNumberAndSeed() {
        #expect(TestDevice(day: "2026-04-24").daily().dayNumber == 1)
        #expect(TestDevice().daily().dayNumber == 243)
        #expect(TestDevice().daily().daySeed == 20261222)
    }

    @Test func readsStreaksSavedByVersion1() {
        let device = TestDevice()
        device.defaults.set(4, forKey: "streak_current")
        device.defaults.set(9, forKey: "streak_longest")
        device.defaults.set("20261221", forKey: "streak_lastWinDate")
        device.defaults.set(2, forKey: "streak_reg_current")
        device.defaults.set("20261221", forKey: "streak_reg_lastWinDate")
        let store = device.daily()
        #expect(store.currentStreak == 4)
        #expect(store.longestStreak == 9)
        #expect(store.regularCurrentStreak == 2)
    }

    @Test func streakReachesASecondDevice() {
        let cloud = FakeCloud()
        let phone = TestDevice(cloud: cloud), tablet = TestDevice(cloud: cloud)
        let tabletStore = tablet.daily()
        let phoneStore = phone.daily()
        phoneStore.recordAttemptStart()
        phoneStore.recordCompletion(timeSeconds: 30)
        tabletStore.mergeCloud()
        #expect(tabletStore.currentStreak == 1)
        tabletStore.recordStreakFailure()
        #expect(tabletStore.currentStreak == 1)
    }

    @Test func ignoresMalformedCloudData() {
        let cloud = FakeCloud()
        cloud.values = ["streak": "nonsense", "streak_reg": ["current": "5"]]
        #expect(TestDevice(cloud: cloud).daily().currentStreak == 0)
    }
}

struct StatsStoreTests {
    @Test func totalsAddUpAcrossDevicesAndSurviveReinstall() {
        let cloud = FakeCloud()
        let phone = TestDevice(cloud: cloud).stats(), tablet = TestDevice(cloud: cloud).stats()
        phone.recordGameStart()
        phone.recordGameStart()
        phone.recordWin(shapeIndex: 0, time: 40)
        tablet.recordGameStart()
        tablet.recordWin(shapeIndex: 0, time: 35)
        phone.mergeCloud()
        phone.mergeCloud()
        #expect(phone.totalPlayed == 3)
        #expect(phone.totalWins == 2)
        #expect(phone.bestTimes[0] == 35)
        let reinstalled = TestDevice(cloud: cloud).stats()
        #expect(reinstalled.totalPlayed == 3)
        reinstalled.recordGameStart()
        #expect(reinstalled.totalPlayed == 4)
    }

    @Test func fasterLocalTimeReplacesTheSyncedOne() {
        let cloud = FakeCloud()
        cloud.values["stats_bestTime_2"] = 50.0
        let device = TestDevice(cloud: cloud)
        device.defaults.set(20.0, forKey: "stats_bestTime_2")
        #expect(device.stats().overallBestTime == 20)
        #expect(cloud.values["stats_bestTime_2"] as? Double == 20)
    }

    @Test func keepsStatsSavedByVersion1() {
        let device = TestDevice()
        device.defaults.set(12, forKey: "stats_played")
        device.defaults.set(5, forKey: "stats_wins")
        let stats = device.stats()
        #expect(stats.totalPlayed == 12)
        #expect(stats.totalWins == 5)
    }
}
