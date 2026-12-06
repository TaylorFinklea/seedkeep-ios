import Testing
import Foundation
@testable import Seedkeep

/// End-to-end tests for the watering-reminder decision, starting from the
/// provider's historical response: `RawObservedDay` → `ObservedHistory
/// .validate` → `ObservedHistory.pastObservations` → `WaterEvaluator`.
///
/// Regression cover for "watering reminders never fire": the provider
/// bundled the forecast and history into one WeatherKit request, and
/// WeatherKit answered the history half with forecast (future-dated) days.
/// Validation dropped them all, so the evaluator never had the 3 days of
/// history it needs. `WeatherKitProvider` now issues the history query on
/// its own; these tests pin both sides of that.
@Suite("Watering reminder — history to decision")
struct WaterReminderHistoryTests {

    private static let homeTimeZone = TimeZone(identifier: "America/Chicago")!

    private static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = homeTimeZone
        return cal
    }

    /// 2026-07-15 03:00 home-TZ: before the 8am fire time.
    private static var now: Date {
        calendar.date(from: DateComponents(
            calendar: calendar, timeZone: homeTimeZone,
            year: 2026, month: 7, day: 15, hour: 3
        ))!
    }

    private static var startOfToday: Date { calendar.startOfDay(for: now) }

    /// Midnight `offset` days from today (negative = past).
    private static func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: startOfToday)!
    }

    private static func raw(
        _ offset: Int,
        highF: Double = 88,
        precipMM: Double = 0,
        snowMM: Double = 0
    ) -> RawObservedDay {
        RawObservedDay(
            date: day(offset),
            highF: highF,
            precipMM: precipMM,
            snowMM: snowMM,
            windMPH: 5
        )
    }

    /// Three dry, hot forecast days starting today.
    private static var dryForecast: [DailyWeather] {
        (0..<10).map { offset in
            DailyWeather(
                date: day(offset),
                lowF: 70, highF: 92, precipMM: 0, rainMM: 0,
                apparentHighF: 92, precipitationChance: 0.05,
                humidity: 0, windMPH: 5
            )
        }
    }

    private static func decide(history raw: [RawObservedDay]) -> WaterEvaluator.Decision {
        let observed = ObservedHistory.validate(raw, now: now)
        let past = ObservedHistory.pastObservations(from: observed, homeTimeZone: homeTimeZone)
        return WaterEvaluator.evaluate(
            forecast: dryForecast,
            past: past,
            thresholds: .kc,
            householdLastWaterAt: nil,
            lastLocalFireDate: nil,
            now: now,
            calendar: calendar,
            homeTimeZone: homeTimeZone
        )
    }

    // MARK: - The decision

    @Test("Real 8-day dry, hot history fires a reminder at 8am today")
    func realHistoryFires() {
        let history = (1...8).map { Self.raw(-$0) }
        let decision = Self.decide(history: history)

        let expectedFire = Self.calendar.date(
            bySettingHour: 8, minute: 0, second: 0, of: Self.startOfToday
        )!
        let expectedID = WeatherWarningIdPrefix.water
            + Identifier.isoDay(expectedFire, in: Self.homeTimeZone)
        #expect(decision == .notify(
            fireDate: expectedFire,
            identifier: expectedID,
            reason: .dryStretchStarting
        ))
    }

    @Test("Forecast data in the history slot never fires (the original bug)")
    func forecastPollutedHistoryNeverFires() {
        // What the bundled request returned: the history half held the
        // same future days as the forecast.
        let polluted = (1...8).map { Self.raw($0) }
        #expect(ObservedHistory.validate(polluted, now: Self.now).isEmpty)
        #expect(Self.decide(history: polluted)
                == .skip(.insufficientHistory(have: 0, need: 3)))
    }

    @Test("Only real past days count toward the history gate")
    func mixedHistoryCountsOnlyPastDays() {
        let mixed = [Self.raw(-1), Self.raw(-2)] + (1...6).map { Self.raw($0) }
        #expect(Self.decide(history: mixed)
                == .skip(.insufficientHistory(have: 2, need: 3)))

        let enough = mixed + [Self.raw(-3)]
        if case .notify = Self.decide(history: enough) {} else {
            Issue.record("3 real past days should satisfy the history gate")
        }
    }

    @Test("Real history with recent soaking rain skips")
    func rainyHistorySkips() {
        let history = (1...8).map { Self.raw(-$0, precipMM: $0 == 2 ? 15 : 0) }
        #expect(Self.decide(history: history)
                == .skip(.rainedRecentlyCumulative(mm: 15)))
    }

    @Test("Real cool history skips for low evapotranspiration")
    func coolHistorySkips() {
        let history = (1...8).map { Self.raw(-$0, highF: 65) }
        #expect(Self.decide(history: history) == .skip(.coolDryNotEnoughET))
    }

    // MARK: - Boundary validation

    @Test("Validation drops bad values and strips melted snow")
    func validationRules() {
        let days = [
            Self.raw(-1, highF: .nan),
            Self.raw(-2, precipMM: -1),
            Self.raw(-3, highF: 300),           // unit-conversion bug signature
            Self.raw(-40),                      // older than 30 days
            Self.raw(-4, precipMM: 10, snowMM: 50),
        ]
        let observed = ObservedHistory.validate(days, now: Self.now)
        #expect(observed.count == 1)
        #expect(observed.first?.date == Self.day(-4))
        #expect(observed.first?.rainMM == 5)
    }

    @Test("Two observations on one home-TZ day keep the first instead of trapping")
    func duplicateDayDoesNotTrap() {
        let a = ObservedDay(date: Self.day(-1), rainMM: 1, highF: 80, humidity: 0, windMPH: 0)
        let b = ObservedDay(
            date: Self.day(-1).addingTimeInterval(3_600),
            rainMM: 9, highF: 80, humidity: 0, windMPH: 0
        )
        let past = ObservedHistory.pastObservations(from: [a, b], homeTimeZone: Self.homeTimeZone)
        let ymd = Identifier.isoDay(Self.day(-1), in: Self.homeTimeZone)
        #expect(past.byYMD.count == 1)
        #expect(past.byYMD[ymd] == a)
        #expect(past.firstObservationYMD == ymd)
    }
}
