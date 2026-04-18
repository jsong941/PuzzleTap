import SwiftUI

struct GameView: View {
    @StateObject private var viewModel = GameViewModel()

    private let tileSize: CGFloat = 52
    private let tileSpacing: CGFloat = 4

    private var gridWidth: CGFloat {
        CGFloat(viewModel.cols) * (tileSize + tileSpacing) - tileSpacing
    }

    private var gridHeight: CGFloat {
        CGFloat(viewModel.rows) * (tileSize + tileSpacing) - tileSpacing
    }

    private var timerFraction: Double {
        max(0, min(1, viewModel.timeRemaining / viewModel.totalTime))
    }

    private var timerColor: Color {
        if timerFraction > 0.5 {
            return Color(hex: "00F5FF")
        } else if timerFraction > 0.25 {
            return Color(hex: "FFD700")
        } else {
            return Color(hex: "FF073A")
        }
    }

    private var remainingTileCount: Int {
        viewModel.board.flatMap { $0 }.compactMap { $0 }.count
    }

    var body: some View {
        ZStack {
            // Background
            Color(hex: "0A0E1A")
                .ignoresSafeArea()

            VStack(spacing: 12) {
                // Top HUD bar
                HStack {
                    // Score
                    VStack(alignment: .leading, spacing: 2) {
                        Text("SCORE")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "00F5FF").opacity(0.6))
                        Text("\(viewModel.score)")
                            .font(.system(size: 22, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "00F5FF"))
                            .shadow(color: Color(hex: "00F5FF").opacity(0.7), radius: 6)
                    }

                    Spacer()

                    // Streak / Multiplier
                    VStack(spacing: 2) {
                        Text("STREAK")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "BF5FFF").opacity(0.6))
                        HStack(alignment: .lastTextBaseline, spacing: 2) {
                            Text("\(viewModel.streak)")
                                .font(.system(size: 22, weight: .bold, design: .monospaced))
                                .foregroundColor(Color(hex: "BF5FFF"))
                                .shadow(color: Color(hex: "BF5FFF").opacity(0.7), radius: 6)
                            if viewModel.multiplier > 1 {
                                Text("×\(viewModel.multiplier)")
                                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                                    .foregroundColor(Color(hex: "FFD700"))
                                    .shadow(color: Color(hex: "FFD700").opacity(0.8), radius: 5)
                            }
                        }
                    }

                    Spacer()

                    // Remaining tiles
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("TILES")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "39FF14").opacity(0.6))
                        Text("\(remainingTileCount)")
                            .font(.system(size: 22, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "39FF14"))
                            .shadow(color: Color(hex: "39FF14").opacity(0.7), radius: 6)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)

                // Grid + Path overlay
                ZStack(alignment: .topLeading) {
                    // Tile grid
                    LazyVGrid(
                        columns: Array(
                            repeating: GridItem(.fixed(tileSize), spacing: tileSpacing),
                            count: viewModel.cols
                        ),
                        spacing: tileSpacing
                    ) {
                        ForEach(0..<(viewModel.rows * viewModel.cols), id: \.self) { index in
                            let row = index / viewModel.cols
                            let col = index % viewModel.cols
                            let position = Position(row: row, col: col)

                            if viewModel.board.indices.contains(row),
                               viewModel.board[row].indices.contains(col),
                               let tile = viewModel.board[row][col] {
                                TileView(
                                    tile: tile,
                                    isSelected: viewModel.selectedPosition == position,
                                    isDissolving: viewModel.dissolvingPositions.contains(position),
                                    tileSize: tileSize
                                )
                                .onTapGesture {
                                    viewModel.tileTapped(at: position)
                                }
                            } else {
                                Color.clear
                                    .frame(width: tileSize, height: tileSize)
                            }
                        }
                    }
                    .frame(width: gridWidth, height: gridHeight)

                    // Path overlay — offset by one tile so the extended canvas
                    // aligns correctly with the grid (outside segments stay visible)
                    if viewModel.showPath, let path = viewModel.currentPath {
                        PathOverlayView(
                            path: path,
                            tileSize: tileSize,
                            tileSpacing: tileSpacing,
                            rows: viewModel.rows,
                            cols: viewModel.cols
                        )
                    }
                }
                .frame(width: gridWidth, height: gridHeight)
                .scaleEffect(0.87)

                // Timer bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        // Track
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                            .frame(height: 12)

                        // Fill
                        Capsule()
                            .fill(timerColor)
                            .frame(width: geo.size.width * timerFraction, height: 12)
                            .shadow(color: timerColor.opacity(0.7), radius: 6)
                            .animation(.linear(duration: 0.1), value: timerFraction)
                    }
                }
                .frame(height: 12)
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            }

            // Game over / Win overlay
            if viewModel.isGameOver || viewModel.isGameWon {
                Color.black.opacity(0.75)
                    .ignoresSafeArea()

                VStack(spacing: 20) {
                    Text(viewModel.isGameWon ? "BOARD CLEARED!" : "GAME OVER")
                        .font(.system(size: 36, weight: .black, design: .monospaced))
                        .foregroundColor(viewModel.isGameWon ? Color(hex: "39FF14") : Color(hex: "FF073A"))
                        .shadow(
                            color: (viewModel.isGameWon ? Color(hex: "39FF14") : Color(hex: "FF073A")).opacity(0.9),
                            radius: 16
                        )

                    VStack(spacing: 4) {
                        Text("FINAL SCORE")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "00F5FF").opacity(0.7))
                        Text("\(viewModel.score)")
                            .font(.system(size: 48, weight: .black, design: .monospaced))
                            .foregroundColor(Color(hex: "00F5FF"))
                            .shadow(color: Color(hex: "00F5FF").opacity(0.8), radius: 12)
                    }

                    Button(action: { viewModel.restart() }) {
                        Text("PLAY AGAIN")
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "0A0E1A"))
                            .padding(.horizontal, 32)
                            .padding(.vertical, 12)
                            .background(
                                Capsule()
                                    .fill(Color(hex: "00F5FF"))
                                    .shadow(color: Color(hex: "00F5FF").opacity(0.8), radius: 10)
                            )
                    }
                }
                .padding(40)
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color(hex: "0D1117").opacity(0.95))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(Color(hex: "00F5FF").opacity(0.3), lineWidth: 1.5)
                        )
                )
            }
        }
    }
}
