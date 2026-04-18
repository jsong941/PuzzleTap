import SwiftUI
import Combine

@MainActor
class GameViewModel: ObservableObject {
    // MARK: - Constants
    let rows = 6
    let cols = 10
    let totalTime: Double = 120.0
    let streakWindow: Double = 4.0
    let maxMultiplier = 8
    let dissolveDuration: Double = 0.22

    // MARK: - Board shape
    //
    //  col: 0  1  2  3  4  5  6  7  8  9
    // row0: ■  ■  ■  ■  ■  ■  ■  ■  ·  ·   (8)
    // row1: ■  ■  ■  ■  ■  ■  ■  ■  ■  ·   (9)
    // row2: ■  ■  ■  ■  ■  ■  ■  ■  ■  ■   (10)
    // row3: ·  ■  ■  ■  ■  ■  ■  ■  ■  ■   (9)
    // row4: ·  ·  ■  ■  ■  ■  ■  ■  ■  ·   (7)
    // row5: ·  ·  ■  ■  ■  ■  ■  ·  ·  ·   (5)
    //                                total: 48
    static let boardMask: [[Bool]] = [
        [true,  true,  true,  true,  true,  true,  true,  true,  false, false],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  false],
        [true,  true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [false, true,  true,  true,  true,  true,  true,  true,  true,  true ],
        [false, false, true,  true,  true,  true,  true,  true,  true,  false],
        [false, false, true,  true,  true,  true,  true,  false, false, false],
    ]

    func isActive(row: Int, col: Int) -> Bool {
        guard row >= 0 && row < rows && col >= 0 && col < cols else { return false }
        return GameViewModel.boardMask[row][col]
    }

    // MARK: - Published state
    @Published var board: [[Tile?]] = []
    @Published var score: Int = 0
    @Published var streak: Int = 0
    @Published var multiplier: Int = 1
    @Published var timeRemaining: Double = 120.0
    @Published var isGameOver: Bool = false
    @Published var isGameWon: Bool = false
    @Published var selectedPosition: Position? = nil
    @Published var currentPath: GamePath? = nil
    @Published var showPath: Bool = false
    // Positions currently mid-dissolve — tile still on board but fading out
    @Published var dissolvingPositions: Set<Position> = []

    // MARK: - Private
    private var timerCancellable: AnyCancellable?
    private var lastMatchTime: Date? = nil
    private let pathFinder: PathFinder

    init() {
        pathFinder = PathFinder(rows: 6, cols: 10)
        setupBoard()
        startTimer()
    }

    deinit {
        timerCancellable?.cancel()
    }

    // MARK: - Board Setup

    func setupBoard() {
        var tiles: [Tile] = []
        for type_ in TileType.allCases {
            for _ in 0..<8 {
                tiles.append(Tile(type: type_))
            }
        }
        tiles.shuffle()

        var newBoard: [[Tile?]] = Array(repeating: Array(repeating: nil, count: cols), count: rows)
        var index = 0
        for r in 0..<rows {
            for c in 0..<cols {
                if GameViewModel.boardMask[r][c] {
                    newBoard[r][c] = tiles[index]
                    index += 1
                }
            }
        }
        board = newBoard
    }

    // MARK: - Timer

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

    // MARK: - Tile Interaction

    func tileTapped(at position: Position) {
        guard !isGameOver, !isGameWon else { return }
        // Ignore dissolving tiles — they're already matched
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

    // Called as soon as a valid match is confirmed.
    // Clears selection immediately so the player can start the next pair right away.
    private func initiateMatch(from pos1: Position, to pos2: Position, path: GamePath) {
        // Free up selection immediately — next pair can be tapped now
        selectedPosition = nil

        // Score & streak counted at match initiation, not after animation
        let now = Date()
        if let last = lastMatchTime, now.timeIntervalSince(last) <= streakWindow {
            streak += 1
        } else {
            streak = 1
        }
        lastMatchTime = now
        multiplier = min(streak, maxMultiplier)
        score += 100 * multiplier

        // Brief path flash (runs concurrently with dissolve)
        currentPath = path
        showPath = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            self?.showPath = false
            self?.currentPath = nil
        }

        // Start dissolve — tiles visually fade while board still blocks paths
        dissolvingPositions.insert(pos1)
        dissolvingPositions.insert(pos2)

        // Remove tiles from board after dissolve animation completes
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
        isGameOver = false
        isGameWon = false
        selectedPosition = nil
        currentPath = nil
        showPath = false
        lastMatchTime = nil
        dissolvingPositions = []
        setupBoard()
        startTimer()
    }
}
