import SwiftUI
import Combine

enum GameMode: Identifiable, Equatable {
    case freePlay
    case dailyChallenge

    var id: String { self == .freePlay ? "free" : "daily" }
}

@MainActor
class GameViewModel: ObservableObject {
    // MARK: - Constants
    let rows = 6
    let cols = 10
    let totalTime: Double = 120.0
    let streakWindow: Double = 4.0
    let maxMultiplier = 8
    let dissolveDuration: Double = 0.22

    let mode: GameMode

    // MARK: - Board shapes (6×10 grid, 54 tiles each = 9 per type)
    // All shapes have interior gaps for visual variety.

    // Shape A — zigzag center gap (54)  10+10+7+7+10+10
    //  col: 0  1  2  3  4  5  6  7  8  9
    // row0: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    // row1: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    // row2: ■  ■  ■  ·  ·  ·  ■  ■  ■  ■  (7)
    // row3: ■  ■  ■  ■  ·  ·  ·  ■  ■  ■  (7)
    // row4: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    // row5: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    static let shapeA: [[Bool]] = [
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  false, false, false, true,  true,  true,  true ],
        [true,  true,  true,  true,  false, false, false, true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
    ]

    // Shape B — three staggered row holes (54)  10+8+10+8+10+8
    //  col: 0  1  2  3  4  5  6  7  8  9
    // row0: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    // row1: ■  ■  ·  ·  ■  ■  ■  ■  ■  ■  (8)
    // row2: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    // row3: ■  ■  ■  ■  ■  ■  ·  ·  ■  ■  (8)
    // row4: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    // row5: ■  ■  ■  ·  ·  ■  ■  ■  ■  ■  (8)
    static let shapeB: [[Bool]] = [
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  false, false, true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  false, false, true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  false, false, true,  true,  true,  true,  true ],
    ]

    // Shape C — scattered single-cell interior gaps (54)  10+9+8+8+9+10
    //  col: 0  1  2  3  4  5  6  7  8  9
    // row0: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    // row1: ■  ■  ■  ·  ■  ■  ■  ■  ■  ■  (9)
    // row2: ■  ·  ■  ■  ■  ■  ·  ■  ■  ■  (8)
    // row3: ■  ■  ■  ■  ·  ■  ■  ■  ·  ■  (8)
    // row4: ■  ■  ■  ■  ■  ■  ·  ■  ■  ■  (9)
    // row5: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    static let shapeC: [[Bool]] = [
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  false, true,  true,  true,  true,  true,  true ],
        [true,  false, true,  true,  true,  true,  false, true,  true,  true ],
        [true,  true,  true,  true,  false, true,  true,  true,  false, true ],
        [true,  true,  true,  true,  true,  true,  false, true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
    ]

    // Shape D — diagonal slash gap (54)  10+9+9+9+9+8
    //  col: 0  1  2  3  4  5  6  7  8  9
    // row0: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    // row1: ■  ■  ■  ■  ■  ■  ■  ·  ■  ■  (9)
    // row2: ■  ■  ■  ■  ■  ■  ·  ■  ■  ■  (9)
    // row3: ■  ■  ■  ■  ■  ·  ■  ■  ■  ■  (9)
    // row4: ■  ■  ■  ■  ·  ■  ■  ■  ■  ■  (9)
    // row5: ■  ■  ■  ■  ■  ■  ■  ■  ·  ·  (8)
    static let shapeD: [[Bool]] = [
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  false, true,  true ],
        [true,  true,  true,  true,  true,  true,  false, true,  true,  true ],
        [true,  true,  true,  true,  true,  false, true,  true,  true,  true ],
        [true,  true,  true,  true,  false, true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  false, false],
    ]

    // Shape E — hourglass pinch (54)  10+9+7+7+9+10... wait 10+9+7+7+9+10=52
    // Use: 10+9+8+8+9+10=54
    //  col: 0  1  2  3  4  5  6  7  8  9
    // row0: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    // row1: ■  ■  ■  ■  ·  ■  ■  ■  ■  ■  (9)
    // row2: ■  ■  ·  ■  ■  ■  ■  ·  ■  ■  (8)
    // row3: ■  ■  ■  ·  ■  ■  ·  ■  ■  ■  (8)
    // row4: ■  ■  ■  ■  ■  ·  ■  ■  ■  ■  (9)
    // row5: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■  (10)
    static let shapeE: [[Bool]] = [
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  false, true,  true,  true,  true,  true ],
        [true,  true,  false, true,  true,  true,  true,  false, true,  true ],
        [true,  true,  true,  false, true,  true,  false, true,  true,  true ],
        [true,  true,  true,  true,  true,  false, true,  true,  true,  true ],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
    ]

    static let allShapes: [[[Bool]]] = [shapeA, shapeB, shapeC, shapeD, shapeE]

    // MARK: - Published state
    @Published var board: [[Tile?]] = []
    @Published var currentMask: [[Bool]] = GameViewModel.shapeA
    @Published var score: Int = 0
    @Published var streak: Int = 0
    @Published var multiplier: Int = 1
    @Published var timeRemaining: Double = 120.0
    @Published var elapsedTime: Double = 0
    @Published var isGameOver: Bool = false
    @Published var isGameWon: Bool = false
    @Published var selectedPosition: Position? = nil
    @Published var currentPath: GamePath? = nil
    @Published var showPath: Bool = false
    @Published var dissolvingPositions: Set<Position> = []

    // MARK: - Private
    private var timerCancellable: AnyCancellable?
    private var lastMatchTime: Date? = nil
    private let pathFinder: PathFinder

    init(mode: GameMode = .freePlay) {
        self.mode = mode
        pathFinder = PathFinder(rows: 6, cols: 10)
        if mode == .dailyChallenge {
            DailyChallengeStore.shared.recordAttemptStart()
            setupBoard(seed: Self.todaySeed())
            startElapsedTimer()
        } else {
            setupBoard()
            startTimer()
        }
    }

    deinit {
        timerCancellable?.cancel()
    }

    // MARK: - Board Setup

    static func todaySeed() -> UInt64 {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd"
        let str = f.string(from: Date())
        return UInt64(str) ?? 20260101
    }

    func setupBoard(seed: UInt64? = nil) {
        let mask: [[Bool]]
        if let seed = seed {
            var rng = SeededRNG(seed: seed &+ 1)
            let idx = Int(rng.next() % UInt64(Self.allShapes.count))
            mask = Self.allShapes[idx]
        } else {
            mask = Self.allShapes.randomElement()!
        }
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

        var newBoard: [[Tile?]] = Array(repeating: Array(repeating: nil, count: cols), count: rows)
        var index = 0
        for r in 0..<rows {
            for c in 0..<cols {
                if mask[r][c] {
                    newBoard[r][c] = tiles[index]
                    index += 1
                }
            }
        }
        board = newBoard
    }

    // MARK: - Timers

    func startTimer() {
        timerCancellable?.cancel()
        timerCancellable = Timer.publish(every: 0.1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                if self.timeRemaining > 0.1 {
                    self.timeRemaining -= 0.1
                } else {
                    self.timeRemaining = 0
                    self.endGame()
                }
            }
    }

    func startElapsedTimer() {
        timerCancellable?.cancel()
        timerCancellable = Timer.publish(every: 0.1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self, !self.isGameOver, !self.isGameWon else { return }
                self.elapsedTime += 0.1
            }
    }

    // MARK: - Tile Interaction

    func tileTapped(at position: Position) {
        guard !isGameOver, !isGameWon else { return }
        guard !dissolvingPositions.contains(position) else { return }
        guard let tappedTile = board[position.row][position.col] else { return }

        guard let selected = selectedPosition else {
            selectedPosition = position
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

        if selectedTile.type == tappedTile.type {
            if let path = pathFinder.findPath(from: selected, to: position, board: board) {
                initiateMatch(from: selected, to: position, path: path)
                return
            }
        }

        selectedPosition = position
    }

    private func initiateMatch(from pos1: Position, to pos2: Position, path: GamePath) {
        selectedPosition = nil

        let now = Date()
        if let last = lastMatchTime, now.timeIntervalSince(last) <= streakWindow {
            streak += 1
        } else {
            streak = 1
        }
        lastMatchTime = now
        multiplier = min(streak, maxMultiplier)
        score += 100 * multiplier

        currentPath = path
        showPath = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            self?.showPath = false
            self?.currentPath = nil
        }

        dissolvingPositions.insert(pos1)
        dissolvingPositions.insert(pos2)

        DispatchQueue.main.asyncAfter(deadline: .now() + dissolveDuration) { [weak self] in
            guard let self else { return }
            self.board[pos1.row][pos1.col] = nil
            self.board[pos2.row][pos2.col] = nil
            self.dissolvingPositions.remove(pos1)
            self.dissolvingPositions.remove(pos2)
            self.checkBoardState()
        }
    }

    private func checkBoardState() {
        if boardIsEmpty() {
            if mode == .dailyChallenge {
                DailyChallengeStore.shared.recordCompletion(timeSeconds: elapsedTime)
            }
            isGameWon = true
            timerCancellable?.cancel()
            return
        }
        if !pathFinder.hasValidMoves(board: board) {
            shuffleRemainingTiles()
        }
    }

    private func boardIsEmpty() -> Bool {
        board.allSatisfy { row in row.allSatisfy { $0 == nil } }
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
        tiles.shuffle()
        for (i, pos) in positions.enumerated() {
            board[pos.row][pos.col] = tiles[i]
        }
        selectedPosition = nil
    }

    // MARK: - End / Restart

    func endGame() {
        timerCancellable?.cancel()
        isGameOver = true
    }

    func restart() {
        score = 0
        streak = 0
        multiplier = 1
        timeRemaining = totalTime
        elapsedTime = 0
        isGameOver = false
        isGameWon = false
        selectedPosition = nil
        currentPath = nil
        showPath = false
        lastMatchTime = nil
        dissolvingPositions = []

        if mode == .dailyChallenge {
            DailyChallengeStore.shared.recordAttemptStart()
            setupBoard(seed: Self.todaySeed())
            startElapsedTimer()
        } else {
            setupBoard()
            startTimer()
        }
    }
}
