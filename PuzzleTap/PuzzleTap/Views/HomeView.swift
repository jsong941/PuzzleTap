import SwiftUI

// Thin wrapper so each tap produces a unique Identifiable, forcing a fresh GameView
private struct GameSession: Identifiable {
    let id = UUID()
    let mode: GameMode
}

struct HomeView: View {
    @StateObject private var dailyStore = DailyChallengeStore.shared
    @State private var activeSession: GameSession? = nil

    var body: some View {
        ZStack {
            Color(hex: "0A0E1A").ignoresSafeArea()

            // Subtle grid lines in background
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

            HStack(spacing: 0) {
                // Left: title block
                VStack(alignment: .leading, spacing: 4) {
                    Spacer()
                    Text("PUZZLE")
                        .font(.system(size: 56, weight: .black, design: .monospaced))
                        .foregroundColor(Color(hex: "00F5FF"))
                        .shadow(color: Color(hex: "00F5FF").opacity(0.7), radius: 20)
                        .onLongPressGesture { dailyStore.resetForTesting() }
                    Text("TAP")
                        .font(.system(size: 56, weight: .black, design: .monospaced))
                        .foregroundColor(Color(hex: "BF5FFF"))
                        .shadow(color: Color(hex: "BF5FFF").opacity(0.7), radius: 20)
                    Text("SHISEN-SHO")
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundColor(Color(hex: "00F5FF").opacity(0.4))
                        .tracking(4)
                        .padding(.top, 4)
                    Spacer()
                }
                .padding(.leading, 48)
                .frame(maxWidth: .infinity, alignment: .leading)

                // Right: mode buttons
                VStack(spacing: 20) {
                    Spacer()
                    dailyChallengeButton
                    freePLayButton
                    Spacer()
                }
                .padding(.trailing, 48)
                .frame(maxWidth: .infinity)
            }
        }
        .fullScreenCover(item: $activeSession) { session in
            GameView(mode: session.mode)
        }
    }

    // MARK: - Daily Challenge button

    @ViewBuilder
    private var dailyChallengeButton: some View {
        if dailyStore.isCompleted {
            // Already completed today
            VStack(spacing: 10) {
                completedBadge
                shareButton
            }
        } else if !dailyStore.canPlay {
            // No attempts left, not completed
            noAttemptsView
        } else {
            // Can play
            Button { activeSession = GameSession(mode: .dailyChallenge) } label: {
                dailyChallengeLabel
            }
            .buttonStyle(CyberpunkButtonStyle(accentHex: "FFD700"))
        }
    }

    private var dailyChallengeLabel: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 16, weight: .black))
                Text("DAILY CHALLENGE")
                    .font(.system(size: 16, weight: .black, design: .monospaced))
            }
            HStack(spacing: 6) {
                Text("DAY #\(dailyStore.dayNumber)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .opacity(0.7)
                Text("·")
                    .opacity(0.4)
                Text("\(dailyStore.attemptsRemaining)/\(dailyStore.maxAttempts) attempts left")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .opacity(0.7)
            }
        }
    }

    private var completedBadge: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 18))
                .foregroundColor(Color(hex: "39FF14"))
                .shadow(color: Color(hex: "39FF14").opacity(0.8), radius: 8)
            VStack(alignment: .leading, spacing: 3) {
                Text("DAY #\(dailyStore.dayNumber) COMPLETE")
                    .font(.system(size: 14, weight: .black, design: .monospaced))
                    .foregroundColor(Color(hex: "39FF14"))
                if let time = dailyStore.completionTimeSeconds,
                   let attempt = dailyStore.completionAttempt {
                    let mins = Int(time) / 60
                    let secs = Int(time) % 60
                    Text(String(format: "%d:%02d  ·  attempt %d/%d",
                                mins, secs, attempt, dailyStore.maxAttempts))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(Color(hex: "39FF14").opacity(0.6))
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(hex: "0D1117"))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color(hex: "39FF14").opacity(0.4), lineWidth: 1.5)
                )
        )
    }

    private var shareButton: some View {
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
                Text("SHARE RESULT")
            }
            .font(.system(size: 13, weight: .bold, design: .monospaced))
            .foregroundColor(Color(hex: "39FF14"))
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(hex: "39FF14").opacity(0.12))
                    .overlay(RoundedRectangle(cornerRadius: 8)
                        .stroke(Color(hex: "39FF14").opacity(0.35), lineWidth: 1))
            )
        }
    }

    private var noAttemptsView: some View {
        HStack(spacing: 10) {
            Image(systemName: "bolt.slash.fill")
                .foregroundColor(Color(hex: "FF073A").opacity(0.7))
            Text("NO ATTEMPTS LEFT · COME BACK TOMORROW")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(Color(hex: "FF073A").opacity(0.7))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(hex: "0D1117"))
                .overlay(RoundedRectangle(cornerRadius: 10)
                    .stroke(Color(hex: "FF073A").opacity(0.25), lineWidth: 1.5))
        )
    }

    // MARK: - Free Play button

    private var freePLayButton: some View {
        Button { activeSession = GameSession(mode: .freePlay) } label: {
            HStack(spacing: 8) {
                Image(systemName: "shuffle")
                    .font(.system(size: 14, weight: .bold))
                Text("FREE PLAY")
                    .font(.system(size: 16, weight: .black, design: .monospaced))
            }
        }
        .buttonStyle(CyberpunkButtonStyle(accentHex: "00F5FF"))
    }
}

// MARK: - Reusable button style

private struct CyberpunkButtonStyle: ButtonStyle {
    let accentHex: String

    func makeBody(configuration: Configuration) -> some View {
        let accent = Color(hex: accentHex)
        configuration.label
            .foregroundColor(configuration.isPressed ? Color(hex: "0A0E1A") : accent)
            .padding(.horizontal, 32)
            .padding(.vertical, 16)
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
