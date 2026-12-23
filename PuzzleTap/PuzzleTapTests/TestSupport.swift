import Foundation
@testable import PuzzleTap

final class FakeCloud: CloudStorage {
    var values: [String: Any] = [:]
    var dictionaryRepresentation: [String: Any] { values }
    func object(forKey key: String) -> Any? { values[key] }
    func set(_ value: Any?, forKey key: String) { values[key] = value }
}

final class TestDevice {
    let defaults: UserDefaults
    let cloud: FakeCloud
    var date: Date

    init(cloud: FakeCloud = FakeCloud(), day: String = "2026-12-22") {
        defaults = UserDefaults(suiteName: "PuzzleTapTests-\(UUID().uuidString)")!
        self.cloud = cloud
        date = Self.noon(day)
    }

    func daily() -> DailyChallengeStore {
        DailyChallengeStore(defaults: defaults, cloud: cloud, now: { self.date })
    }

    func stats() -> StatsStore { StatsStore(defaults: defaults, cloud: cloud) }

    func game(_ mode: GameMode) -> GameViewModel {
        GameViewModel(mode: mode, daily: daily(), stats: stats())
    }

    static func noon(_ day: String) -> Date {
        let parts = day.split(separator: "-").map { Int($0)! }
        return GameDay.calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))!
    }
}

extension GameViewModel {
    func advance(_ seconds: Double) {
        pause()
        resume()
        tick(Date().addingTimeInterval(seconds))
    }

    func place(_ tiles: [(Int, Int, TileType)]) {
        var next: [[Tile?]] = Array(repeating: Array(repeating: nil, count: cols), count: rows)
        for (row, col, type) in tiles { next[row][col] = Tile(type: type) }
        board = next
    }

    func tap(_ row: Int, _ col: Int) { tileTapped(at: Position(row: row, col: col)) }

    func playNextPair() {
        let finder = PathFinder(rows: rows, cols: cols)
        var open = board
        for pos in dissolvingPositions { open[pos.row][pos.col] = nil }
        var seen: [Position] = []
        for row in 0..<rows {
            for col in 0..<cols {
                guard let tile = open[row][col] else { continue }
                let position = Position(row: row, col: col)
                if let match = seen.first(where: {
                    open[$0.row][$0.col]!.type == tile.type && finder.findPath(from: $0, to: position, board: open) != nil
                }) {
                    tileTapped(at: match)
                    tileTapped(at: position)
                    return
                }
                seen.append(position)
            }
        }
    }

    // One character per cell: the tile type, uppercased when it carries a decoy.
    var layout: String {
        let letters: [TileType: String] = [
            .circuit: "c", .prism: "p", .core: "o", .pulse: "u", .matrix: "m", .void: "v",
        ]
        return board.map { row in
            row.map { tile in
                guard let tile else { return "." }
                let letter = letters[tile.type]!
                return tile.decoyType == nil ? letter : letter.uppercased()
            }.joined()
        }.joined(separator: "/")
    }
}

func waitForDissolve() async throws {
    try await Task.sleep(for: .milliseconds(400))
}
