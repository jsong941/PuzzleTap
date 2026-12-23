import Foundation
import Testing
@testable import PuzzleTap

struct GameViewModelTests {
    @Test func allShapesAreClearable() {
        for shape in GameViewModel.allShapes {
            #expect(shape.flatMap { $0 }.filter { $0 }.count == 72)
        }
    }

    // Fixed expected boards: a board that varies between launches or devices fails here.
    @Test func hardBoardIsIdenticalForEveryone() {
        #expect(TestDevice().game(.dailyChallenge).layout == "pc.MucOmo.Vc/oPcpOvCovoUV/vmvmv.pCpmv./M.Ou.vo.vu.M/.OvcPm.ouOcu/umupcPcucuMP/puv.UMOp.Mpc")
    }

    @Test func regularBoardIsIdenticalForEveryone() {
        #expect(TestDevice().game(.dailyRegular).layout == "mv.ucocmv.po/vocoucpopmcp/opouc.mcuvu./c.mp.mv.om.o/.ucocv.vcvpm/popuouvuvpmc/mpm.vpuv.uum")
    }

    @Test func attemptsGetDifferentBoards() {
        let game = TestDevice().game(.dailyRegular)
        let first = game.layout
        game.restart()
        #expect(game.layout != first)
    }

    @Test func dailyReshufflesAreIdentical() {
        let a = TestDevice().game(.dailyRegular), b = TestDevice().game(.dailyRegular)
        for _ in 0..<3 {
            a.shuffleRemainingTiles()
            b.shuffleRemainingTiles()
            #expect(a.layout == b.layout)
        }
    }

    @Test func deadEndIsReshuffledIntoAPlayableBoard() async throws {
        let game = TestDevice().game(.freePlay)
        game.place([(0, 0, .prism), (0, 1, .prism),
                    (3, 5, .core), (3, 6, .void), (4, 5, .void), (4, 6, .core)])
        game.tap(0, 0)
        game.tap(0, 1)
        try await waitForDissolve()
        #expect(game.showShuffleNotice)
        #expect(PathFinder(rows: 7, cols: 12).hasValidMoves(board: game.board))
    }

    @Test func fastMatchThroughDissolvingTilesIsNotPenalised() {
        let game = TestDevice().game(.dailyRegular)
        game.place([(3, 3, .core), (3, 4, .void), (3, 5, .void), (3, 6, .core),
                    (2, 3, .pulse), (4, 3, .pulse), (2, 6, .prism), (4, 6, .prism),
                    (2, 4, .matrix), (2, 5, .circuit), (4, 4, .circuit), (4, 5, .matrix)])
        game.tap(3, 4)
        game.tap(3, 5)
        game.tap(3, 3)
        game.tap(3, 6)
        #expect(!game.isPenalized)
        #expect(game.streak == 2)
    }

    @Test func pausingStopsTheClockAndDoesNotSkipAFreeze() {
        let game = TestDevice().game(.dailyRegular)
        game.place([(0, 0, .core), (0, 1, .void), (5, 5, .core), (5, 6, .void)])
        game.tap(0, 0)
        game.tap(0, 1)
        #expect(game.isPenalized)
        game.pause()
        game.tick(Date().addingTimeInterval(10))
        #expect(game.elapsedTime < 1)
        game.resume()
        #expect(game.isPenalized)
        game.advance(2.1)
        #expect(!game.isPenalized)
    }

    @Test func secondPenaltyEndsTheGame() {
        let game = TestDevice().game(.dailyRegular)
        game.place([(0, 0, .core), (0, 1, .void), (5, 5, .core), (5, 6, .void)])
        game.tap(0, 0)
        game.tap(0, 1)
        game.advance(2.1)
        game.tap(0, 0)
        game.tap(0, 1)
        #expect(game.gameOverReason == "2 PENALTIES")
    }

    @Test func timeLimitEndsDailyButNotEndless() {
        for (mode, limit) in [(GameMode.dailyRegular, 120.0), (.dailyChallenge, 90.0)] {
            let daily = TestDevice().game(mode)
            daily.advance(limit - 1)
            #expect(daily.isInProgress)
            daily.advance(1.1)
            #expect(daily.gameOverReason == "TIME'S UP")
        }
        let endless = TestDevice().game(.freePlay)
        endless.advance(3_600)
        #expect(endless.isInProgress)
    }

    @Test func matchingTheLastPairBeatsTheClock() async throws {
        let device = TestDevice()
        let store = device.daily()
        let game = GameViewModel(mode: .dailyRegular, daily: store, stats: device.stats())
        game.place([(2, 2, .core), (2, 5, .core)])
        game.advance(game.dailyTimeLimit - 0.1)
        game.tap(2, 2)
        game.tap(2, 5)
        game.tick(Date().addingTimeInterval(60))
        game.pause()
        try await waitForDissolve()
        #expect(game.isGameWon)
        #expect(!game.isGameOver)
        #expect(!game.isPaused)
        #expect(store.regularCurrentStreak == 1)
    }

    @Test func quittingTheLastAttemptEndsTheStreak() {
        let device = TestDevice()
        device.defaults.set(4, forKey: "streak_current")
        device.defaults.set("20261221", forKey: "streak_lastWinDate")
        let store = device.daily()
        let game = GameViewModel(mode: .dailyChallenge, daily: store, stats: device.stats())
        game.restart()
        #expect(store.currentStreak == 4)
        game.restart()
        game.quit()
        #expect(store.currentStreak == 0)
    }

    @Test func boardsCanAlwaysBeCleared() async throws {
        let device = TestDevice()
        let daily = device.daily(), stats = device.stats()
        let games = (0..<60).map { _ in GameViewModel(mode: .freePlay, daily: daily, stats: stats) }
        let deadline = Date().addingTimeInterval(45)
        while games.contains(where: \.isInProgress), Date() < deadline {
            for game in games where game.isInProgress { game.playNextPair() }
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(games.filter { $0.isGameWon }.count == 60)
        #expect(stats.totalWins == 60)
    }
}
