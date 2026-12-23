import Combine
import SwiftUI

private struct GameSession: Identifiable {
    let id = UUID()
    let mode: GameMode
}

struct HomeView: View {
    @StateObject private var dailyStore = DailyChallengeStore.shared
    @StateObject private var purchases = PurchaseManager.shared
    @StateObject private var stats = StatsStore.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var activeSession: GameSession? = nil
    @State private var showPaywall = false
    @State private var startFreePlayAfterPaywall = false
    @State private var showTutorial = false
    @State private var showStreak = false
    @AppStorage("hasSeenTutorial") private var hasSeenTutorial = false

    var body: some View {
        ZStack {
            Color(hex: "0A0E1A").ignoresSafeArea()

            GeometryReader { geo in
                Canvas { context, size in
                    let gridColor = Color(hex: "00F5FF").opacity(0.04)
                    let spacing: CGFloat = 40
                    var x: CGFloat = 0
                    while x <= size.width {
                        var p = Path()
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: size.height))
                        context.stroke(p, with: .color(gridColor), lineWidth: 1)
                        x += spacing
                    }
                    var y: CGFloat = 0
                    while y <= size.height {
                        var p = Path()
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: size.width, y: y))
                        context.stroke(p, with: .color(gridColor), lineWidth: 1)
                        y += spacing
                    }
                }
            }
            .ignoresSafeArea()

            GeometryReader { geo in
                let isTall = geo.size.height > geo.size.width
                let layout = isTall
                    ? AnyLayout(VStackLayout(spacing: 48))
                    : AnyLayout(HStackLayout(spacing: 32))
                layout {
                    titleColumn
                        .frame(maxWidth: isTall ? 480 : .infinity, alignment: .leading)
                    modeButtons
                        .frame(maxWidth: 480)
                }
                .padding(.horizontal, 32)
                .frame(maxWidth: 1000)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .overlay(alignment: .topLeading) {
            Button { showTutorial = true } label: {
                Image(systemName: "questionmark.circle")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundColor(Color(hex: "00F5FF").opacity(0.7))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("How to play")
            .padding(.leading, 20)
            .padding(.top, 8)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshDay() }
        }
        .onChange(of: activeSession?.id) { refreshDay() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
            refreshDay()
        }
        .fullScreenCover(item: $activeSession) { session in
            GameView(mode: session.mode)
        }
        .fullScreenCover(isPresented: $showTutorial) {
            TutorialView()
        }
        .fullScreenCover(isPresented: $showStreak) {
            StreakView()
        }
        .sheet(isPresented: $showPaywall, onDismiss: {
            guard startFreePlayAfterPaywall else { return }
            startFreePlayAfterPaywall = false
            activeSession = GameSession(mode: .freePlay)
        }) {
            PaywallView {
                startFreePlayAfterPaywall = true
                showPaywall = false
            }
        }
        .fullScreenCover(isPresented: Binding(
            get: { !hasSeenTutorial },
            set: { hasSeenTutorial = !$0 }
        )) {
            TutorialView()
        }
    }

    // A game in progress keeps the day it started on, even past midnight.
    private func refreshDay() {
        if activeSession == nil { dailyStore.refreshIfNewDay() }
    }

    private var titleColumn: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("PUZZLE")
                .foregroundColor(Color(hex: "00F5FF"))
                .shadow(color: Color(hex: "00F5FF").opacity(0.7), radius: 20)
            Text("TAP")
                .foregroundColor(Color(hex: "BF5FFF"))
                .shadow(color: Color(hex: "BF5FFF").opacity(0.7), radius: 20)
            statsStrip
                .padding(.top, 20)
        }
        .font(.system(size: 56, weight: .black, design: .monospaced))
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private var modeButtons: some View {
        VStack(spacing: 14) {
            dailyRegularButton
            dailyChallengeButton
            freePLayButton
        }
    }

    // MARK: - Stats strip

    private var statsStrip: some View {
        HStack(alignment: .top, spacing: 20) {
            statCell(value: "\(stats.totalPlayed)", label: "PLAYED")
            statCell(value: "\(stats.totalWins)", label: "WINS")
            if let best = stats.overallBestTime {
                let t = Int(best)
                statCell(value: String(format: "%d:%02d", t / 60, t % 60), label: "BEST")
            }
            Button { showStreak = true } label: {
                streakCell
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Streak, \(bestCurrentStreak) days")
        }
    }

    private var bestCurrentStreak: Int {
        max(dailyStore.currentStreak, dailyStore.regularCurrentStreak)
    }

    private var streakCell: some View {
        VStack(spacing: 2) {
            Text("\(bestCurrentStreak)")
                .font(.system(size: 18, weight: .black, design: .monospaced))
                .foregroundColor(streakCellColor)
                .shadow(color: streakCellColor.opacity(0.6), radius: 4)
            HStack(spacing: 3) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 8, weight: .bold))
                Text("STREAK")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(2)
            }
            .foregroundColor(Color.white.opacity(0.6))
        }
    }

    private var streakCellColor: Color {
        let s = bestCurrentStreak
        if s == 0 { return Color.white.opacity(0.55) }
        if s < 3  { return Color(hex: "FFD700").opacity(0.7) }
        if s < 7  { return Color(hex: "FF6B35").opacity(0.7) }
        return Color(hex: "FF073A").opacity(0.7)
    }

    private func statCell(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 18, weight: .black, design: .monospaced))
                .foregroundColor(Color(hex: "00F5FF").opacity(0.7))
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(Color.white.opacity(0.6))
                .tracking(2)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Daily Regular button

    @ViewBuilder
    private var dailyRegularButton: some View {
        if dailyStore.regularIsCompleted && dailyStore.canPlayRegular {
            VStack(spacing: 10) {
                regularCompletedBadge
                Button { activeSession = GameSession(mode: .dailyRegular) } label: {
                    Text("PLAY AGAIN  ·  \(dailyStore.regularAttemptsRemaining) left")
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                }
                .buttonStyle(CyberpunkButtonStyle(accentHex: "00F5FF"))
            }
        } else if dailyStore.regularIsCompleted {
            regularCompletedBadge
        } else if !dailyStore.canPlayRegular {
            noAttemptsView(accent: "00F5FF")
        } else {
            Button { activeSession = GameSession(mode: .dailyRegular) } label: {
                VStack(spacing: 5) {
                    HStack(spacing: 7) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 13, weight: .black))
                        Text("DAILY CHALLENGE · REGULAR")
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    Text("\(dailyStore.regularAttemptsRemaining)/\(dailyStore.maxAttempts) attempts left")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .opacity(0.8)
                }
            }
            .buttonStyle(CyberpunkButtonStyle(accentHex: "00F5FF"))
        }
    }

    private var regularCompletedBadge: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 16))
                .foregroundColor(Color(hex: "00F5FF"))
                .shadow(color: Color(hex: "00F5FF").opacity(0.8), radius: 8)
            VStack(alignment: .leading, spacing: 3) {
                Text("REGULAR · COMPLETE")
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                    .foregroundColor(Color(hex: "00F5FF"))
                if let time = dailyStore.regularCompletionTimeSeconds,
                   let attempt = dailyStore.regularCompletionAttempt {
                    let mins = Int(time) / 60
                    let secs = Int(time) % 60
                    Text(String(format: "%d:%02d  ·  attempt %d/%d", mins, secs, attempt, dailyStore.maxAttempts))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(Color(hex: "00F5FF").opacity(0.55))
                }
            }
            Spacer()
            shareIconButton(regular: true, accentHex: "00F5FF")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(hex: "0D1117"))
                .overlay(RoundedRectangle(cornerRadius: 10)
                    .stroke(Color(hex: "00F5FF").opacity(0.4), lineWidth: 1.5))
        )
    }

    // MARK: - Daily Challenge button (hard)

    @ViewBuilder
    private var dailyChallengeButton: some View {
        if dailyStore.isCompleted && dailyStore.canPlay {
            VStack(spacing: 10) {
                completedBadge
                Button { activeSession = GameSession(mode: .dailyChallenge) } label: {
                    Text("PLAY AGAIN  ·  \(dailyStore.attemptsRemaining) left")
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                }
                .buttonStyle(CyberpunkButtonStyle(accentHex: "FFD700"))
            }
        } else if dailyStore.isCompleted {
            completedBadge
        } else if !dailyStore.canPlay {
            noAttemptsView()
        } else {
            Button { activeSession = GameSession(mode: .dailyChallenge) } label: {
                VStack(spacing: 5) {
                    HStack(spacing: 7) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 13, weight: .black))
                        Text("DAILY CHALLENGE · HARD")
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    Text("\(dailyStore.attemptsRemaining)/\(dailyStore.maxAttempts) attempts left")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .opacity(0.8)
                }
            }
            .buttonStyle(CyberpunkButtonStyle(accentHex: "FFD700"))
        }
    }

    private var completedBadge: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 16))
                .foregroundColor(Color(hex: "39FF14"))
                .shadow(color: Color(hex: "39FF14").opacity(0.8), radius: 8)
            VStack(alignment: .leading, spacing: 3) {
                Text("HARD · COMPLETE")
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                    .foregroundColor(Color(hex: "39FF14"))
                if let time = dailyStore.completionTimeSeconds,
                   let attempt = dailyStore.completionAttempt {
                    let mins = Int(time) / 60
                    let secs = Int(time) % 60
                    Text(String(format: "%d:%02d  ·  attempt %d/%d", mins, secs, attempt, dailyStore.maxAttempts))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(Color(hex: "39FF14").opacity(0.55))
                }
            }
            Spacer()
            shareIconButton(regular: false, accentHex: "39FF14")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(hex: "0D1117"))
                .overlay(RoundedRectangle(cornerRadius: 10)
                    .stroke(Color(hex: "39FF14").opacity(0.4), lineWidth: 1.5))
        )
    }

    private func shareIconButton(regular: Bool, accentHex: String) -> some View {
        ShareLink(item: dailyStore.shareText(regular: regular)) {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Color(hex: accentHex).opacity(0.7))
                .padding(8)
                .background(Circle().fill(Color(hex: accentHex).opacity(0.12)))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Share result")
    }

    private func noAttemptsView(accent: String = "FF073A") -> some View {
        HStack(spacing: 10) {
            Image(systemName: "bolt.slash.fill")
                .foregroundColor(Color(hex: accent).opacity(0.7))
            Text("NO ATTEMPTS LEFT · COME BACK TOMORROW")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(Color(hex: accent).opacity(0.7))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(hex: "0D1117"))
                .overlay(RoundedRectangle(cornerRadius: 10)
                    .stroke(Color(hex: accent).opacity(0.25), lineWidth: 1.5))
        )
    }

    // MARK: - Free Play button

    private var freePLayButton: some View {
        Button {
            if purchases.isUnlocked {
                activeSession = GameSession(mode: .freePlay)
            } else {
                showPaywall = true
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "shuffle")
                    .font(.system(size: 13, weight: .bold))
                Text("FREE PLAY")
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                if !purchases.isUnlocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 11, weight: .bold))
                        .opacity(0.8)
                }
            }
        }
        .buttonStyle(CyberpunkButtonStyle(accentHex: "00F5FF"))
        .accessibilityLabel(purchases.isUnlocked ? "Free Play" : "Free Play, locked")
    }
}

// MARK: - Reusable button style

private struct CyberpunkButtonStyle: ButtonStyle {
    let accentHex: String

    func makeBody(configuration: Configuration) -> some View {
        let accent = Color(hex: accentHex)
        configuration.label
            .frame(maxWidth: .infinity)
            .foregroundColor(configuration.isPressed ? Color(hex: "0A0E1A") : accent)
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(configuration.isPressed ? accent : accent.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(accent.opacity(configuration.isPressed ? 1 : 0.5), lineWidth: 1.5)
                    )
                    .shadow(color: accent.opacity(configuration.isPressed ? 0.6 : 0.25), radius: configuration.isPressed ? 12 : 6)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
