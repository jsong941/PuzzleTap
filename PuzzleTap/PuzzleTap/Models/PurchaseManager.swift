import Combine
import StoreKit

enum PurchaseOutcome {
    case unlocked, cancelled, pending
}

struct StoreUnavailableError: LocalizedError {
    var errorDescription: String? { "Couldn't reach the App Store. Check your connection and try again." }
}

@MainActor
final class PurchaseManager: ObservableObject {
    static let shared = PurchaseManager()
    static let freePlayProductID = "com.puzzletap.freeplay"

    @Published private(set) var isUnlocked = false
    @Published private(set) var product: Product? = nil
    @Published private(set) var isPurchasing = false

    private var updateTask: Task<Void, Never>? = nil

    private init() {
        updateTask = Task {
            await listenForTransactionUpdates()
        }
        Task {
            await loadProduct()
            await refreshEntitlement()
        }
    }

    deinit {
        updateTask?.cancel()
    }

    func loadProduct() async {
        guard let products = try? await Product.products(for: [Self.freePlayProductID]) else { return }
        product = products.first
    }

    func purchase() async throws -> PurchaseOutcome {
        guard !isPurchasing else { return .cancelled }
        isPurchasing = true
        defer { isPurchasing = false }

        if product == nil { await loadProduct() }
        guard let product else { throw StoreUnavailableError() }

        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            let transaction = try verification.payloadValue
            await transaction.finish()
            isUnlocked = true
            return .unlocked
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .cancelled
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refreshEntitlement()
    }

    func refreshEntitlement() async {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.freePlayProductID,
               transaction.revocationDate == nil {
                isUnlocked = true
                return
            }
        }
        isUnlocked = false
    }

    private func listenForTransactionUpdates() async {
        for await result in Transaction.updates {
            if case .verified(let transaction) = result {
                if transaction.productID == Self.freePlayProductID,
                   transaction.revocationDate == nil {
                    isUnlocked = true
                } else if transaction.revocationDate != nil {
                    await refreshEntitlement()
                }
                await transaction.finish()
            }
        }
    }
}
