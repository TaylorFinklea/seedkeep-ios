import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// The Apple Weather credit for any screen that shows guidance built from a WeatherKit forecast: Apple's
/// combined mark, a notice that Seedkeep modifies the data, and the legal link to Apple's other data
/// sources (Apple's WeatherKit attribution requirements; App Review guideline 5.2.5). Three stacked lines,
/// so it wraps at any text size.
struct WeatherAttributionView: View {
    var store: WeatherAttributionStore = .shared

    @Environment(\.colorScheme) private var colorScheme
    /// The mark's height follows the footnote text it sits with.
    @ScaledMetric(relativeTo: .footnote) private var markHeight: CGFloat = 12

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            mark
            Text(WarningCopy.weatherModifiedNotice)
                .font(.wbFootnote)
                .foregroundStyle(WBColor.muted)
                .fixedSize(horizontal: false, vertical: true)
            Link(destination: legalPageURL) {
                Text(WarningCopy.weatherDataSourcesLink)
                    .font(.wbFootnote)
                    .foregroundStyle(WBColor.accent)
                    .underline()
                    .multilineTextAlignment(.leading)
                    .frame(minHeight: WBMetrics.minTouchTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            // In a Form row a default-styled link would take taps anywhere in the row.
            .buttonStyle(.borderless)
            // Its full height at large text sizes, so it wraps instead of truncating or overlapping.
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(WarningCopy.weatherDataSourcesAccessibilityLabel)
        }
        .task {
            store.refreshIfNeeded()
            // Until the mark has loaded, keep trying while this view is on screen, so it appears once the
            // network is back. The task ends when the view goes away.
            while store.assets == nil {
                await store.waitForRefresh()
                if store.assets != nil { return }
                do {
                    try await Task.sleep(for: .seconds(WeatherAttributionStore.retryInterval))
                } catch {
                    return
                }
                store.refreshIfNeeded()
            }
        }
    }

    /// Apple's mark for the current appearance, or its name until the mark has loaded once.
    @ViewBuilder
    private var mark: some View {
        if let image = markImage {
            image
                .resizable()
                .scaledToFit()
                .frame(height: markHeight)
                .accessibilityLabel(WarningCopy.weatherAttributionName)
        } else {
            Text(WarningCopy.weatherAttributionName)
                .font(.wbFootnote.weight(.semibold))
                .foregroundStyle(WBColor.ink)
        }
    }

    private var markImage: Image? {
        guard let assets = store.assets else { return nil }
        let data = colorScheme == .dark ? assets.darkMark : assets.lightMark
        #if canImport(UIKit)
        return UIImage(data: data).map { Image(uiImage: $0) }
        #elseif canImport(AppKit)
        return NSImage(data: data).map { Image(nsImage: $0) }
        #else
        return nil
        #endif
    }

    private var legalPageURL: URL {
        store.assets?.legalPageURL ?? URL(string: WarningCopy.weatherDataSourcesURL)!
    }
}

#Preview("Before the mark loads") {
    Form {
        Section {
            Text("Planting window")
        } footer: {
            WeatherAttributionView(store: WeatherAttributionStore(
                loader: { throw URLError(.notConnectedToInternet) }, cacheURL: nil, networkAllowed: false))
        }
    }
}
