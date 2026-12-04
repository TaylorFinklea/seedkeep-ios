import Foundation
import ImageIO
import Observation
import WeatherKit

/// What a screen needs to credit Apple Weather: Apple's combined "Apple Weather" mark for light and dark
/// appearance (PNG bytes) and the legal page listing the other data sources.
struct WeatherAttributionAssets: Codable, Equatable, Sendable {
    var lightMark: Data
    var darkMark: Data
    var legalPageURL: URL
}

/// Loads Apple's WeatherKit attribution and keeps it, so every screen that shows forecast-derived guidance
/// can show the official mark and the legal link (Apple's WeatherKit attribution requirements; App Review
/// guideline 5.2.5).
///
/// One load runs at a time, owned by the store, so a view that disappears can't cancel it. A load that
/// succeeds is kept for the rest of the launch and saved to a cache file, which the next launch reads, so
/// the official mark still shows offline. A load that fails keeps what the store already had and may be
/// retried after `retryInterval`.
@MainActor
@Observable
final class WeatherAttributionStore {
    typealias Loader = @Sendable () async throws -> WeatherAttributionAssets

    /// The app's store. No network and no cache file in unit tests or in sample-garden mode, unless the
    /// sample garden was launched with `-SeedkeepFixtureForecast`.
    static let shared: WeatherAttributionStore = {
        let sampleGarden = DevicePreferences.isSampleGarden
        #if DEBUG
        let cannedForecast = FixtureMode.usesCannedForecast
        #else
        let cannedForecast = false
        #endif
        let networkAllowed = !FeatureFlags.isRunningUnitTests && (!sampleGarden || cannedForecast)
        let cacheURL = sampleGarden || FeatureFlags.isRunningUnitTests ? nil : defaultCacheURL
        return WeatherAttributionStore(loader: liveLoader, cacheURL: cacheURL, networkAllowed: networkAllowed)
    }()

    /// How long after a failed load a new one may start.
    static let retryInterval: TimeInterval = 60

    private(set) var assets: WeatherAttributionAssets?

    @ObservationIgnored private let loader: Loader
    @ObservationIgnored private let cacheURL: URL?
    @ObservationIgnored private let networkAllowed: Bool
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var inFlight: Task<Void, Never>?
    @ObservationIgnored private var loadedThisLaunch = false
    @ObservationIgnored private var lastFailure: Date?

    init(loader: @escaping Loader, cacheURL: URL?, networkAllowed: Bool, now: @escaping () -> Date = Date.init) {
        self.loader = loader
        self.cacheURL = cacheURL
        self.networkAllowed = networkAllowed
        self.now = now
        if let cacheURL, let data = try? Data(contentsOf: cacheURL),
           let cached = try? JSONDecoder().decode(WeatherAttributionAssets.self, from: data),
           Self.isImage(cached.lightMark), Self.isImage(cached.darkMark) {
            assets = cached
        }
    }

    /// Starts a load unless one is running, one succeeded this launch, the last one failed less than
    /// `retryInterval` ago, or the network is off for this store.
    func refreshIfNeeded() {
        guard networkAllowed, inFlight == nil, !loadedThisLaunch else { return }
        if let lastFailure, now().timeIntervalSince(lastFailure) < Self.retryInterval { return }
        let loader = loader
        inFlight = Task { [weak self] in
            let result: Result<WeatherAttributionAssets, Error>
            do { result = .success(try await loader()) } catch { result = .failure(error) }
            self?.finish(result)
        }
    }

    /// Waits for the running load, if any. For tests.
    func waitForRefresh() async {
        await inFlight?.value
    }

    private func finish(_ result: Result<WeatherAttributionAssets, Error>) {
        inFlight = nil
        switch result {
        case .success(let fresh):
            assets = fresh
            loadedThisLaunch = true
            lastFailure = nil
            if let cacheURL, let data = try? JSONEncoder().encode(fresh) {
                try? FileManager.default.createDirectory(
                    at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? data.write(to: cacheURL, options: .atomic)
            }
        case .failure(let error):
            lastFailure = now()
            print("[WeatherAttributionStore] attribution load failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Live loading

    nonisolated static let defaultCacheURL: URL? = FileManager.default
        .urls(for: .cachesDirectory, in: .userDomainMask).first?
        .appendingPathComponent("WeatherAttribution", isDirectory: true)
        .appendingPathComponent("attribution.json")

    /// Asks WeatherKit for the attribution, then downloads both marks. Fails unless both decode as images.
    nonisolated static let liveLoader: Loader = {
        let attribution = try await WeatherService.shared.attribution
        async let light = downloadImage(attribution.combinedMarkLightURL)
        async let dark = downloadImage(attribution.combinedMarkDarkURL)
        return try await WeatherAttributionAssets(
            lightMark: light, darkMark: dark, legalPageURL: attribution.legalPageURL)
    }

    private nonisolated static func downloadImage(_ url: URL) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200, isImage(data) else {
            throw URLError(.cannotDecodeContentData)
        }
        return data
    }

    /// True when `data` decodes as at least one image.
    nonisolated static func isImage(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return false }
        return CGImageSourceGetStatus(source) == .statusComplete && CGImageSourceGetCount(source) > 0
    }
}
