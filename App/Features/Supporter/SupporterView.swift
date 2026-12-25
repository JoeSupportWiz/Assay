import StoreKit
import SwiftUI

/// Optional support, told plainly: nothing is locked, and the price is on the button.
@MainActor struct SupporterView: View {
    @Environment(\.theme) private var t
    @ObservedObject private var store = AssaySupporterStore.shared
    @State private var manage = false

    var body: some View {
        Page("Support Assay", second: !store.checkedEntitlements ? "Checking for past support." : store.isSupporter ? "You support Assay." : "Entirely optional.") {
            status
            if let notice = store.notice { Slab { Notice(notice.kind, notice.title, detail: notice.detail).outcome() } }
            if store.verificationIssue { Slab { Notice(.caution, "Not every purchase counted", detail: "One or more transactions could not be verified and did not grant status.") } }
            Slab("App Store options", note: "Apple shows the final price before purchase. An annual subscription renews until cancelled in your App Store account. Lifetime support does not cancel an existing subscription.") {
                ForEach(store.products, id: \.id) { option($0) }
                if store.busy {
                    WorkingRow("Waiting for the App Store")
                } else if store.loadingProducts, store.products.isEmpty || store.catalogueNotice != nil {
                    WorkingRow("Loading the options")
                } else if let note = store.catalogueNotice {
                    Notice(.info, store.products.isEmpty ? "No options to show" : "Some options are missing", detail: note)
                    RowAction("Ask the App Store again", verb: "Reload") { Task { await store.loadProducts() } }
                }
            }
            Slab {
                RowAction("Purchases from another device", verb: "Restore") { Task { await store.restore() } }.disabled(store.busy)
                Button { manage = true } label: { RowLabel("Manage subscriptions", accessory: .external) }
            }
        }
        .animation(Motion.settle, value: store.notice)
        .manageSubscriptionsSheet(isPresented: $manage)
        .task { await store.start(); await store.loadProducts() }
    }

    /// What is true now. Only a verified transaction turns this into thanks.
    private var status: some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(store.isSupporter ? "Thank you." : "Everything is already open.").typeStyle(.title).foregroundStyle(t.heroInk)
                if store.hasLifetime {
                    Text("Lifetime support · verified").typeStyle(.headline).foregroundStyle(t.heroInk)
                } else if let end = store.annualUntil {
                    Text("Annual support through \(end.formatted(date: .abbreviated, time: .omitted))").typeStyle(.headline).foregroundStyle(t.heroInk)
                }
                Text("Optional support. All device, signing and creative features are available without a purchase.").typeStyle(.sub).foregroundStyle(t.heroInk2)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            FoldMark().fill(t.heroInk).frame(width: 46, height: 66).accessibilityHidden(true)
        }
        .padding(20).accessibilityElement(children: .combine)
        .featureSurface()
    }

    private func option(_ product: Product) -> some View {
        let yearly = product.id == SupporterSKU.yearly.rawValue, active = store.hasLifetime || (yearly && store.hasAnnual)
        let terms = yearly ? "per year · auto-renewing" : "one-time purchase"
        return HStack(spacing: Metrics.gap) {
            RowLabel(product.displayName, detail: active ? (store.hasLifetime ? "You have lifetime support" : "Already active") : terms.prefix(1).uppercased() + terms.dropFirst())
            Button(product.displayPrice) { Task { await store.purchase(product) } }
                .buttonStyle(SmallButtonStyle(tone: .strong)).monospacedDigit()
                .disabled(store.busy || active)
                .accessibilityLabel("Buy \(product.displayName), \(product.displayPrice), \(terms)")
        }
    }
}

private extension SupporterNotice {
    var kind: Notice.Kind {
        switch outcome {
        case .verified: .success
        case .nothingChanged, .waiting: .info
        case .failed: .problem
        }
    }
}
