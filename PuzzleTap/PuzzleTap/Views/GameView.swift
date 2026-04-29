import SwiftUI

struct GameView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: GameViewModel
    @ObservedObject private var dailyStore = DailyChallengeStore.shared
    @State private var flashOpacity: Double = 0
    @State private var flashColor: Color = Color(hex: "39FF14")

    private let tileSize: CGFloat = 44
    private let tileSpacing: CGFloat = 3

    init(mode: GameMode = .freePlay) {
        _viewModel = StateObject(wrappedValue: GameViewModel(mode: mode))
    }

    private var gridWidth: CGFloat {
        CGFloat(viewModel.cols) * (tileSize + tileSpacing) - tileSpacing
    }

    private var gridHeight: CGFloat {
        CGFloat(viewModel.rows) * (tileSize + tileSpacing) - tileSpacing
    }

    private var elapsedFormatted: String {
        let t = Int(viewModel.elapsedTime)
        return String(format: "%d:%02d", t / 60, t % 60)
    }

    private var isRegular: Bool { viewModel.mode == .dailyRegular }

    private var tierCompletionAttempt: Int? {
        isRegular ? dailyStore.regularCompletionAttempt : dailyStore.completionAttempt
    }
    private var tierAttemptsRemaining: Int {
        isRegular ? dailyStore.regularAttemptsRemaining : dailyStore.attemptsRemaining
    }
    private var tierCanPlay: Bool {
        isRegular ? dailyStore.canPlayRegular : dailyStore.canPlay
    }

    private var timeHUDValue: String {
        viewModel.mode.isDaily
            ? String(format: "%.1f", viewModel.dailyTimeRemaining)
            : elapsedFormatted
    }

    private var timeHUDSuffix: String {
        viewModel.mode.isDaily ? "SEC" : "TIME"
    }

    private var timeHUDColor: Color {
        guard viewModel.mode.isDaily else { return Color(hex: "FFD700") }
        let t = viewModel.dailyTimeRemaining
        if t < 7 { return Color(hex: "FF073A") }
        if t < 15 { return Color(hex: "FFD700") }
        return Color(hex: "39FF14")
    }

    var body: some View {
        ZStack {
            Color(hex: "0A0E1A").ignoresSafeArea()

            VStack(spacing: 8) {
                topHUD
                board
                bottomBar
            }

            flashColor
                .opacity(flashOpacity)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            if viewModel.isGameOver || viewModel.isGameWon {
                endOverlay
            }

            penaltyOverlay
                .scaleEffect(viewModel.showPenalty ? 1.0 : 0.8)
                .opacity(viewModel.showPenalty ? 1.0 : 0.0)
                .animation(.spring(duration: 0.2), value: viewModel.showPenalty)
                .allowsHitTesting(false)
        }
        .onChange(of: viewModel.isGameWon) { _, won in
            guard won else { return }
            flashColor = Color(hex: "39FF14")
            flashOpacity = 0.45
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                withAnimation(.easeOut(duration: 0.7)) { flashOpacity = 0 }
            }
        }
        .onChange(of: viewModel.isGameOver) { _, over in
            guard over else { return }
            flashColor = Color(hex: "FF073A")
            flashOpacity = 0.4
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                withAnimation(.easeOut(duration: 0.5)) { flashOpacity = 0 }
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
                        Text(viewModel.mode == .dailyChallenge ? "CHALLENGE · HARD" :
                             viewModel.mode == .dailyRegular   ? "CHALLENGE · REG"  : "FREE PLAY")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(Color(hex: "00F5FF").opacity(0.55))
                }
                Spacer()
            }

            // Center: streak
            hudPill(
                value: viewModel.multiplier > 1
                    ? "\(viewModel.streak) ×\(viewModel.multiplier)"
                    : "\(viewModel.streak)",
                suffix: "STR",
                color: Color(hex: "BF5FFF")
            )

            // Right: elapsed time (free play) or countdown (daily)
            HStack {
                Spacer()
                hudPill(value: timeHUDValue, suffix: timeHUDSuffix, color: timeHUDColor)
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
        .overlay(alignment: .topLeading) {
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
        .scaleEffect(0.87)
    }

    // MARK: - Bottom bar (timer / attempt indicator)

    @ViewBuilder
    private var bottomBar: some View {
        if viewModel.mode.isDaily {
            let attemptsUsed = isRegular ? dailyStore.regularAttemptsUsed : dailyStore.attemptsUsed
            VStack(spacing: 10) {
                // Depleting time bar
                GeometryReader { geo in
                    let fraction = viewModel.dailyTimeRemaining / viewModel.dailyTimeLimit
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                            .frame(height: 8)
                        Capsule()
                            .fill(timeHUDColor)
                            .frame(width: max(0, geo.size.width * fraction), height: 8)
                            .shadow(color: timeHUDColor.opacity(0.7), radius: 5)
                    }
                }
                .frame(height: 8)
                .padding(.horizontal, 24)
                .animation(.linear(duration: 0.1), value: viewModel.dailyTimeRemaining)

                // Attempt pips
                HStack(spacing: 10) {
                    Text("ATTEMPT")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.3))
                    ForEach(1...dailyStore.maxAttempts, id: \.self) { i in
                        Circle()
                            .fill(i <= attemptsUsed ? Color(hex: "FFD700") : Color.white.opacity(0.15))
                            .frame(width: 10, height: 10)
                            .shadow(color: i <= attemptsUsed ? Color(hex: "FFD700").opacity(0.6) : .clear, radius: 4)
                    }
                }
            }
            .padding(.bottom, 12)
        }
    }

    // MARK: - End overlay

    private var endOverlay: some View {
        ZStack {
            Color.black.opacity(0.75).ignoresSafeArea()

            if viewModel.mode.isDaily {
                dailyEndCard
            } else {
                freePlayEndCard
            }
        }
    }

    private var penaltyOverlay: some View {
        VStack(spacing: 6) {
            Text("PENALTY")
                .font(.system(size: 30, weight: .black, design: .monospaced))
                .foregroundColor(Color(hex: "FF073A"))
                .shadow(color: Color(hex: "FF073A").opacity(0.9), radius: 12)
            Text("NO PATH  —  2s FREEZE")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(Color(hex: "FF073A").opacity(0.6))
            if viewModel.penaltyCount == 1 {
                Text("ONE MORE PENALTY AND IT'S GAME OVER")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: "FFD700"))
                    .padding(.top, 4)
            }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(hex: "0D1117").opacity(0.96))
                .overlay(RoundedRectangle(cornerRadius: 14)
                    .stroke(Color(hex: "FF073A").opacity(0.55), lineWidth: 1.5))
                .shadow(color: Color(hex: "FF073A").opacity(0.35), radius: 14)
        )
    }

    private var freePlayEndCard: some View {
        VStack(spacing: 20) {
            Text(viewModel.isGameWon ? "BOARD CLEARED!" : "GAME OVER")
                .font(.system(size: 36, weight: .black, design: .monospaced))
                .foregroundColor(viewModel.isGameWon ? Color(hex: "39FF14") : Color(hex: "FF073A"))
                .shadow(color: (viewModel.isGameWon
                                ? Color(hex: "39FF14")
                                : Color(hex: "FF073A")).opacity(0.9), radius: 16)

            if viewModel.isGameWon {
                VStack(spacing: 4) {
                    Text("COMPLETION TIME")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: "FFD700").opacity(0.7))
                    Text(elapsedFormatted)
                        .font(.system(size: 52, weight: .black, design: .monospaced))
                        .foregroundColor(Color(hex: "FFD700"))
                        .shadow(color: Color(hex: "FFD700").opacity(0.8), radius: 14)
                    Text("\(viewModel.score) PTS")
                        .font(.system(size: 18, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: "00F5FF"))
                        .shadow(color: Color(hex: "00F5FF").opacity(0.6), radius: 6)
                }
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
            if viewModel.isGameWon {
                Text("BOARD CLEARED!")
                    .font(.system(size: 32, weight: .black, design: .monospaced))
                    .foregroundColor(Color(hex: "39FF14"))
                    .shadow(color: Color(hex: "39FF14").opacity(0.9), radius: 16)

                HStack(spacing: 28) {
                    VStack(spacing: 4) {
                        Text("TIME")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "FFD700").opacity(0.7))
                        Text(elapsedFormatted)
                            .font(.system(size: 44, weight: .black, design: .monospaced))
                            .foregroundColor(Color(hex: "FFD700"))
                            .shadow(color: Color(hex: "FFD700").opacity(0.8), radius: 14)
                    }
                    VStack(spacing: 4) {
                        Text("LEFT")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "39FF14").opacity(0.7))
                        Text(String(format: "%.1fs", viewModel.dailyTimeRemaining))
                            .font(.system(size: 44, weight: .black, design: .monospaced))
                            .foregroundColor(Color(hex: "39FF14"))
                            .shadow(color: Color(hex: "39FF14").opacity(0.8), radius: 14)
                    }
                }

                if let attempt = tierCompletionAttempt {
                    Text("attempt \(attempt) of \(dailyStore.maxAttempts)")
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.4))
                }

                HStack(spacing: 16) {
                    Button {
                        let text = dailyStore.shareText(regular: isRegular)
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

                if tierCanPlay {
                    Button { viewModel.restart() } label: {
                        Text("PLAY AGAIN  ·  \(tierAttemptsRemaining) left")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "FFD700").opacity(0.8))
                    }
                }
            } else {
                Text("GAME OVER")
                    .font(.system(size: 36, weight: .black, design: .monospaced))
                    .foregroundColor(Color(hex: "FF073A"))
                    .shadow(color: Color(hex: "FF073A").opacity(0.9), radius: 16)

                if tierAttemptsRemaining > 0 {
                    Text("\(tierAttemptsRemaining) attempt\(tierAttemptsRemaining == 1 ? "" : "s") remaining")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: "FFD700").opacity(0.8))

                    HStack(spacing: 16) {
                        Button { dismiss() } label: {
                            Text("HOME")
                                .font(.system(size: 14, weight: .bold, design: .monospaced))
                                .foregroundColor(Color(hex: "FF073A"))
                                .padding(.horizontal, 24)
                                .padding(.vertical, 13)
                                .background(
                                    Capsule()
                                        .fill(Color(hex: "FF073A").opacity(0.12))
                                        .overlay(Capsule().stroke(Color(hex: "FF073A").opacity(0.4), lineWidth: 1.5))
                                )
                        }
                        Button { viewModel.restart() } label: {
                            Text("TRY AGAIN")
                                .font(.system(size: 16, weight: .bold, design: .monospaced))
                                .foregroundColor(Color(hex: "0A0E1A"))
                                .padding(.horizontal, 28)
                                .padding(.vertical, 13)
                                .background(
                                    Capsule()
                                        .fill(Color(hex: "FFD700"))
                                        .shadow(color: Color(hex: "FFD700").opacity(0.8), radius: 10)
                                )
                        }
                    }
                } else {
                    Text("OUT OF ATTEMPTS")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: "FF073A").opacity(0.6))

                    Text("Come back tomorrow for a new board")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.35))
                        .multilineTextAlignment(.center)

                    Button { dismiss() } label: {
                        Text("HOME")
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "0A0E1A"))
                            .padding(.horizontal, 40)
                            .padding(.vertical, 13)
                            .background(
                                Capsule()
                                    .fill(Color(hex: "FF073A"))
                                    .shadow(color: Color(hex: "FF073A").opacity(0.8), radius: 10)
                            )
                    }
                }
            }
        }
        .padding(40)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(hex: "0D1117").opacity(0.95))
                .overlay(RoundedRectangle(cornerRadius: 20)
                    .stroke(viewModel.isGameWon
                            ? Color(hex: "39FF14").opacity(0.3)
                            : Color(hex: "FF073A").opacity(0.3), lineWidth: 1.5))
        )
    }
}
