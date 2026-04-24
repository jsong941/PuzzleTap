import SwiftUI

struct GameView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: GameViewModel
    @ObservedObject private var dailyStore = DailyChallengeStore.shared

    private let tileSize: CGFloat = 52
    private let tileSpacing: CGFloat = 4

    init(mode: GameMode = .freePlay) {
        _viewModel = StateObject(wrappedValue: GameViewModel(mode: mode))
    }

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
        if timerFraction > 0.5 { return Color(hex: "00F5FF") }
        else if timerFraction > 0.25 { return Color(hex: "FFD700") }
        else { return Color(hex: "FF073A") }
    }

    private var remainingTileCount: Int {
        viewModel.board.flatMap { $0 }.compactMap { $0 }.count
    }

    // MM:SS for elapsed time
    private var elapsedFormatted: String {
        let t = Int(viewModel.elapsedTime)
        return String(format: "%d:%02d", t / 60, t % 60)
    }

    var body: some View {
        ZStack {
            Color(hex: "0A0E1A").ignoresSafeArea()

            VStack(spacing: 8) {
                topHUD
                board
                bottomBar
            }

            if viewModel.isGameOver || viewModel.isGameWon {
                endOverlay
            }
        }
    }

    // MARK: - Top HUD

    private var topHUD: some View {
        // ZStack so left/center/right don't compete for width
        ZStack {
            // Left: back button
            HStack {
                Button { dismiss() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .bold))
                        Text(viewModel.mode == .dailyChallenge ? "DAILY" : "FREE PLAY")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(Color(hex: "00F5FF").opacity(0.55))
                }
                Spacer()
            }

            // Center: score + streak
            HStack(spacing: 20) {
                hudPill(value: "\(viewModel.score)", suffix: "PTS", color: Color(hex: "00F5FF"))
                hudPill(
                    value: viewModel.multiplier > 1
                        ? "\(viewModel.streak) ×\(viewModel.multiplier)"
                        : "\(viewModel.streak)",
                    suffix: "STR",
                    color: Color(hex: "BF5FFF")
                )
            }

            // Right: tiles or elapsed time
            HStack {
                Spacer()
                if viewModel.mode == .dailyChallenge {
                    hudPill(value: elapsedFormatted, suffix: "TIME", color: Color(hex: "FFD700"))
                } else {
                    hudPill(value: "\(remainingTileCount)", suffix: "LEFT", color: Color(hex: "39FF14"))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 36)
        .padding(.bottom, 4)
    }

    private func hudPill(value: String, suffix: String, color: Color) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: 3) {
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .monospaced))
                .foregroundColor(color)
                .shadow(color: color.opacity(0.7), radius: 5)
            Text(suffix)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(color.opacity(0.45))
        }
    }

    // MARK: - Board

    private var board: some View {
        ZStack(alignment: .topLeading) {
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
                        .onTapGesture { viewModel.tileTapped(at: position) }
                    } else {
                        Color.clear.frame(width: tileSize, height: tileSize)
                    }
                }
            }
            .frame(width: gridWidth, height: gridHeight)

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
    }

    // MARK: - Bottom bar (timer / attempt indicator)

    @ViewBuilder
    private var bottomBar: some View {
        if viewModel.mode == .dailyChallenge {
            // Attempt pips
            HStack(spacing: 10) {
                Text("ATTEMPT")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(Color.white.opacity(0.3))
                ForEach(1...dailyStore.maxAttempts, id: \.self) { i in
                    Circle()
                        .fill(i <= dailyStore.attemptsUsed
                              ? Color(hex: "FFD700")
                              : Color.white.opacity(0.15))
                        .frame(width: 10, height: 10)
                        .shadow(color: i <= dailyStore.attemptsUsed
                                ? Color(hex: "FFD700").opacity(0.6) : .clear, radius: 4)
                }
            }
            .padding(.bottom, 12)
        } else {
            // Countdown bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 12)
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
    }

    // MARK: - End overlay

    private var endOverlay: some View {
        ZStack {
            Color.black.opacity(0.75).ignoresSafeArea()

            if viewModel.mode == .dailyChallenge {
                dailyEndCard
            } else {
                freePlayEndCard
            }
        }
    }

    private var freePlayEndCard: some View {
        VStack(spacing: 20) {
            Text(viewModel.isGameWon ? "BOARD CLEARED!" : "GAME OVER")
                .font(.system(size: 36, weight: .black, design: .monospaced))
                .foregroundColor(viewModel.isGameWon ? Color(hex: "39FF14") : Color(hex: "FF073A"))
                .shadow(color: (viewModel.isGameWon
                                ? Color(hex: "39FF14")
                                : Color(hex: "FF073A")).opacity(0.9), radius: 16)

            VStack(spacing: 4) {
                Text("FINAL SCORE")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: "00F5FF").opacity(0.7))
                Text("\(viewModel.score)")
                    .font(.system(size: 48, weight: .black, design: .monospaced))
                    .foregroundColor(Color(hex: "00F5FF"))
                    .shadow(color: Color(hex: "00F5FF").opacity(0.8), radius: 12)
            }

            HStack(spacing: 16) {
                Button { dismiss() } label: {
                    Text("HOME")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: "00F5FF"))
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(
                            Capsule()
                                .fill(Color(hex: "00F5FF").opacity(0.12))
                                .overlay(Capsule().stroke(Color(hex: "00F5FF").opacity(0.4), lineWidth: 1.5))
                        )
                }

                Button { viewModel.restart() } label: {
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
        }
        .padding(40)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(hex: "0D1117").opacity(0.95))
                .overlay(RoundedRectangle(cornerRadius: 20)
                    .stroke(Color(hex: "00F5FF").opacity(0.3), lineWidth: 1.5))
        )
    }

    private var dailyEndCard: some View {
        VStack(spacing: 20) {
            Text("BOARD CLEARED!")
                .font(.system(size: 32, weight: .black, design: .monospaced))
                .foregroundColor(Color(hex: "39FF14"))
                .shadow(color: Color(hex: "39FF14").opacity(0.9), radius: 16)

            // Time
            VStack(spacing: 4) {
                Text("TIME")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: "FFD700").opacity(0.7))
                Text(elapsedFormatted)
                    .font(.system(size: 52, weight: .black, design: .monospaced))
                    .foregroundColor(Color(hex: "FFD700"))
                    .shadow(color: Color(hex: "FFD700").opacity(0.8), radius: 14)
            }

            if let attempt = dailyStore.completionAttempt {
                Text("attempt \(attempt) of \(dailyStore.maxAttempts)")
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundColor(Color.white.opacity(0.4))
            }

            HStack(spacing: 16) {
                // Share
                Button {
                    let text = dailyStore.shareText()
                    let av = UIActivityViewController(activityItems: [text], applicationActivities: nil)
                    if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                       let root = scene.windows.first?.rootViewController {
                        av.popoverPresentationController?.sourceView = root.view
                        root.present(av, animated: true)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                        Text("SHARE")
                    }
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: "39FF14"))
                    .padding(.horizontal, 28)
                    .padding(.vertical, 13)
                    .background(
                        Capsule()
                            .fill(Color(hex: "39FF14").opacity(0.12))
                            .overlay(Capsule().stroke(Color(hex: "39FF14").opacity(0.5), lineWidth: 1.5))
                            .shadow(color: Color(hex: "39FF14").opacity(0.3), radius: 8)
                    )
                }

                Button { dismiss() } label: {
                    Text("DONE")
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: "0A0E1A"))
                        .padding(.horizontal, 32)
                        .padding(.vertical, 13)
                        .background(
                            Capsule()
                                .fill(Color(hex: "39FF14"))
                                .shadow(color: Color(hex: "39FF14").opacity(0.8), radius: 10)
                        )
                }
            }
        }
        .padding(40)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(hex: "0D1117").opacity(0.95))
                .overlay(RoundedRectangle(cornerRadius: 20)
                    .stroke(Color(hex: "39FF14").opacity(0.3), lineWidth: 1.5))
        )
    }
}
