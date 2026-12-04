import Foundation
import Synchronization
import Testing
@testable import Seedkeep

// The forecast source is the store's only route to WeatherKit. These tests inject a counting fake, so no test
// reaches the network. They show the injected source is the one the store calls, and that the sample garden's
// empty source leaves each window at its baseline.

@MainActor
@Suite("RecommendationStore forecast source", .serialized)
struct RecommendationForecastSourceTests {
    private let zone7b = HomeClimate(
        zip: "10001", latitude: 40.75074, longitude: -73.99653,
        usdaZone: "7b", avgLastFrost: "04-01", avgFirstFrost: "11-08"
    )

    private let tenderDirect = GrowingInfoSnapshot(
        frost_tolerance: "tender",
        sow_method: "direct",
        days_to_maturity_min: 60,
        days_to_maturity_max: 80
    )

    private func makeStore(
        _ source: @escaping RecommendationStore.ForecastSource,
        now: @escaping () -> Date = Date.init
    ) -> (RecommendationStore, AppPreferences, UserDefaults, String) {
        let suiteName = "RecommendationForecastSourceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let prefs = AppPreferences(defaults: defaults)
        return (RecommendationStore(preferences: prefs, forecastSource: source, now: now), prefs, defaults, suiteName)
    }

    private nonisolated static func mildForecast() -> [ForecastDay] {
        (0..<10).map { offset in
            ForecastDay(
                date: Date().addingTimeInterval(Double(offset) * 86_400),
                lowTempF: 55, highTempF: 72, precipitationInches: 0
            )
        }
    }

    private func seed() -> LocalSeed {
        LocalSeed(
            id: "seed-1",
            householdID: "garden",
            state: .active,
            packetCount: 1,
            source: .store,
            customName: "Test seed",
            growingInfo: tenderDirect,
            createdAt: 1,
            updatedAt: 1
        )
    }

    @Test("refining asks the injected source once, for the home coordinates")
    func injectedSourceIsCalledOnce() async throws {
        let latitudes = Mutex<[Double]>([])
        let (store, prefs, defaults, suiteName) = makeStore { latitude, _ in
            latitudes.withLock { $0.append(latitude) }
            return []
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }
        prefs.saveHomeClimate(zone7b)
        let baseline = try #require(store.recommendation(for: seed()))

        let refined = await store.refinedRecommendation(
            baseline: baseline,
            householdLat: zone7b.latitude,
            householdLon: zone7b.longitude,
            frostTolerance: "tender",
            soilTempMaxF: nil
        )

        #expect(latitudes.withLock { $0 } == [40.75])
        // An empty forecast leaves the baseline unchanged, and owes no Apple Weather credit.
        #expect(refined?.verdict == baseline.verdict)
        #expect(refined?.dailyScores == baseline.dailyScores)
        #expect(refined?.usedForecast == false)
    }

    @Test("a fetched forecast, and the same forecast reused from the cache, are marked as used")
    func fetchedAndCachedForecastAreUsed() async throws {
        let calls = Mutex(0)
        let (store, prefs, defaults, suiteName) = makeStore { _, _ in
            calls.withLock { $0 += 1 }
            return Self.mildForecast()
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }
        prefs.saveHomeClimate(zone7b)
        let baseline = try #require(store.recommendation(for: seed()))

        for _ in 0..<2 {
            let refined = await store.refinedRecommendation(
                baseline: baseline,
                householdLat: zone7b.latitude,
                householdLon: zone7b.longitude,
                frostTolerance: "tender",
                soilTempMaxF: nil
            )
            #expect(refined?.usedForecast == true)
        }
        // The second refinement reused the cached forecast.
        #expect(calls.withLock { $0 } == 1)
    }

    @Test("after the cache expires, a failed fetch keeps the old forecast for the same place, still credited")
    func staleForecastKeptAfterError() async throws {
        struct Offline: Error {}
        let calls = Mutex(0)
        let clock = Mutex(Date())
        let (store, prefs, defaults, suiteName) = makeStore({ _, _ in
            let call = calls.withLock { count -> Int in count += 1; return count }
            guard call == 1 else { throw Offline() }
            return Self.mildForecast()
        }, now: { clock.withLock { $0 } })
        defer { defaults.removePersistentDomain(forName: suiteName) }
        prefs.saveHomeClimate(zone7b)
        let baseline = try #require(store.recommendation(for: seed()))

        func refine() async -> RefinedRecommendation? {
            await store.refinedRecommendation(
                baseline: baseline,
                householdLat: zone7b.latitude,
                householdLon: zone7b.longitude,
                frostTolerance: "tender",
                soilTempMaxF: nil
            )
        }

        let fresh = await refine()
        clock.withLock { $0 += 6 * 60 * 60 + 1 }  // Past the six-hour TTL.
        let stale = await refine()

        #expect(calls.withLock { $0 } == 2)  // The expired cache was refetched, and that fetch failed.
        #expect(fresh?.usedForecast == true)
        #expect(stale?.usedForecast == true)
        #expect(stale?.dailyScores == fresh?.dailyScores)
    }

    @Test("a failing source leaves the baseline window in place")
    func failingSourceKeepsBaseline() async throws {
        struct Offline: Error {}
        let (store, prefs, defaults, suiteName) = makeStore { _, _ in throw Offline() }
        defer { defaults.removePersistentDomain(forName: suiteName) }
        prefs.saveHomeClimate(zone7b)
        let baseline = try #require(store.recommendation(for: seed()))

        let refined = await store.refinedRecommendation(
            baseline: baseline,
            householdLat: zone7b.latitude,
            householdLon: zone7b.longitude,
            frostTolerance: "tender",
            soilTempMaxF: nil
        )

        #expect(refined?.verdict == baseline.verdict)
        #expect(refined?.dailyScores == baseline.dailyScores)
        #expect(refined?.usedForecast == false)
    }

    #if DEBUG
    @Test("the sample garden's forecast is empty and immediate")
    func sampleGardenForecastIsEmpty() async throws {
        let days = try await FixtureMode.forecastSource(zone7b.latitude, zone7b.longitude)
        #expect(days.isEmpty)
    }

    @Test("with the sample garden's source, every window keeps its baseline")
    func sampleGardenWindowsStayAtBaseline() async throws {
        let (store, prefs, defaults, suiteName) = makeStore(FixtureMode.forecastSource)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        prefs.saveHomeClimate(zone7b)
        let baseline = try #require(store.recommendation(for: seed()))

        let refined = await store.refinedRecommendation(
            baseline: baseline,
            householdLat: zone7b.latitude,
            householdLon: zone7b.longitude,
            frostTolerance: "tender",
            soilTempMaxF: nil
        )

        #expect(refined?.verdict == baseline.verdict)
        #expect(refined?.dailyScores == baseline.dailyScores)
        #expect(refined?.weatherNote == nil)
        #expect(refined?.usedForecast == false)
    }
    #endif
}
