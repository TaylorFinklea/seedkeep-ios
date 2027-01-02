import SwiftData
import SwiftUI

/// "Edit growing details": corrects the packet facts garden planning uses on an existing seed. The
/// draft is separate from the seed. Only Save writes it; Cancel or closing the sheet discards it.
struct GrowingDetailsEditor: View {
    /// What the editor opened with. Save is refused when any of it has changed since. The draft's
    /// starting facts come from `originalJSON` itself, so the two can't be from different moments.
    @MainActor
    struct Opening: Identifiable {
        /// New each time, so reopening never shows an earlier draft.
        let id = UUID()
        let seedID: String
        let garden: WritableGarden?
        let originalJSON: String?
        let stored: GrowingInfoSnapshot

        /// Reads the seed from the store, because the one on screen can be behind a sync. Throws when
        /// the garden is view only or not writable, the seed is gone, deleted or not in that garden,
        /// or the facts can't be read.
        init(seedID: String, in appEnv: AppEnvironment) throws {
            try Self.confirmEditable(appEnv)
            let garden = appEnv.writableGarden
            guard let householdID = garden?.householdID, !householdID.isEmpty else {
                throw GrowingDetailsSaveError.gardenChanged
            }
            let context = ModelContext(appEnv.container)
            let descriptor = FetchDescriptor<LocalSeed>(predicate: #Predicate { $0.id == seedID })
            guard let seed = try context.fetch(descriptor).first,
                  seed.deletedAt == nil, seed.householdID == householdID else {
                throw GrowingDetailsSaveError.seedUnavailable
            }
            let json = seed.growingInfoJSON
            stored = try GrowingInfoDocument(json).snapshot
            originalJSON = json
            self.seedID = seedID
            self.garden = garden
        }

        func save(_ changes: GrowingInfoDocument.Changes, in appEnv: AppEnvironment) throws {
            try Self.confirmEditable(appEnv)
            try appEnv.sync.saveGrowingDetails(
                seedID: seedID, openedIn: garden, originalJSON: originalJSON, changes: changes)
        }

        private static func confirmEditable(_ appEnv: AppEnvironment) throws {
            // A pause hides the coordinator, including its view-only flag. Only owners can
            // edit locally without a coordinator to check the shared garden's permissions.
            guard let coordinator = appEnv.cloudKit else {
                if appEnv.loadParticipantMarker() != nil {
                    throw ViewOnly(notice: "Seedkeep can’t check your permission to edit this shared garden. Sync with iCloud and try again.")
                }
                return
            }
            if coordinator.isViewOnly { throw ViewOnly(notice: AppEnvironment.viewOnlyNotice) }
        }
    }

    /// The shared garden can't be changed for now. A draft can be saved if the permission comes back.
    struct ViewOnly: LocalizedError, Equatable {
        let notice: String
        var errorDescription: String? { notice }
    }

    @Environment(AppEnvironment.self) private var appEnv
    @Environment(\.dismiss) private var dismiss

    private let opening: Opening
    @State private var form: GrowingDetailsForm
    @State private var fieldErrors: [GrowingInfoSnapshot.NumberFact: String] = [:]
    @State private var saveError: String?
    /// The draft can no longer be saved, however often it is tried.
    @State private var mustReopen = false

    init(opening: Opening) {
        self.opening = opening
        _form = State(initialValue: GrowingDetailsForm(stored: opening.stored))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    wordPicker("Sun", .sun, label: SeedDetailView.humanSun)
                    wordPicker("Frost tolerance", .frostTolerance, label: SeedDetailView.humanFrost)
                    wordPicker("Sow method", .sowMethod, label: SeedDetailView.humanSow)
                } header: {
                    WBSectionHeader("Conditions")
                } footer: {
                    Text("Copy these from the packet. Leave anything it doesn't say as Unknown or blank.")
                        .font(.wbFootnote)
                        .foregroundStyle(WBColor.muted)
                }
                Section {
                    numberField("Seed depth", .seedDepth, unit: "in", spokenUnit: "inches")
                    numberField("Plant spacing", .plantSpacing, unit: "in", spokenUnit: "inches")
                    numberField("Row spacing", .rowSpacing, unit: "in", spokenUnit: "inches")
                } header: {
                    WBSectionHeader("Depth and spacing")
                }
                Section {
                    numberField("Fewest days", .maturityMin, unit: "days", spokenUnit: "to maturity")
                    numberField("Most days", .maturityMax, unit: "days", spokenUnit: "to maturity")
                } header: {
                    WBSectionHeader("Days to maturity")
                }
                Section {
                    numberField("Lowest", .soilTempMin, unit: "°F", spokenUnit: "soil temperature, degrees Fahrenheit")
                    numberField("Highest", .soilTempMax, unit: "°F", spokenUnit: "soil temperature, degrees Fahrenheit")
                } header: {
                    WBSectionHeader("Soil temperature")
                }
            }
            .formStyle(.grouped)
            .wbForm()
            // Outside the scrolling form, so it shows wherever the form is scrolled to.
            .safeAreaInset(edge: .top) {
                if let saveError {
                    warning(saveError)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .wbPanel(padding: WBMetrics.gap)
                        .padding(.horizontal)
                        .accessibilityIdentifier("growingEdit.error")
                }
            }
            .navigationTitle("Edit growing details")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityIdentifier("growingEdit.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(mustReopen)
                        .accessibilityIdentifier("growingEdit.save")
                }
            }
            .onChange(of: form) { _, _ in
                fieldErrors = [:]
                if !mustReopen { saveError = nil }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 480)
        #endif
    }

    private func save() {
        saveError = nil
        switch form.outcome() {
        case .invalid(let errors):
            fieldErrors = errors
            fail("Nothing was saved. Fix the numbers marked below.")
        case .changes(let changes):
            do {
                try opening.save(changes, in: appEnv)
                dismiss()
            } catch let error as GrowingDetailsSaveError {
                mustReopen = true
                fail(error.message)
            } catch let error as ViewOnly {
                fail(error.notice)
            } catch {
                fail("Your edits couldn't be saved. Nothing was changed. Try again.")
            }
        }
    }

    private func fail(_ message: String) {
        saveError = message
        AccessibilityNotification.Announcement(message).post()
    }

    private func wordPicker(_ title: String, _ fact: GrowingInfoSnapshot.WordFact, label: @escaping (String?) -> String?) -> some View {
        Picker(title, selection: $form.words[fact]) {
            Text("Unknown").tag(String?.none)
            ForEach(fact.allowed, id: \.self) { word in
                Text(label(word) ?? word).tag(Optional(word))
            }
            if let current = form.unfamiliarWord(fact) {
                Text(verbatim: "Keep current (\(current.prefix(40)))").tag(Optional(current))
            }
        }
        .wbAccessibilityPickerStyle()
        .accessibilityIdentifier("growingEdit.\(fact.rawValue)")
    }

    private func numberField(
        _ title: String, _ fact: GrowingInfoSnapshot.NumberFact, unit: String, spokenUnit: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                TextField(title, text: Binding(
                    get: { form.numbers[fact] ?? "" },
                    set: { form.numbers[fact] = $0 }
                ), prompt: Text("Unknown"))
                #if os(iOS)
                .keyboardType(fact.allowsDecimals ? .decimalPad : .numberPad)
                #endif
                .multilineTextAlignment(.trailing)
                .labelsHidden()
                .frame(maxWidth: 100)
                .accessibilityLabel("\(title) \(spokenUnit)")
                .accessibilityIdentifier("growingEdit.\(fact.rawValue)")
                Text(unit).foregroundStyle(WBColor.muted).accessibilityHidden(true)
            }
            .frame(minHeight: WBMetrics.minTouchTarget)
            if let message = fieldErrors[fact] {
                warning(message).accessibilityLabel("\(title): \(message)")
            }
        }
    }

    private func warning(_ message: String) -> some View {
        Label {
            Text(message)
                .font(.wbFootnote)
                .foregroundStyle(WBColor.ink)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(WBColor.warn)
                .accessibilityHidden(true)
        }
    }
}
