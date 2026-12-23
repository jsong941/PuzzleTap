import SwiftUI
import Combine
import UIKit

enum GameMode: Identifiable, Equatable {
    case freePlay
    case dailyChallenge  // hard tier
    case dailyRegular    // regular tier

    var id: String {
        switch self {
        case .freePlay: return "free"
        case .dailyChallenge: return "daily"
        case .dailyRegular: return "dailyRegular"
        }
    }

    var isDaily: Bool { self != .freePlay }
    var dailyTimeLimit: Double { self == .dailyRegular ? 120 : 90 }
}

@MainActor
class GameViewModel: ObservableObject {
    // MARK: - Constants
    let rows = 7
    let cols = 12
    var dailyTimeLimit: Double { mode.dailyTimeLimit }
    let streakWindow: Double = 4.0
    let maxMultiplier = 8
    let dissolveDuration: Double = 0.22
    let penaltyFreeze: Double = 2.0
    let shuffleNoticeDuration: Double = 1.6

    let mode: GameMode

    // MARK: - Board shapes (7×12 grid, 72 tiles each = 12 per type × 6 types = 36 pairs)
    // Each shape has exactly 12 holes so tiles always come in pairs and the board is clearable.

    // Shape A — diamond center (72)  12+10+10+8+10+10+12
    //  col: 0  1  2  3  4  5  6  7  8  9 10 11
    // row0: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row1: ■  ■  ■  ■  ·  ■  ■  ·  ■  ■  ■  ■  (10)
    // row2: ■  ■  ■  ·  ■  ■  ■  ■  ·  ■  ■  ■  (10)
    // row3: ■  ■  ■  ·  ·  ■  ■  ·  ·  ■  ■  ■  (8)
    // row4: ■  ■  ■  ·  ■  ■  ■  ■  ·  ■  ■  ■  (10)
    // row5: ■  ■  ■  ■  ·  ■  ■  ·  ■  ■  ■  ■  (10)
    // row6: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    static let shapeA: [[Bool]] = [
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  false, true,  true,  false, true,  true,  true,  true ],
        [true,  true,  true,  false, true,  true,  true,  true,  false, true,  true,  true ],
        [true,  true,  true,  false, false, true,  true,  false, false, true,  true,  true ],
        [true,  true,  true,  false, true,  true,  true,  true,  false, true,  true,  true ],
        [true,  true,  true,  true,  false, true,  true,  false, true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
    ]

    // Shape B — three staggered row holes (72)  12+8+12+8+12+8+12
    //  col: 0  1  2  3  4  5  6  7  8  9 10 11
    // row0: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row1: ■  ■  ·  ·  ■  ■  ■  ■  ·  ·  ■  ■  (8)
    // row2: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row3: ■  ·  ·  ■  ■  ■  ■  ■  ■  ·  ·  ■  (8)
    // row4: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row5: ■  ■  ■  ·  ·  ■  ■  ·  ·  ■  ■  ■  (8)
    // row6: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    static let shapeB: [[Bool]] = [
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  false, false, true,  true,  true,  true,  false, false, true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  false, false, true,  true,  true,  true,  true,  true,  false, false, true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  false, false, true,  true,  false, false, true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
    ]

    // Shape C — symmetric outward spiral (72)  10+10+10+12+10+10+10
    //  col: 0  1  2  3  4  5  6  7  8  9 10 11
    // row0: ■  ■  ■  ■  ·  ■  ■  ·  ■  ■  ■  ■  (10)
    // row1: ■  ■  ·  ■  ■  ■  ■  ■  ■  ·  ■  ■  (10)
    // row2: ■  ·  ■  ■  ■  ■  ■  ■  ■  ■  ·  ■  (10)
    // row3: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row4: ■  ·  ■  ■  ■  ■  ■  ■  ■  ■  ·  ■  (10)
    // row5: ■  ■  ·  ■  ■  ■  ■  ■  ■  ·  ■  ■  (10)
    // row6: ■  ■  ■  ■  ·  ■  ■  ·  ■  ■  ■  ■  (10)
    static let shapeC: [[Bool]] = [
        [true,  true,  true,  true,  false, true,  true,  false, true,  true,  true,  true ],
        [true,  true,  false, true,  true,  true,  true,  true,  true,  false, true,  true ],
        [true,  false, true,  true,  true,  true,  true,  true,  true,  true,  false, true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  false, true,  true,  true,  true,  true,  true,  true,  true,  false, true ],
        [true,  true,  false, true,  true,  true,  true,  true,  true,  false, true,  true ],
        [true,  true,  true,  true,  false, true,  true,  false, true,  true,  true,  true ],
    ]

    // Shape D — diagonal slash (72)  10+10+10+12+10+10+10
    //  col: 0  1  2  3  4  5  6  7  8  9 10 11
    // row0: ■  ■  ·  ■  ■  ■  ■  ■  ■  ·  ■  ■  (10)
    // row1: ■  ■  ■  ·  ■  ■  ■  ■  ■  ■  ·  ■  (10)
    // row2: ■  ■  ■  ■  ·  ■  ■  ■  ■  ■  ■  ·  (10)
    // row3: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row4: ·  ■  ■  ■  ■  ■  ■  ·  ■  ■  ■  ■  (10)
    // row5: ■  ·  ■  ■  ■  ■  ■  ■  ·  ■  ■  ■  (10)
    // row6: ■  ■  ·  ■  ■  ■  ■  ■  ■  ·  ■  ■  (10)
    static let shapeD: [[Bool]] = [
        [true,  true,  false, true,  true,  true,  true,  true,  true,  false, true,  true ],
        [true,  true,  true,  false, true,  true,  true,  true,  true,  true,  false, true ],
        [true,  true,  true,  true,  false, true,  true,  true,  true,  true,  true,  false],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [false, true,  true,  true,  true,  true,  true,  false, true,  true,  true,  true ],
        [true,  false, true,  true,  true,  true,  true,  true,  false, true,  true,  true ],
        [true,  true,  false, true,  true,  true,  true,  true,  true,  false, true,  true ],
    ]

    // Shape E — double hourglass (72)  12+10+8+12+8+10+12
    //  col: 0  1  2  3  4  5  6  7  8  9 10 11
    // row0: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row1: ■  ■  ■  ■  ·  ■  ■  ·  ■  ■  ■  ■  (10)
    // row2: ■  ■  ■  ■  ·  ·  ·  ·  ■  ■  ■  ■  (8)
    // row3: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row4: ■  ■  ■  ■  ·  ·  ·  ·  ■  ■  ■  ■  (8)
    // row5: ■  ■  ■  ■  ·  ■  ■  ·  ■  ■  ■  ■  (10)
    // row6: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    static let shapeE: [[Bool]] = [
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  false, true,  true,  false, true,  true,  true,  true ],
        [true,  true,  true,  true,  false, false, false, false, true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  false, false, false, false, true,  true,  true,  true ],
        [true,  true,  true,  true,  false, true,  true,  false, true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
    ]

    // Shape F — mid-sparse cross (72)  10+12+10+8+10+12+10
    //  col: 0  1  2  3  4  5  6  7  8  9 10 11
    // row0: ■  ■  ·  ■  ■  ■  ■  ■  ■  ·  ■  ■  (10)
    // row1: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row2: ■  ■  ■  ■  ■  ·  ■  ■  ■  ■  ■  ·  (10)
    // row3: ■  ·  ■  ■  ·  ■  ■  ·  ■  ■  ·  ■  (8)
    // row4: ·  ■  ■  ■  ■  ■  ·  ■  ■  ■  ■  ■  (10)
    // row5: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row6: ■  ■  ■  ·  ■  ■  ■  ■  ·  ■  ■  ■  (10)
    static let shapeF: [[Bool]] = [
        [true,  true,  false, true,  true,  true,  true,  true,  true,  false, true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  false, true,  true,  true,  true,  true,  false],
        [true,  false, true,  true,  false, true,  true,  false, true,  true,  false, true ],
        [false, true,  true,  true,  true,  true,  false, true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  false, true,  true,  true,  true,  false, true,  true,  true ],
    ]

    // Shape G — dramatic left-gap row (72)  11+11+12+4+12+11+11
    //  col: 0  1  2  3  4  5  6  7  8  9 10 11
    // row0: ■  ■  ■  ■  ■  ■  ·  ■  ■  ■  ■  ■  (11)
    // row1: ■  ■  ■  ■  ■  ■  ■  ■  ·  ■  ■  ■  (11)
    // row2: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row3: ·  ·  ·  ·  ·  ·  ·  ·  ■  ■  ■  ■  (4)   ← dramatic gap
    // row4: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row5: ■  ■  ■  ·  ■  ■  ■  ■  ■  ■  ■  ■  (11)
    // row6: ■  ■  ■  ■  ■  ■  ■  ■  ■  ·  ■  ■  (11)
    static let shapeG: [[Bool]] = [
        [true,  true,  true,  true,  true,  true,  false, true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  false, true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [false, false, false, false, false, false, false, false, true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  false, true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  false, true,  true ],
    ]

    // Shape H — bottom-left staircase (72)  12+12+12+12+10+8+6
    //  col: 0  1  2  3  4  5  6  7  8  9 10 11
    // row0: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row1: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row2: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row3: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (12)
    // row4: ·  ·  ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    // row5: ·  ·  ·  ·  ■  ■  ■  ■  ■  ■  ■  ■  (8)
    // row6: ·  ·  ·  ·  ·  ·  ■  ■  ■  ■  ■  ■  (6)
    static let shapeH: [[Bool]] = [
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [false, false, true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [false, false, false, false, true,  true,  true,  true,  true,  true,  true,  true ],
        [false, false, false, false, false, false, true,  true,  true,  true,  true,  true ],
    ]

    static let allShapes: [[[Bool]]] = [shapeA, shapeB, shapeC, shapeD, shapeE, shapeF, shapeG, shapeH]

    // MARK: - Published state
    @Published var board: [[Tile?]] = []
    @Published var currentMask: [[Bool]] = GameViewModel.shapeA
    @Published var currentShapeIndex: Int = 0
    @Published var score: Int = 0
    @Published var streak: Int = 0
    @Published var multiplier: Int = 1
    @Published var elapsedTime: Double = 0
    @Published var isGameOver: Bool = false
    @Published var isGameWon: Bool = false
    @Published private(set) var isPaused: Bool = false
    @Published private(set) var gameOverReason: String = ""
    @Published var selectedPosition: Position? = nil
    @Published var currentPath: GamePath? = nil
    @Published var showPath: Bool = false
    @Published var dissolvingPositions: Set<Position> = []
    @Published private(set) var isPenalized: Bool = false
    @Published private(set) var showShuffleNotice: Bool = false
    @Published var penaltyCount: Int = 0

    var dailyTimeRemaining: Double { max(0, dailyTimeLimit - elapsedTime) }
    var isInProgress: Bool { !isGameOver && !isGameWon }

    // MARK: - Private
    private var timerCancellable: AnyCancellable?
    private var boardGeneration: Int = 0
    private var lastMatchTime: Date? = nil
    private var lastTick: Date? = nil
    private var pathGeneration: Int = 0
    // Measured in elapsedTime so pausing can't be used to wait out a freeze.
    private var penaltyEndsAt: Double = 0
    private var shuffleNoticeEndsAt: Double = 0
    private let pathFinder: PathFinder

    private let daily: DailyChallengeStore
    private let stats: StatsStore
    // Set on daily boards, so the same moves lead to the same reshuffles for everyone.
    private var reshuffleRNG: SeededRNG?

    init(mode: GameMode = .freePlay, daily: DailyChallengeStore? = nil, stats: StatsStore? = nil) {
        self.mode = mode
        self.daily = daily ?? .shared
        self.stats = stats ?? .shared
        pathFinder = PathFinder(rows: rows, cols: cols)
        startGame()
    }

    private func startGame() {
        stats.recordGameStart()
        switch mode {
        case .dailyChallenge:
            daily.recordAttemptStart()
            setupBoard(seed: daily.daySeed &+ UInt64(daily.attemptsUsed))
        case .dailyRegular:
            daily.recordAttemptStart(regular: true)
            setupBoard(seed: daily.daySeed &+ 1000 &+ UInt64(daily.regularAttemptsUsed))
        case .freePlay:
            setupBoard()
        }
        startElapsedTimer()
    }

    deinit {
        timerCancellable?.cancel()
    }

    // MARK: - Board Setup

    func setupBoard(seed: UInt64? = nil) {
        let shapeIdx: Int
        if seed != nil {
            // Rotate shapes 1-7 by day number
            let day = daily.dayNumber
            shapeIdx = (day - 1) % 7 + 1
        } else {
            shapeIdx = Int.random(in: 0..<Self.allShapes.count)
        }
        currentShapeIndex = shapeIdx
        let mask = Self.allShapes[shapeIdx]
        currentMask = mask

        let activeCells = mask.flatMap { $0 }.filter { $0 }.count
        let tilesPerType = activeCells / TileType.allCases.count

        var tiles: [Tile] = []
        for type_ in TileType.allCases {
            for _ in 0..<tilesPerType {
                tiles.append(Tile(type: type_))
            }
        }

        if let seed = seed {
            var rng = SeededRNG(seed: seed)
            tiles.shuffle(using: &rng)
        } else {
            tiles.shuffle()
        }

        // Place tiles in raster order, greedily avoiding same-type orthogonal neighbors.
        var newBoard: [[Tile?]] = Array(repeating: Array(repeating: nil, count: cols), count: rows)
        var pool = tiles
        for r in 0..<rows {
            for c in 0..<cols {
                guard mask[r][c] else { continue }
                let blocked = neighborTypes(row: r, col: c, board: newBoard)
                if let idx = pool.firstIndex(where: { !blocked.contains($0.type) }) {
                    newBoard[r][c] = pool.remove(at: idx)
                } else {
                    newBoard[r][c] = pool.removeFirst()
                }
            }
        }

        // Assign decoys only for hard daily challenge (not regular).
        if let seed = seed, mode == .dailyChallenge {
            var rng = SeededRNG(seed: seed &+ 2)
            let decoyMap: [TileType: TileType] = [
                .circuit: .matrix, .matrix: .circuit,
                .prism: .void,     .void: .prism,
                .core: .pulse,     .pulse: .core,
            ]
            var positionsByType: [TileType: [Position]] = [:]
            for r in 0..<rows {
                for c in 0..<cols {
                    guard let tile = newBoard[r][c] else { continue }
                    positionsByType[tile.type, default: []].append(Position(row: r, col: c))
                }
            }
            // Dictionary order changes on every launch, which would give each player different decoys.
            for type in TileType.allCases {
                guard let positions = positionsByType[type], let decoy = decoyMap[type] else { continue }
                var shuffled = positions
                for i in stride(from: shuffled.count - 1, through: 1, by: -1) {
                    let j = Int(rng.next() % UInt64(i + 1))
                    shuffled.swapAt(i, j)
                }
                var i = 0
                while i + 1 < shuffled.count {
                    if rng.next() % 100 < 28 {
                        for pos in [shuffled[i], shuffled[i + 1]] {
                            if var tile = newBoard[pos.row][pos.col] {
                                tile.decoyType = decoy
                                newBoard[pos.row][pos.col] = tile
                            }
                        }
                    }
                    i += 2
                }
            }
        }

        reshuffleRNG = seed.map { SeededRNG(seed: $0 &+ 500_000) }
        board = newBoard
    }

    private func neighborTypes(row: Int, col: Int, board: [[Tile?]]) -> Set<TileType> {
        var types = Set<TileType>()
        for (dr, dc) in [(0,1),(0,-1),(1,0),(-1,0)] {
            let r = row + dr, c = col + dc
            guard r >= 0, r < rows, c >= 0, c < cols, let t = board[r][c] else { continue }
            types.insert(t.type)
        }
        return types
    }

    // MARK: - Timers

    private func startElapsedTimer() {
        timerCancellable?.cancel()
        lastTick = Date()
        timerCancellable = Timer.publish(every: 0.1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] now in self?.tick(now) }
    }

    func tick(_ now: Date) {
        guard isInProgress, !isPaused else { return }
        let delta = max(0, now.timeIntervalSince(lastTick ?? now))
        lastTick = now
        // The last pair is already matched and only animating out; the clock stops at the match.
        guard !isBoardCleared(ignoringDissolving: true) else { return }

        elapsedTime += delta
        if isPenalized, elapsedTime >= penaltyEndsAt { isPenalized = false }
        if showShuffleNotice, elapsedTime >= shuffleNoticeEndsAt { showShuffleNotice = false }
        if mode.isDaily, elapsedTime >= dailyTimeLimit {
            endGame(reason: "TIME'S UP")
        }
    }

    func pause() {
        guard isInProgress else { return }
        isPaused = true
        lastTick = nil
    }

    func resume() {
        lastTick = Date()
        isPaused = false
    }

    func quit() {
        timerCancellable?.cancel()
        if isInProgress { recordFailureIfOutOfAttempts() }
    }

    // MARK: - Tile Interaction

    func tileTapped(at position: Position) {
        guard isInProgress, !isPaused, !isPenalized else { return }
        guard !dissolvingPositions.contains(position) else { return }
        guard let tappedTile = board[position.row][position.col] else { return }

        guard let selected = selectedPosition else {
            selectedPosition = position
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            return
        }

        if selected == position {
            selectedPosition = nil
            return
        }

        guard let selectedTile = board[selected.row][selected.col] else {
            selectedPosition = position
            return
        }

        if selectedTile.type == tappedTile.type,
           let path = pathFinder.findPath(from: selected, to: position, board: boardWithoutDissolving()) {
            initiateMatch(from: selected, to: position, path: path)
            return
        }

        // Both daily tiers use penalty system; Endless just deselects
        if mode.isDaily {
            applyPenalty()
        } else {
            selectedPosition = position
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    private func applyPenalty() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
        selectedPosition = nil
        streak = 0
        multiplier = 1
        lastMatchTime = nil
        penaltyCount += 1

        if penaltyCount >= 2 {
            endGame(reason: "2 PENALTIES")
            return
        }

        penaltyEndsAt = elapsedTime + penaltyFreeze
        isPenalized = true
    }

    // Matched tiles stay on the board while they animate out but must not block a fast next match.
    private func boardWithoutDissolving() -> [[Tile?]] {
        var result = board
        for pos in dissolvingPositions { result[pos.row][pos.col] = nil }
        return result
    }

    private func initiateMatch(from pos1: Position, to pos2: Position, path: GamePath) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        selectedPosition = nil

        let now = Date()
        if let last = lastMatchTime, now.timeIntervalSince(last) <= streakWindow {
            streak += 1
        } else {
            streak = 1
        }
        lastMatchTime = now
        multiplier = min(streak, maxMultiplier)

        currentPath = path
        showPath = true
        pathGeneration += 1
        let pathGen = pathGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, self.pathGeneration == pathGen else { return }
            self.showPath = false
            self.currentPath = nil
        }

        dissolvingPositions.insert(pos1)
        dissolvingPositions.insert(pos2)

        let gen = boardGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + dissolveDuration) { [weak self] in
            guard let self, self.boardGeneration == gen, self.isInProgress else { return }
            self.board[pos1.row][pos1.col] = nil
            self.board[pos2.row][pos2.col] = nil
            self.dissolvingPositions.remove(pos1)
            self.dissolvingPositions.remove(pos2)
            self.checkBoardState()
        }
    }

    private func checkBoardState() {
        if isBoardCleared() {
            score = max(0, 10_000 - Int(elapsedTime) * 20)
            if mode.isDaily {
                daily.recordCompletion(timeSeconds: elapsedTime, regular: mode == .dailyRegular)
            }
            stats.recordWin(shapeIndex: currentShapeIndex, time: elapsedTime)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            isGameWon = true
            isPaused = false
            timerCancellable?.cancel()
            return
        }
        // Don't shuffle while another dissolve is still in flight — the pending
        // callback would nil out tiles that the shuffle has already moved.
        guard dissolvingPositions.isEmpty else { return }
        if !pathFinder.hasValidMoves(board: board) {
            shuffleRemainingTiles()
            shuffleNoticeEndsAt = elapsedTime + shuffleNoticeDuration
            showShuffleNotice = true
        }
    }

    private func isBoardCleared(ignoringDissolving: Bool = false) -> Bool {
        let cells = ignoringDissolving ? boardWithoutDissolving() : board
        return cells.allSatisfy { row in row.allSatisfy { $0 == nil } }
    }

    // MARK: - Shuffle

    func shuffleRemainingTiles() {
        var positions: [Position] = []
        var tiles: [Tile] = []
        for r in 0..<rows {
            for c in 0..<cols {
                if let tile = board[r][c] {
                    positions.append(Position(row: r, col: c))
                    tiles.append(tile)
                }
            }
        }
        // Some arrangement always has a move: the first two tiles in raster order can always connect.
        var shuffled = board
        repeat {
            if reshuffleRNG != nil {
                tiles.shuffle(using: &reshuffleRNG!)
            } else {
                tiles.shuffle()
            }
            for (i, pos) in positions.enumerated() {
                shuffled[pos.row][pos.col] = tiles[i]
            }
        } while !pathFinder.hasValidMoves(board: shuffled)
        board = shuffled
        selectedPosition = nil
    }

    // MARK: - End / Restart

    private func endGame(reason: String) {
        timerCancellable?.cancel()
        gameOverReason = reason
        isPenalized = false
        showShuffleNotice = false
        isGameOver = true
        recordFailureIfOutOfAttempts()
    }

    private func recordFailureIfOutOfAttempts() {
        if mode == .dailyChallenge, !daily.isCompleted, daily.attemptsRemaining == 0 {
            daily.recordStreakFailure()
        } else if mode == .dailyRegular, !daily.regularIsCompleted, daily.regularAttemptsRemaining == 0 {
            daily.recordStreakFailure(regular: true)
        }
    }

    func restart() {
        boardGeneration += 1
        pathGeneration += 1
        score = 0
        streak = 0
        multiplier = 1
        elapsedTime = 0
        isGameOver = false
        isGameWon = false
        isPaused = false
        gameOverReason = ""
        selectedPosition = nil
        currentPath = nil
        showPath = false
        lastMatchTime = nil
        dissolvingPositions = []
        isPenalized = false
        showShuffleNotice = false
        penaltyCount = 0
        startGame()
    }
}
