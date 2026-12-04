import SwiftUI
import SwiftData
import SeedkeepKit

/// Stack-less content view for Settings. Its host wraps it in a `NavigationStack`: the iPhone
/// Settings tab, the Workbench `.settings` route on iPad, or `MacSettingsWindow` on the Mac. Every
/// `NavigationLink` pushes onto that stack.
struct SettingsContent: View {
    @Environment(AppEnvironment.self) private var appEnv
    @Environment(AuthController.self) private var auth

    // R1 beta — CloudKit diagnostics
    @State private var iCloudStatus: String?
    @State private var checkingICloud = false
    @State private var isSyncingNow = false
    @State private var syncedJustNow = false
    @State private var syncToken = 0
    @State private var preparingShare = false
    // R1 27d.18 — participant journal recovery review inbox
    @State private var showingJournalRecoveryReview = false
    @State private var showingWhatsNew = false
    @AppStorage(AppAppearance.storageKey, store: DevicePreferences.store) private var storedAppearance: String = AppAppearance.system.rawValue
    @Query(filter: #Predicate<LocalJournalRecoveryItem> { $0.status == "pending" })
    private var pendingRecoveryItems: [LocalJournalRecoveryItem]

    @ViewBuilder private func statusRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(WBColor.muted)
            Spacer()
            Text(value).foregroundStyle(WBColor.ink)
        }
        .font(.wbFootnote)
    }

    /// An error message. The text is `ink`; the warning icon carries the status colour.
    private func errorRow(_ message: String) -> some View {
        Label {
            Text(message)
                .font(.wbFootnote)
                .foregroundStyle(WBColor.ink)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(WBColor.warn)
        }
    }

    var body: some View {
        let blocks = SettingsPolicy.blocks(hasActiveGarden: appEnv.activeGardenHouseholdID != nil)
        Form {
            if blocks.contains(.gardenUnavailable) {
                Section {
                    Label {
                        Text(SettingsText.gardenUnavailableExplanation)
                            .font(.wbBody)
                            .foregroundStyle(WBColor.ink)
                    } icon: {
                        Image(systemName: "leaf")
                            .foregroundStyle(WBColor.muted)
                            .accessibilityHidden(true)
                    }
                } header: {
                    WBSectionHeader("Garden")
                }
            }

            if blocks.contains(.account), case .signedIn(_, let household) = auth.state {
                Section {
                    // N1: the iCloud account is the identity; there is no Seedkeep account.
                    LabeledContent("Account") {
                        Text("iCloud account")
                            .font(.wbBody)
                            .foregroundStyle(WBColor.ink)
                    }
                    LabeledContent("Your household") {
                        Text(household.name)
                            .font(.wbBody)
                            .foregroundStyle(WBColor.ink)
                    }
                    LabeledContent("Household ID") {
                        Text(household.id)
                            .font(.wbMonoCaption)
                            .foregroundStyle(WBColor.muted)
                    }
                } header: {
                    WBSectionHeader("Account")
                }
            }

            if blocks.contains(.appearance) {
                Section {
                    // Through `resolve`, so an unknown stored value shows as System, which is what applies.
                    Picker("Appearance", selection: Binding(
                        get: { AppAppearance.resolve(storedAppearance) },
                        set: { storedAppearance = $0.rawValue }
                    )) {
                        ForEach(AppAppearance.allCases) { appearance in
                            Text(appearance.title).tag(appearance)
                        }
                    }
                } header: {
                    WBSectionHeader("Appearance")
                }
            }

            if blocks.contains(.seeds) {
                Section {
                    NavigationLink {
                        LocationsView()
                    } label: {
                        Label("Locations", systemImage: "tray")
                    }
                    .accessibilityIdentifier("settings.locations")
                    NavigationLink {
                        TagsView()
                    } label: {
                        Label("Tags", systemImage: "tag")
                    }
                    .accessibilityIdentifier("settings.tags")
                } header: {
                    WBSectionHeader("Seeds")
                }
            }

            if blocks.contains(.homeAndAlerts) {
                Section {
                    NavigationLink {
                        HomeLocationSettingsView()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("Home location", systemImage: "location")
                            Text(homeLocationSummary)
                                .font(.wbCaption)
                                .foregroundStyle(WBColor.muted)
                        }
                    }
                    .accessibilityIdentifier("settings.homeLocation")
                    NavigationLink {
                        NotificationsSettingsView()
                    } label: {
                        Label("Notifications", systemImage: "bell")
                    }
                    .accessibilityIdentifier("settings.notifications")
                } header: {
                    WBSectionHeader("Home and alerts")
                }
            }

            if blocks.contains(.ai) {
                Section {
                    NavigationLink {
                        AIProviderSettingsView()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("AI provider", systemImage: "sparkles")
                            Text(appEnv.preferences.aiProvider.displayName)
                                .font(.wbCaption)
                                .foregroundStyle(WBColor.muted)
                        }
                    }
                    .accessibilityIdentifier("settings.aiProvider")
                    NavigationLink {
                        APIKeysSettingsView()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("API keys", systemImage: "key.fill")
                            Text(apiKeysStatusText)
                                .font(.wbCaption)
                                .foregroundStyle(WBColor.muted)
                        }
                    }
                    .accessibilityIdentifier("settings.apiKeys")
                } header: {
                    WBSectionHeader("AI")
                }
            }

            if blocks.contains(.sync) {
                Section {
                    Button {
                        guard !isSyncingNow else { return }
                        isSyncingNow = true
                        syncedJustNow = false
                        syncToken += 1
                        let token = syncToken
                        Task {
                            await appEnv.syncIfPossible(userInitiated: true)
                            isSyncingNow = false
                            // Only show the success ✓ when the pass actually succeeded — a green
                            // check next to an error banner lies. N1: only a completed CloudKit pass
                            // counts; none runs while paused (`cloudKit` is nil then).
                            let cloudKitClean = appEnv.cloudKit
                                .map { $0.lastPassCompleted && $0.lastHumanizedError == nil } ?? false
                            syncedJustNow = cloudKitClean
                            try? await Task.sleep(nanoseconds: 2_500_000_000)
                            if syncToken == token { syncedJustNow = false }   // don't clear a newer tap's ✓
                        }
                    } label: {
                        HStack {
                            Label("Sync now", systemImage: "arrow.clockwise")
                            Spacer()
                            if isSyncingNow {
                                ProgressView()
                            } else if syncedJustNow {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(WBColor.accent)
                            }
                        }
                    }
                    .disabled(isSyncingNow)
                    // N2-E: three abandoned garden creations in 24 hours pause creating the garden.
                    if let account = appEnv.auth.currentAccountKey, appEnv.gardenGuard.isCreationPaused(account) {
                        VStack(alignment: .leading, spacing: WBMetrics.gap) {
                            Text("Seedkeep couldn't create your garden in iCloud")
                                .font(.wbBody)
                                .foregroundStyle(WBColor.ink)
                            Text("Your garden keeps working on this device.")
                                .font(.wbCaption)
                                .foregroundStyle(WBColor.muted)
                            Button("Try again") {
                                try? appEnv.gardenGuard.resumeCreation(account)
                                Task { await appEnv.syncIfPossible(userInitiated: true) }
                            }
                            .accessibilityIdentifier("settings.creationPaused.tryAgain")
                        }
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("settings.creationPaused")
                    }
                    // Visible CloudKit status so the beta test isn't blind.
                    Button {
                        checkingICloud = true
                        Task {
                            let s = await HouseholdCloudCoordinator.currentAccountStatusText()
                            await MainActor.run { iCloudStatus = s; checkingICloud = false }
                        }
                    } label: {
                        Label(checkingICloud ? "Checking iCloud…" : "Check iCloud account", systemImage: "person.icloud")
                    }
                    .disabled(checkingICloud)
                    if let iCloudStatus {
                        statusRow("iCloud account", iCloudStatus)
                    }
                    if let ck = appEnv.cloudKit {
                        statusRow("Initial upload", ck.initialUploadComplete ? "complete" : "pending")
                        if ck.isSyncing { statusRow("CloudKit", "syncing…") }
                        if let at = ck.lastSyncedAt {
                            statusRow("Last CloudKit sync", at.formatted(date: .omitted, time: .standard))
                        }
                        statusRow("Records synced this session", "\(ck.zoneRecordCount)")
                        if let acct = ck.accountStatusText { statusRow("Account (at first sync)", acct) }
                        if let err = ck.lastHumanizedError {
                            errorRow("CloudKit: \(err)")
                        }
                        if let detail = ck.lastErrorDetail {
                            Text(detail)
                                .font(.wbCaption)
                                .foregroundStyle(WBColor.muted)
                        }
                    } else if let reason = appEnv.cloudKitPauseReason {
                        Text("iCloud sync is paused — \(reason).")
                            .font(.wbFootnote)
                            .foregroundStyle(WBColor.muted)
                    } else {
                        Text("CloudKit sync hasn’t run yet — tap “Sync now”.")
                            .font(.wbFootnote)
                            .foregroundStyle(WBColor.muted)
                    }

                    // Cross-account sharing (CloudKit). Owner shares the household zone via the
                    // system share sheet; a participant who has joined sees a Leave affordance.
                    if appEnv.isViewingSharedHousehold {
                        statusRow("Household", "shared with you")
                        if let scopeKey = appEnv.participantRecoveryScopeKey {
                            let scopedPendingCount = pendingRecoveryItems.filter { $0.scopeKey == scopeKey }.count
                            if scopedPendingCount > 0 {
                                Button {
                                    showingJournalRecoveryReview = true
                                } label: {
                                    Label("Journal items need review (\(scopedPendingCount))", systemImage: "tray.and.arrow.down")
                                }
                            }
                        }
                        Button(role: .destructive) {
                            Task { await appEnv.leaveSharedHouseholdSurfacingErrors() }
                        } label: {
                            Label("Leave shared garden", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                        // N1: leaving needs a confirmed iCloud identity (CloudKit not paused).
                        .disabled(!appEnv.canUseCloudKit)
                    } else if FeatureFlags.iCloudSharingEnabled {
                        Button {
                            guard !preparingShare else { return }
                            preparingShare = true
                            Task {
                                let pkg = await appEnv.prepareOwnerShare()
                                preparingShare = false
                                if let pkg {
                                    CloudSharingPresenter.present(share: pkg.share, container: pkg.container, title: "Seedkeep garden")
                                }
                            }
                        } label: {
                            HStack {
                                Label("Share garden via iCloud", systemImage: "person.crop.circle.badge.plus")
                                Spacer()
                                if preparingShare { ProgressView() }
                            }
                        }
                        .disabled(preparingShare)
                    }
                } header: {
                    WBSectionHeader("Sync")
                }
            }

            if blocks.contains(.about) {
                Section {
                    Button {
                        if let newest = ChangelogData.releases.map(\.build).max() {
                            WhatsNewGate.markSeen(build: newest, defaults: DevicePreferences.store)
                        }
                        showingWhatsNew = true
                    } label: {
                        HStack {
                            Label("What's New", systemImage: "sparkles")
                            Spacer()
                            if whatsNewUnseen {
                                Circle().fill(WBColor.warn).frame(width: 8, height: 8)
                            }
                        }
                    }
                    .accessibilityLabel(SettingsText.whatsNewLabel(unseen: whatsNewUnseen))
                    .accessibilityIdentifier("settings.whatsNew")

                    Text("Data sources")
                        .font(.wbCaption.weight(.semibold))
                        .foregroundStyle(WBColor.muted)
                    // Oregon State University's terms for the zone data: credit, and a prominent
                    // "not the official map" disclaimer with no logos (Resources/Climate/SOURCES.md).
                    Text("2023 USDA Plant Hardiness Zone Map data")
                        .font(.wbBody)
                        .foregroundStyle(WBColor.ink)
                    Text("Not the official USDA Plant Hardiness Zone Map.")
                        .font(.wbBody)
                        .foregroundStyle(WBColor.ink)
                    Text("USDA Agricultural Research Service and PRISM Climate Group, Oregon State University: prism.oregonstate.edu/phzm, accessed December 4, 2026.")
                        .font(.wbCaption)
                        .foregroundStyle(WBColor.muted)
                    Text("ZIP code locations: U.S. Census Bureau")
                        .font(.wbBody)
                        .foregroundStyle(WBColor.ink)
                    Text("Frost dates estimated from the hardiness zone")
                        .font(.wbCaption)
                        .foregroundStyle(WBColor.muted)
                    // App Review §5.1.1(i): the privacy policy must be reachable in the app.
                    Link("Privacy Policy", destination: SeedkeepLinks.privacy)
                    Link("Support", destination: SeedkeepLinks.support)
                    if let versionText = SettingsText.versionText(version: AppInfo.currentVersion, build: AppInfo.currentBuild) {
                        Text(versionText)
                            .font(.wbMonoCaption)
                            .foregroundStyle(WBColor.muted)
                            // Stable across builds, unlike the label; the accessibility audit matches it.
                            .accessibilityIdentifier("settings.versionText")
                    }
                } header: {
                    WBSectionHeader("About")
                }
            }
        }
        .wbForm()
        .navigationTitle("Settings")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.large)
        #endif
        .sheet(isPresented: $showingJournalRecoveryReview) {
            NavigationStack {
                JournalRecoveryReviewView()
            }
        }
        .sheet(isPresented: $showingWhatsNew) {
            if let latest = ChangelogData.releases.max(by: { $0.build < $1.build }) {
                WhatsNewSheet(initialRelease: latest)
            }
        }
    }

    // MARK: - Helpers

    /// True when the newest authored release is newer than what the user has
    /// last opened — drives the small unseen dot on the What's New row.
    private var whatsNewUnseen: Bool {
        guard let newest = ChangelogData.releases.map(\.build).max() else { return false }
        return newest > (WhatsNewGate.lastSeenBuild(defaults: DevicePreferences.store) ?? .max)
    }

    private var homeLocationSummary: String {
        switch (appEnv.preferences.homeZip, appEnv.preferences.cachedUsdaZone) {
        case (let zip?, let zone?):
            return "\(zip) · Zone \(zone)"
        case (let zip?, nil):
            return zip
        default:
            return "Not set"
        }
    }

    private var apiKeysStatusText: String {
        if let provider = appEnv.apiKeys.preferredProvider() {
            return "\(provider.displayName) configured"
        }
        return "None configured"
    }
}

/// Which Settings blocks the current garden state shows. Household rows (the garden's locations and
/// tags, and sync) need an open garden. Without one, Settings explains that in place of them, and
/// the app-wide and device rows stay usable. The Server and Subscription rows are gone: the server
/// is retired, so nothing here can reach them.
enum SettingsPolicy {
    /// N2-E: Settings content is shown only while the garden guard is readable; otherwise every
    /// window, the Mac Settings window included, shows the blocking screen.
    static func showsContent(guardReadable: Bool) -> Bool { guardReadable }

    enum Block: Equatable, CaseIterable {
        /// Shown in place of the household rows when no garden is open.
        case gardenUnavailable
        case account, seeds, sync
        case appearance, homeAndAlerts, ai, about
    }

    static func blocks(hasActiveGarden: Bool) -> [Block] {
        if hasActiveGarden {
            return [.account, .appearance, .seeds, .homeAndAlerts, .ai, .sync, .about]
        }
        return [.gardenUnavailable, .appearance, .homeAndAlerts, .ai, .about]
    }

    /// The AI providers the picker offers, in order. Hosted is left out. This is a plain function,
    /// not a view property, so it runs off the main actor (tests call it there).
    static func selectableAIProviders() -> [AppPreferences.AIProvider] {
        AppPreferences.AIProvider.allCases.filter { $0 != .hosted }
    }

    /// Identifies the garden the Settings window is showing. A different garden, or none after
    /// sign-out, gives a different identity, so the window's stack is rebuilt and its pushed screens
    /// and open alerts go with the old garden.
    static func scopeIdentity(householdID: String?) -> String {
        householdID.map { "garden:\($0)" } ?? "no-garden"
    }
}

/// The macOS Settings window (⌘,). A NavigationStack over `SettingsContent`, so sub-screens push
/// inside it. The app applies its environment, auth, container, appearance and tint around it.
///
/// Scope: pushed screens, open alerts and drafts belong to one garden. The stack is keyed by
/// `SettingsPolicy.scopeIdentity`, so signing out, leaving a shared garden or adopting a share
/// rebuilds it and pops them. A rename alert then can't write to the old garden's location or tag.
///
/// Errors: the window shows `appEnv.bannerError` itself. The main window's banner is not visible
/// when only this window is open, so a failed location, tag or leave action is shown where the user
/// acted. It clears after eight seconds, as the Workbench banner does.
#if os(macOS)
struct MacSettingsWindow: View {
    @Environment(AppEnvironment.self) private var appEnv

    var body: some View {
        if appEnv.isLaunchGuardPending {
            // N2-E: nothing is shown or started until the launch's guard has resumed.
            EntryProgressView()
                .frame(minWidth: 480, idealWidth: 520, minHeight: 420, idealHeight: 620)
        } else if appEnv.gardenGoneScreen != nil {
            GardenGoneView()
                .frame(minWidth: 480, idealWidth: 520, minHeight: 420, idealHeight: 620)
        } else if SettingsPolicy.showsContent(guardReadable: appEnv.gardenGuard.isReadable) {
            content
        } else {
            GardenGuardBlockedView()
                .frame(minWidth: 480, idealWidth: 520, minHeight: 420, idealHeight: 620)
        }
    }

    private var content: some View {
        NavigationStack {
            SettingsContent()
        }
        .id(SettingsPolicy.scopeIdentity(householdID: appEnv.activeGardenHouseholdID))
        .overlay(alignment: .top) { errorBanner }
        // Restarted for each new message, and cancelled when the banner is dismissed.
        .task(id: appEnv.bannerError) {
            guard appEnv.bannerError != nil else { return }
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            if !Task.isCancelled { appEnv.dismissBannerError() }
        }
        .frame(minWidth: 480, idealWidth: 520, minHeight: 420, idealHeight: 620)
    }

    /// The same banner the Workbench shell and the iPhone tabs show for `bannerError`.
    @ViewBuilder private var errorBanner: some View {
        if let message = appEnv.bannerError {
            WBBanner(
                severity: .error,
                title: "Sync hiccup",
                message: message,
                action: ("dismiss", { appEnv.dismissBannerError() })
            )
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .transition(.move(edge: .top).combined(with: .opacity))
            .animation(.easeInOut(duration: 0.2), value: appEnv.bannerError)
        }
    }
}
#endif
