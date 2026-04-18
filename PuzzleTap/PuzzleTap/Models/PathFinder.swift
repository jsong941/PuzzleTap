import Foundation

struct Position: Equatable, Hashable {
    let row: Int
    let col: Int
}

struct GamePath {
    let points: [Position]
}

class PathFinder {
    let rows: Int
    let cols: Int

    init(rows: Int, cols: Int) {
        self.rows = rows
        self.cols = cols
    }

    // Returns true if `pos` is within the actual grid bounds
    private func inBounds(_ pos: Position) -> Bool {
        pos.row >= 0 && pos.row < rows && pos.col >= 0 && pos.col < cols
    }

    // Returns true if a cell is empty (nil) or is out of bounds (outside cells are always passable)
    private func isClear(_ pos: Position, board: [[Tile?]], excluding: Set<Position>) -> Bool {
        if excluding.contains(pos) { return true }
        if !inBounds(pos) { return true } // outside grid is always clear
        return board[pos.row][pos.col] == nil
    }

    // Check that every cell along a horizontal segment from col1 to col2 on a given row is clear,
    // excluding the endpoint positions from the blocking check.
    private func horizontalClear(row: Int, col1: Int, col2: Int,
                                  board: [[Tile?]], excluding: Set<Position>) -> Bool {
        let minCol = min(col1, col2)
        let maxCol = max(col1, col2)
        for c in minCol...maxCol {
            let pos = Position(row: row, col: c)
            if !isClear(pos, board: board, excluding: excluding) {
                return false
            }
        }
        return true
    }

    // Check that every cell along a vertical segment from row1 to row2 on a given col is clear.
    private func verticalClear(col: Int, row1: Int, row2: Int,
                                board: [[Tile?]], excluding: Set<Position>) -> Bool {
        let minRow = min(row1, row2)
        let maxRow = max(row1, row2)
        for r in minRow...maxRow {
            let pos = Position(row: r, col: col)
            if !isClear(pos, board: board, excluding: excluding) {
                return false
            }
        }
        return true
    }

    func findPath(from: Position, to: Position, board: [[Tile?]]) -> GamePath? {
        let excluding = Set([from, to])

        // --- 0 bends: direct horizontal or vertical line ---
        if from.row == to.row {
            if horizontalClear(row: from.row, col1: from.col, col2: to.col,
                                board: board, excluding: excluding) {
                return GamePath(points: [from, to])
            }
        } else if from.col == to.col {
            if verticalClear(col: from.col, row1: from.row, row2: to.row,
                             board: board, excluding: excluding) {
                return GamePath(points: [from, to])
            }
        }

        // --- 1 bend ---
        // Corner at (from.row, to.col)
        let corner1 = Position(row: from.row, col: to.col)
        if isClear(corner1, board: board, excluding: excluding) {
            let hOk = horizontalClear(row: from.row, col1: from.col, col2: corner1.col,
                                      board: board, excluding: excluding)
            let vOk = verticalClear(col: corner1.col, row1: corner1.row, row2: to.row,
                                    board: board, excluding: excluding)
            if hOk && vOk {
                return GamePath(points: [from, corner1, to])
            }
        }

        // Corner at (to.row, from.col)
        let corner2 = Position(row: to.row, col: from.col)
        if isClear(corner2, board: board, excluding: excluding) {
            let vOk = verticalClear(col: from.col, row1: from.row, row2: corner2.row,
                                    board: board, excluding: excluding)
            let hOk = horizontalClear(row: corner2.row, col1: corner2.col, col2: to.col,
                                      board: board, excluding: excluding)
            if vOk && hOk {
                return GamePath(points: [from, corner2, to])
            }
        }

        // --- 2 bends ---

        // H-V-H: from → (from.row, midCol) → (to.row, midCol) → to
        // midCol scans -1...cols (inclusive) so paths can go outside the grid
        for midCol in -1...cols {
            let c1 = Position(row: from.row, col: midCol)
            let c2 = Position(row: to.row, col: midCol)

            // The two intermediate corners must both be clear
            if !isClear(c1, board: board, excluding: excluding) { continue }
            if !isClear(c2, board: board, excluding: excluding) { continue }

            let h1 = horizontalClear(row: from.row, col1: from.col, col2: midCol,
                                     board: board, excluding: excluding)
            guard h1 else { continue }

            let v = verticalClear(col: midCol, row1: from.row, row2: to.row,
                                  board: board, excluding: excluding)
            guard v else { continue }

            let h2 = horizontalClear(row: to.row, col1: midCol, col2: to.col,
                                     board: board, excluding: excluding)
            guard h2 else { continue }

            // Deduplicate collinear points (when from.row == to.row this reduces to 1-bend)
            var pts: [Position] = [from]
            if c1 != from { pts.append(c1) }
            if c2 != c1 && c2 != to { pts.append(c2) }
            pts.append(to)
            return GamePath(points: pts)
        }

        // V-H-V: from → (midRow, from.col) → (midRow, to.col) → to
        // midRow scans -1...rows (inclusive)
        for midRow in -1...rows {
            let c1 = Position(row: midRow, col: from.col)
            let c2 = Position(row: midRow, col: to.col)

            if !isClear(c1, board: board, excluding: excluding) { continue }
            if !isClear(c2, board: board, excluding: excluding) { continue }

            let v1 = verticalClear(col: from.col, row1: from.row, row2: midRow,
                                   board: board, excluding: excluding)
            guard v1 else { continue }

            let h = horizontalClear(row: midRow, col1: from.col, col2: to.col,
                                    board: board, excluding: excluding)
            guard h else { continue }

            let v2 = verticalClear(col: to.col, row1: midRow, row2: to.row,
                                   board: board, excluding: excluding)
            guard v2 else { continue }

            var pts: [Position] = [from]
            if c1 != from { pts.append(c1) }
            if c2 != c1 && c2 != to { pts.append(c2) }
            pts.append(to)
            return GamePath(points: pts)
        }

        return nil
    }

    func hasValidMoves(board: [[Tile?]]) -> Bool {
        // Collect all occupied positions grouped by tile type
        var byType: [TileType: [Position]] = [:]
        for r in 0..<rows {
            for c in 0..<cols {
                if let tile = board[r][c] {
                    byType[tile.type, default: []].append(Position(row: r, col: c))
                }
            }
        }

        for (_, positions) in byType {
            guard positions.count >= 2 else { continue }
            for i in 0..<positions.count {
                for j in (i + 1)..<positions.count {
                    if findPath(from: positions[i], to: positions[j], board: board) != nil {
                        return true
                    }
                }
            }
        }
        return false
    }
}
