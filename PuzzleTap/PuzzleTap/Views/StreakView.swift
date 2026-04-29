import SwiftUI

struct StreakView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = DailyChallengeStore.shared

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color(hex: "0A0E1A").ignoresSafeArea()

            VStack(spacing: 16) {
                let flameSymbol = store.currentStreak > 0 ? "flame.fill" : "flame"
                Image(systemName: flameSymbol)
                    .font(.system(size: 40))
                    .foregroundColor(streakColor)
                    .background(
                        Image(systemName: flameSymbol)
                            .font(.system(size: 40))
                            .foregroundColor(streakColor)
                            .blur(radius: 12)
                            .opacity(0.8)
                    )
                    .padding(16)

                Text("\(store.currentStreak)")
                    .font(.system(size: 64, weight: .black, design: .monospaced))
                    .foregroundColor(streakColor)

                Text("DAY STREAK")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(Color.white.opacity(0.4))
                    .tracking(4)

                VStack(spacing: 4) {
                    Text("\(store.longestStreak)")
                        .font(.system(size: 26, weight: .black, design: .monospaced))
                        .foregroundColor(Color(hex: "FFD700").opacity(0.8))
                    Text("BEST STREAK")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.25))
                        .tracking(3)
                }
                .padding(.horizontal, 40)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color(hex: "FFD700").opacity(0.06))
                        .overlay(RoundedRectangle(cornerRadius: 14)
                            .stroke(Color(hex: "FFD700").opacity(0.15), lineWidth: 1))
                )

                VStack(spacing: 10) {
                    ruleRow(icon: "checkmark.circle", text: "Clear the board to extend your streak")
                    ruleRow(icon: "xmark.circle", text: "Using all 3 attempts without clearing resets it")
                    ruleRow(icon: "moon.zzz", text: "Missing a day also resets it")
                }
                .padding(.horizontal, 40)
            }
            .padding(.top, 80)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity, alignment: .center)

            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color.white.opacity(0.6))
                    .padding(10)
                    .background(Circle().fill(Color.white.opacity(0.1)))
            }
            .padding(.top, 72)
            .padding(.trailing, 24)
        }
    }

    private var streakColor: Color {
        if store.currentStreak == 0 { return Color.white.opacity(0.25) }
        if store.currentStreak < 3  { return Color(hex: "FFD700") }
        if store.currentStreak < 7  { return Color(hex: "FF6B35") }
        return Color(hex: "FF073A")
    }

    private func ruleRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundColor(Color.white.opacity(0.2))
                .frame(width: 20)
            Text(text)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundColor(Color.white.opacity(0.3))
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
    }
}
