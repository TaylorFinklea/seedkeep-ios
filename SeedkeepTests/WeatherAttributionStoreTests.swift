import Foundation
import Synchronization
import Testing
@testable import Seedkeep

// The Apple Weather credit's store. Every test injects its loader, so none reaches WeatherKit.

@MainActor
@Suite("WeatherAttributionStore")
struct WeatherAttributionStoreTests {
    /// A 1×1 PNG, standing in for Apple's mark.
    private nonisolated static let png = Data(base64Encoded:
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=")!

    private nonisolated static let assets = WeatherAttributionAssets(
        lightMark: png, darkMark: png,
        legalPageURL: URL(string: "https://developer.apple.com/weatherkit/data-source-attribution/")!)

    private func temporaryCacheURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("WeatherAttributionStoreTests-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("attribution.json")
    }

    @Test("two refreshes while one load runs make a single load")
    func coalescesLoads() async {
        let calls = Mutex(0)
        let store = WeatherAttributionStore(
            loader: {
                calls.withLock { $0 += 1 }
                try await Task.sleep(for: .milliseconds(50))
                return Self.assets
            },
            cacheURL: nil, networkAllowed: true)

        store.refreshIfNeeded()
        store.refreshIfNeeded()
        await store.waitForRefresh()
        store.refreshIfNeeded()  // Already loaded this launch.
        await store.waitForRefresh()

        #expect(calls.withLock { $0 } == 1)
        #expect(store.assets == Self.assets)
    }

    @Test("a loaded mark is saved and read back by the next launch's store")
    func diskCacheRoundTrip() async throws {
        let cacheURL = temporaryCacheURL()
        defer { try? FileManager.default.removeItem(at: cacheURL.deletingLastPathComponent()) }
        let first = WeatherAttributionStore(loader: { Self.assets }, cacheURL: cacheURL, networkAllowed: true)
        first.refreshIfNeeded()
        await first.waitForRefresh()

        let offline = WeatherAttributionStore(
            loader: { throw URLError(.notConnectedToInternet) }, cacheURL: cacheURL, networkAllowed: false)

        #expect(offline.assets == Self.assets)
    }

    @Test("a cache file that isn't a valid mark is ignored")
    func corruptCacheIgnored() throws {
        let cacheURL = temporaryCacheURL()
        defer { try? FileManager.default.removeItem(at: cacheURL.deletingLastPathComponent()) }
        var broken = Self.assets
        broken.darkMark = Data("not an image".utf8)
        try FileManager.default.createDirectory(
            at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(broken).write(to: cacheURL)

        let store = WeatherAttributionStore(loader: { Self.assets }, cacheURL: cacheURL, networkAllowed: false)

        #expect(store.assets == nil)
    }

    @Test("a failed load keeps the mark read from the cache, and leaves the cache file alone")
    func failureKeepsCachedMark() async throws {
        let cacheURL = temporaryCacheURL()
        defer { try? FileManager.default.removeItem(at: cacheURL.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(
            at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let saved = try JSONEncoder().encode(Self.assets)
        try saved.write(to: cacheURL)

        let calls = Mutex(0)
        let store = WeatherAttributionStore(
            loader: {
                calls.withLock { $0 += 1 }
                throw URLError(.notConnectedToInternet)
            },
            cacheURL: cacheURL, networkAllowed: true)
        store.refreshIfNeeded()
        await store.waitForRefresh()

        #expect(calls.withLock { $0 } == 1)  // A cached mark still gets a fresh load, which failed here.
        #expect(store.assets == Self.assets)
        #expect(try Data(contentsOf: cacheURL) == saved)
    }

    @Test("with nothing cached, a failed load waits the retry interval, then recovers")
    func failureThenRecovery() async {
        let clock = Mutex(Date(timeIntervalSince1970: 1_000))
        let online = Mutex(false)
        let calls = Mutex(0)
        let store = WeatherAttributionStore(
            loader: {
                calls.withLock { $0 += 1 }
                guard online.withLock({ $0 }) else { throw URLError(.notConnectedToInternet) }
                return Self.assets
            },
            cacheURL: nil, networkAllowed: true, now: { clock.withLock { $0 } })

        store.refreshIfNeeded()
        await store.waitForRefresh()
        #expect(store.assets == nil)

        online.withLock { $0 = true }
        store.refreshIfNeeded()  // Too soon after the failure.
        await store.waitForRefresh()
        #expect(calls.withLock { $0 } == 1)

        clock.withLock { $0 += WeatherAttributionStore.retryInterval }
        store.refreshIfNeeded()
        await store.waitForRefresh()
        #expect(calls.withLock { $0 } == 2)
        #expect(store.assets == Self.assets)
    }

    @Test("with the network off the store never loads")
    func networkOffNeverLoads() async {
        let calls = Mutex(0)
        let store = WeatherAttributionStore(
            loader: { calls.withLock { $0 += 1 }; return Self.assets }, cacheURL: nil, networkAllowed: false)

        store.refreshIfNeeded()
        await store.waitForRefresh()

        #expect(calls.withLock { $0 } == 0)
        #expect(store.assets == nil)
    }

    @Test("the app's store makes no request and reads no cache under unit tests")
    func sharedStoreIsOfflineInTests() async {
        let store = WeatherAttributionStore.shared
        store.refreshIfNeeded()
        await store.waitForRefresh()
        #expect(store.assets == nil)
    }

    #if DEBUG
    @Test("the canned sample-garden forecast needs both launch arguments")
    func cannedForecastArgument() {
        let both = [FixtureMode.launchArgument, FixtureMode.forecastArgument]
        #expect(FixtureMode.usesCannedForecast(arguments: both, isRunningUnitTests: false))
        #expect(!FixtureMode.usesCannedForecast(arguments: [FixtureMode.forecastArgument], isRunningUnitTests: false))
        #expect(!FixtureMode.usesCannedForecast(arguments: [FixtureMode.launchArgument], isRunningUnitTests: false))
        #expect(!FixtureMode.usesCannedForecast(arguments: both, isRunningUnitTests: true))
        #expect(FixtureMode.cannedForecast(from: Date()).count == 10)
    }
    #endif
}
