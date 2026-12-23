import SwiftUI

struct StreakView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = DailyChallengeStore.shared

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: "0A0E1A").ignoresSafeArea())
        .overlay(alignment: .topTrailing) {
            CloseButton { dismiss() }
                .padding(12)
        }
    }

    private var content: some View {
        VStack(spacing: 24) {
            Text("DAY STREAK")
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundColor(Color.white.opacity(0.7))
                .tracking(4)

            HStack(spacing: 16) {
                tierCard("REGULAR", current: store.regularCurrentStreak, best: store.regularLongestStreak)
                tierCard("HARD", current: store.currentStreak, best: store.longestStreak)
            }

            VStack(spacing: 10) {
                ruleRow(icon: "checkmark.circle", text: "Clear the board to extend your streak")
                ruleRow(icon: "xmark.circle", text: "Using all 3 attempts without clearing resets it")
                ruleRow(icon: "moon.zzz", text: "Missing a day also resets it")
            }
        }
        .frame(maxWidth: 460)
        .padding(24)
    }

    private func tierCard(_ title: String, current: Int, best: Int) -> some View {
        let color = streakColor(current)
        return VStack(spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(Color.white.opacity(0.7))
                .tracking(2)
            HStack(spacing: 10) {
                Image(systemName: current > 0 ? "flame.fill" : "flame")
                    .font(.system(size: 30))
                    .shadow(color: color.opacity(0.8), radius: 10)
                Text("\(current)")
                    .font(.system(size: 52, weight: .black, design: .monospaced))
            }
            .foregroundColor(color)
            Text("BEST \(best)")
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundColor(Color(hex: "FFD700").opacity(0.8))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .padding(.vertical, 16)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(hex: "FFD700").opacity(0.06))
                .overlay(RoundedRectangle(cornerRadius: 14)
                    .stroke(Color(hex: "FFD700").opacity(0.2), lineWidth: 1))
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) streak: \(current) days, best \(best)")
    }

    private func streakColor(_ streak: Int) -> Color {
        if streak == 0 { return Color.white.opacity(0.5) }
        if streak < 3  { return Color(hex: "FFD700") }
        if streak < 7  { return Color(hex: "FF6B35") }
        return Color(hex: "FF073A")
    }

    private func ruleRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .frame(width: 20)
            Text(text)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .foregroundColor(Color.white.opacity(0.65))
    }
}
