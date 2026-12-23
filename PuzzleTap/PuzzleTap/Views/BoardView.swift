import SwiftUI

struct BoardView: View {
    @ObservedObject var viewModel: GameViewModel

    private static let maxCellSize: CGFloat = 92
    private static let spacingRatio: CGFloat = 0.065

    var body: some View {
        GeometryReader { geo in
            // In a tall space the grid is drawn transposed so tiles stay as large as possible.
            let transposed = geo.size.height > geo.size.width
            let displayCols = transposed ? viewModel.rows : viewModel.cols
            let displayRows = transposed ? viewModel.cols : viewModel.rows
            let cell = max(1, min(geo.size.width / CGFloat(displayCols),
                                  geo.size.height / CGFloat(displayRows),
                                  Self.maxCellSize))
            let spacing = cell * Self.spacingRatio
            let tileSize = cell - spacing

            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(tileSize), spacing: spacing), count: displayCols),
                spacing: spacing
            ) {
                ForEach(0..<(displayRows * displayCols), id: \.self) { index in
                    let r = index / displayCols
                    let c = index % displayCols
                    cellView(at: transposed ? Position(row: c, col: r) : Position(row: r, col: c),
                             tileSize: tileSize,
                             spokenPosition: "row \(r + 1), column \(c + 1)")
                }
            }
            .frame(width: CGFloat(displayCols) * cell - spacing,
                   height: CGFloat(displayRows) * cell - spacing)
            .overlay(alignment: .topLeading) {
                if viewModel.showPath, let path = viewModel.currentPath {
                    PathOverlayView(
                        path: transposed
                            ? GamePath(points: path.points.map { Position(row: $0.col, col: $0.row) })
                            : path,
                        tileSize: tileSize,
                        tileSpacing: spacing,
                        rows: displayRows,
                        cols: displayCols
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func cellView(at position: Position, tileSize: CGFloat, spokenPosition: String) -> some View {
        if let tile = viewModel.board[position.row][position.col] {
            let isSelected = viewModel.selectedPosition == position
            TileView(
                tile: tile,
                isSelected: isSelected,
                isDissolving: viewModel.dissolvingPositions.contains(position),
                tileSize: tileSize
            )
            .contentShape(Rectangle())
            .onTapGesture { viewModel.tileTapped(at: position) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(spokenName(of: tile)), \(spokenPosition)")
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        } else {
            Color.clear.frame(width: tileSize, height: tileSize)
        }
    }

    private func spokenName(of tile: Tile) -> String {
        guard let decoy = tile.decoyType else { return tile.type.name }
        return "\(tile.type.name), disguised as \(decoy.name)"
    }
}
