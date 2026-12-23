import Testing
@testable import PuzzleTap

struct PathFinderTests {
    let finder = PathFinder(rows: 4, cols: 5)

    private func board(_ rows: [String]) -> [[Tile?]] {
        rows.map { $0.map { $0 == "." ? nil : Tile(type: $0 == "a" ? .core : .void) } }
    }

    private func turns(_ rows: [String], _ from: (Int, Int), _ to: (Int, Int)) -> Int? {
        finder.findPath(from: Position(row: from.0, col: from.1),
                        to: Position(row: to.0, col: to.1),
                        board: board(rows)).map { $0.points.count - 2 }
    }

    @Test func straightLine() {
        #expect(turns([".....", "a..a.", ".....", "....."], (1, 0), (1, 3)) == 0)
    }

    @Test func oneTurn() {
        #expect(turns([".....", ".a...", ".....", "...a."], (1, 1), (3, 3)) == 1)
    }

    @Test func wrapsAroundTheEdge() {
        #expect(turns(["aba..", ".....", ".....", "....."], (0, 0), (0, 2)) == 2)
    }

    @Test func blockedWhenMoreThanTwoTurnsAreNeeded() {
        #expect(turns([".....", ".ab..", ".ba..", "....."], (1, 1), (2, 2)) == nil)
    }

    @Test func detectsDeadEnd() {
        #expect(!finder.hasValidMoves(board: board([".....", ".ab..", ".ba..", "....."])))
        #expect(finder.hasValidMoves(board: board([".....", ".aa..", ".bb..", "....."])))
    }
}
