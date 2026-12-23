import SwiftUI

struct GameView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var viewModel: GameViewModel
    @ObservedObject private var dailyStore = DailyChallengeStore.shared
    @State private var flashOpacity: Double = 0
    @State private var flashColor: Color = Color(hex: "39FF14")

    init(mode: GameMode = .freePlay) {
        _viewModel = StateObject(wrappedValue: GameViewModel(mode: mode))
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
                BoardView(viewModel: viewModel)
                    .padding(.horizontal, 16)
                    // Hidden while paused so the clock can't be stopped to study the board.
                    .opacity(viewModel.isPaused ? 0 : 1)
                    .accessibilityHidden(viewModel.isPaused || !viewModel.isInProgress)
                bottomBar
            }
            .padding(.bottom, viewModel.mode.isDaily ? 0 : 12)

            flashColor
                .opacity(flashOpacity)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            if viewModel.isGameOver || viewModel.isGameWon {
                endOverlay
            }

            if viewModel.isPaused {
                pauseOverlay
            }

            if viewModel.isPenalized, !viewModel.isPaused {
                penaltyOverlay
                    .allowsHitTesting(false)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }

            if viewModel.showShuffleNotice, !viewModel.isPaused {
                shuffleNotice
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .animation(.spring(duration: 0.2), value: viewModel.isPenalized)
        .animation(.easeInOut(duration: 0.2), value: viewModel.showShuffleNotice)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { viewModel.pause() }
        }
        .onChange(of: viewModel.isPenalized) { _, penalized in
            if penalized { AccessibilityNotification.Announcement("Penalty. No path. 2 second freeze.").post() }
        }
        .onChange(of: viewModel.showShuffleNotice) { _, shown in
            if shown { AccessibilityNotification.Announcement("No moves left. Tiles shuffled.").post() }
        }
        .onChange(of: viewModel.isGameWon) { _, won in
            guard won, !reduceMotion else { return }
            flashColor = Color(hex: "39FF14")
            flashOpacity = 0.45
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                withAnimation(.easeOut(duration: 0.7)) { flashOpacity = 0 }
            }
        }
        .onChange(of: viewModel.isGameOver) { _, over in
            guard over, !reduceMotion else { return }
            flashColor = Color(hex: "FF073A")
            flashOpacity = 0.4
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                withAnimation(.easeOut(duration: 0.5)) { flashOpacity = 0 }
            }
        }
    }

    private func quit() {
        viewModel.quit()
        dismiss()
    }

    // MARK: - Top HUD

    private var topHUD: some View {
        // ZStack so left/center/right don't compete for width
        ZStack {
            // Left: back button
            HStack {
                Button { viewModel.pause() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "pause.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(viewModel.mode == .dailyChallenge ? "CHALLENGE · HARD" :
                             viewModel.mode == .dailyRegular   ? "CHALLENGE · REG"  : "FREE PLAY")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(Color(hex: "00F5FF").opacity(0.8))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Pause")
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
        .padding(.top, 4)
    }

    private func hudPill(value: String, suffix: String, color: Color) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: 3) {
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .monospaced))
                .foregroundColor(color)
                .shadow(color: color.opacity(0.7), radius: 5)
            Text(suffix)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(color.opacity(0.7))
        }
        .accessibilityElement(children: .combine)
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
                        .foregroundColor(Color.white.opacity(0.6))
                    ForEach(1...dailyStore.maxAttempts, id: \.self) { i in
                        Circle()
                            .fill(i <= attemptsUsed ? Color(hex: "FFD700") : Color.white.opacity(0.15))
                            .frame(width: 10, height: 10)
                            .shadow(color: i <= attemptsUsed ? Color(hex: "FFD700").opacity(0.6) : .clear, radius: 4)
                    }
                }
            }
            .padding(.bottom, 12)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Attempt \(attemptsUsed) of \(dailyStore.maxAttempts)")
        }
    }

    // MARK: - End overlay

    private var endOverlay: some View {
        ZStack {
            Color.black.opacity(0.75).ignoresSafeArea()

            Group {
                if viewModel.mode.isDaily {
                    dailyEndCard
                } else {
                    freePlayEndCard
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(12)
        }
        .accessibilityAddTraits(.isModal)
    }

    private var pauseOverlay: some View {
        VStack(spacing: 20) {
            Text("PAUSED")
                .font(.system(size: 32, weight: .black, design: .monospaced))
                .foregroundColor(Color(hex: "00F5FF"))
                .shadow(color: Color(hex: "00F5FF").opacity(0.9), radius: 16)

            if viewModel.mode.isDaily {
                Text("Quitting uses up this attempt")
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundColor(Color.white.opacity(0.65))
            }

            HStack(spacing: 16) {
                Button { quit() } label: {
                    Text("QUIT")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: "00F5FF"))
                        .padding(.horizontal, 24)
                        .padding(.vertical, 13)
                        .background(
                            Capsule()
                                .fill(Color(hex: "00F5FF").opacity(0.12))
                                .overlay(Capsule().stroke(Color(hex: "00F5FF").opacity(0.4), lineWidth: 1.5))
                        )
                }
                Button { viewModel.resume() } label: {
                    Text("RESUME")
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: "0A0E1A"))
                        .padding(.horizontal, 32)
                        .padding(.vertical, 13)
                        .background(
                            Capsule()
                                .fill(Color(hex: "00F5FF"))
                                .shadow(color: Color(hex: "00F5FF").opacity(0.8), radius: 10)
                        )
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: "0A0E1A").opacity(0.85).ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
    }

    private var shuffleNotice: some View {
        Text("NO MOVES — SHUFFLED")
            .font(.system(size: 14, weight: .black, design: .monospaced))
            .foregroundColor(Color(hex: "FFD700"))
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background(
                Capsule()
                    .fill(Color(hex: "0D1117").opacity(0.96))
                    .overlay(Capsule().stroke(Color(hex: "FFD700").opacity(0.55), lineWidth: 1.5))
            )
    }

    private var penaltyOverlay: some View {
        VStack(spacing: 6) {
            Text("PENALTY")
                .font(.system(size: 30, weight: .black, design: .monospaced))
                .foregroundColor(Color(hex: "FF073A"))
                .shadow(color: Color(hex: "FF073A").opacity(0.9), radius: 12)
            Text("NO PATH  —  2s FREEZE")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(Color(hex: "FF073A").opacity(0.9))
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
        .padding(.horizontal, 40)
        .padding(.vertical, 28)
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
                        .foregroundColor(Color.white.opacity(0.65))
                }

                HStack(spacing: 16) {
                    ShareLink(item: dailyStore.shareText(regular: isRegular)) {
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

                Text(viewModel.gameOverReason)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundColor(Color.white.opacity(0.7))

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
                        .foregroundColor(Color(hex: "FF073A"))

                    Text("Come back tomorrow for a new board")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.65))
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
        .padding(.horizontal, 40)
        .padding(.vertical, 28)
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
