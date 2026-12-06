import Foundation
import StoreKit

/// 買い切りの Pro。全音・3音ミックス・広告なしをひらく。
@MainActor
final class ProStore: ObservableObject {
    static let productID = "com.shodai4.nenneoto.pro"

    @Published private(set) var product: Product?
    @Published private(set) var hasPurchased = false
    @Published private(set) var isLoading = false
    @Published var message: String?

    private var updatesTask: Task<Void, Never>?

    var isPro: Bool { hasPurchased }

    var priceText: String? {
        product?.displayPrice
    }

    // MARK: - 起動

    func start() async {
        if updatesTask == nil {
            updatesTask = Task { [weak self] in
                await self?.observeTransactions()
            }
        }
        await refreshEntitlement()
        if product == nil { await loadProduct() }
    }

    // MARK: - 読み込み・購入・復元

    func loadProduct() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let products = try await Product.products(for: [Self.productID])
            product = products.first
        } catch {
            message = "通信の状態をご確認ください。"
        }
    }

    func purchase() async {
        if product == nil { await loadProduct() }
        guard let product else {
            message = "いまは購入できません。"
            return
        }

        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try verified(verification)
                await transaction.finish()
                hasPurchased = true
                message = nil
            case .pending:
                message = "承認を待っています。"
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = "購入を完了できませんでした。"
        }
    }

    func restore() async {
        isLoading = true
        defer { isLoading = false }
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            message = hasPurchased ? nil : "購入は見つかりませんでした。"
        } catch {
            message = "復元できませんでした。"
        }
    }

    func refreshEntitlement() async {
        #if DEBUG
        // CI の画面確認用（--smoke-pro）。Debug ビルドだけの入口。
        if ProcessInfo.processInfo.arguments.contains("--smoke-pro") {
            hasPurchased = true
            return
        }
        #endif
        var owned = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if transaction.productID == Self.productID, transaction.revocationDate == nil {
                owned = true
            }
        }
        hasPurchased = owned
    }

    // MARK: - 裏側

    private func observeTransactions() async {
        for await result in Transaction.updates {
            guard case .verified(let transaction) = result else { continue }
            if transaction.productID == Self.productID {
                hasPurchased = transaction.revocationDate == nil
            }
            await transaction.finish()
        }
    }

    private func verified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw PurchaseError.unverified
        case .verified(let safe):
            return safe
        }
    }

    enum PurchaseError: Error {
        case unverified
    }
}
