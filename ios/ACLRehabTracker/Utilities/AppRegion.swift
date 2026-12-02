import Foundation
import Combine
import StoreKit

/// Which App Store the app comes from (the storefront), not the phone's language or region
/// setting. In the China mainland store the app uses no AI service at all: Whole-body mode, which
/// measures on the phone, is the only measuring method there.
@MainActor
final class AppRegion: ObservableObject {
    static let shared = AppRegion()

    /// True when the App Store account's storefront is China mainland.
    @Published private(set) var isChinaStorefront: Bool

    private static let chinaCode = "CHN"
    /// The last storefront seen, so the next launch is right from its first frame.
    private static let cacheKey = "storefrontCountryCode"

    private var hasResolved = false
    private var resolveTask: Task<Void, Never>?
    private var updatesTask: Task<Void, Never>?

    private init() {
        if let forced = Self.debugOverride {
            isChinaStorefront = forced == Self.chinaCode
            hasResolved = true
            return
        }
        isChinaStorefront = UserDefaults.standard.string(forKey: Self.cacheKey) == Self.chinaCode
        resolveTask = Task { [weak self] in
            // No answer (no App Store account, or the lookup fails) leaves the last known
            // storefront in place; with none known, that is "not China".
            let code = await Storefront.current?.countryCode
            self?.apply(code)
            self?.hasResolved = true
        }
        updatesTask = Task { [weak self] in
            for await storefront in Storefront.updates {
                self?.apply(storefront.countryCode)
            }
        }
    }

    private func apply(_ code: String?) {
        guard let code else { return }
        UserDefaults.standard.set(code, forKey: Self.cacheKey)
        let isChina = code == Self.chinaCode
        if isChina != isChinaStorefront { isChinaStorefront = isChina }
    }

    /// The one question the networking layer asks before any AI request. Waits (briefly) for the
    /// first storefront lookup of this launch, so a request can never slip out ahead of it.
    static func aiRequestsAllowed() async -> Bool {
        let region = shared
        if !region.hasResolved, let resolve = region.resolveTask {
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await resolve.value }
                group.addTask { try? await Task.sleep(for: .seconds(3)) }
                await group.next()
                group.cancelAll()
            }
        }
        return !region.isChinaStorefront
    }

    /// The storefront once this launch's first lookup has answered (or after a short wait).
    static func resolvedIsChinaStorefront() async -> Bool {
        await !aiRequestsAllowed()
    }

    /// UI tests and screenshots: `-testStorefront CHN` (or `USA`) stands in for the App Store's answer.
    private static var debugOverride: String? {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "testStorefront")
        #else
        return nil
        #endif
    }
}
