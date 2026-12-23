import SwiftUI
import StoreKit

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var purchases = PurchaseManager.shared
    @State private var statusMessage: String? = nil
    @State private var isRestoring = false
    var onUnlocked: () -> Void

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                Spacer().frame(height: 48)

                // Header
                VStack(spacing: 10) {
                    Image(systemName: "shuffle.circle.fill")
                        .font(.system(size: 48))
                        .foregroundColor(Color(hex: "00F5FF"))
                        .shadow(color: Color(hex: "00F5FF").opacity(0.7), radius: 20)

                    Text("FREE PLAY")
                        .font(.system(size: 32, weight: .black, design: .monospaced))
                        .foregroundColor(Color(hex: "00F5FF"))
                        .shadow(color: Color(hex: "00F5FF").opacity(0.6), radius: 16)

                    Text("UNLIMITED MODE")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundColor(Color(hex: "00F5FF").opacity(0.7))
                        .tracking(4)
                }

                Spacer().frame(height: 32)

                // Feature list
                VStack(spacing: 14) {
                    featureRow(icon: "infinity", text: "Unlimited replays — no attempt cap")
                    featureRow(icon: "timer.slash", text: "No timer — play at your own pace")
                    featureRow(icon: "bolt.slash", text: "No penalties — experiment freely")
                    featureRow(icon: "square.grid.3x3.fill", text: "All 8 board shapes, randomized")
                }
                .padding(.horizontal, 40)

                Spacer().frame(height: 32)

                // Price + buy
                VStack(spacing: 14) {
                    Button {
                        Task { await doPurchase() }
                    } label: {
                        if purchases.isPurchasing {
                            ProgressView()
                                .tint(Color(hex: "0A0E1A"))
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                        } else {
                            VStack(spacing: 2) {
                                Text("UNLOCK FREE PLAY")
                                    .font(.system(size: 16, weight: .black, design: .monospaced))
                                if let price = purchases.product?.displayPrice {
                                    Text(price)
                                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                                        .opacity(0.7)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                        }
                    }
                    .foregroundColor(Color(hex: "0A0E1A"))
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(hex: "00F5FF"))
                            .shadow(color: Color(hex: "00F5FF").opacity(0.5), radius: 12)
                    )
                    .disabled(purchases.isPurchasing || isRestoring)

                    Button {
                        Task { await doRestore() }
                    } label: {
                        Group {
                            if isRestoring {
                                ProgressView()
                                    .tint(Color(hex: "00F5FF").opacity(0.6))
                            } else {
                                Text("Restore Purchase")
                                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                                    .foregroundColor(Color(hex: "00F5FF").opacity(0.8))
                            }
                        }
                        .frame(minHeight: 44)
                    }
                    .disabled(purchases.isPurchasing || isRestoring)
                }
                .padding(.horizontal, 40)

                if let statusMessage {
                    Text(statusMessage)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(Color(hex: "FFD700"))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                        .padding(.top, 10)
                }

                Spacer().frame(height: 16)

                Text("One-time purchase · No subscription")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))

                Spacer().frame(height: 40)
            }
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .background(Color(hex: "0A0E1A").ignoresSafeArea())
        .overlay(alignment: .topTrailing) {
            CloseButton { dismiss() }
                .padding(12)
        }
        .task {
            if purchases.product == nil { await purchases.loadProduct() }
        }
        .onChange(of: purchases.isUnlocked) { _, unlocked in
            if unlocked { onUnlocked() }
        }
    }

    private func featureRow(icon: String, text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(Color(hex: "00F5FF").opacity(0.7))
                .frame(width: 24)
            Text(text)
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .foregroundColor(.white.opacity(0.75))
            Spacer()
        }
    }

    private func doPurchase() async {
        statusMessage = nil
        do {
            if try await purchases.purchase() == .pending {
                statusMessage = "Purchase is waiting for approval. Free Play unlocks once it's approved."
            }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func doRestore() async {
        statusMessage = nil
        isRestoring = true
        await purchases.restore()
        isRestoring = false
        if !purchases.isUnlocked {
            statusMessage = "No previous purchase found."
        }
    }
}
