import SwiftUI

struct SearchView: View {
    @EnvironmentObject var store: JournalStore

    @State private var query = ""
    @State private var showFilters = false
    @State private var selectedMood = ""
    @State private var selectedTag = ""

    @State private var useDateFilter = false
    @State private var fromDate =
        Calendar.current.startOfDay(for: Date())
    @State private var toDate =
        Calendar.current.startOfDay(for: Date())

    @State private var newestFirst = true
    @State private var detailEntry: JournalEntry?

    private let calendar = Calendar.current

    private var availableTags: [String] {
        let tags = store.entries
            .flatMap { $0.tags }
            .map { normalisedTag($0) }
            .filter { !$0.isEmpty }

        return Array(Set(tags)).sorted()
    }

    private var activeFilterCount: Int {
        (selectedMood.isEmpty ? 0 : 1)
            + (selectedTag.isEmpty ? 0 : 1)
            + (useDateFilter ? 1 : 0)
    }

    private var canReset: Bool {
        !query.isEmpty || activeFilterCount > 0 || !newestFirst
    }

    private var matchingEntries: [JournalEntry] {
        let cleanedQuery = query.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let filtered = store.search(cleanedQuery).filter { entry in
            let matchesMood =
                selectedMood.isEmpty ||
                entry.emotion.rawValue == selectedMood ||
                entry.secondaryEmotion?.rawValue == selectedMood

            let matchesTag =
                selectedTag.isEmpty ||
                entry.tags.contains { normalisedTag($0) == selectedTag }

            let matchesDate =
                !useDateFilter || overlapsSelectedDates(entry)

            return matchesMood && matchesTag && matchesDate
        }

        return JournalTheme.sorted(
            filtered,
            newestFirst: newestFirst
        )
    }

    var body: some View {
        let results = matchingEntries

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    JournalPageHeader(
                        eyebrow: "Look back",
                        title: "Find a memory",
                        subtitle: "A word, a feeling, a moment."
                    )

                    searchField
                    filterControls

                    if showFilters {
                        filterPanel
                    }

                    resultsHeader(count: results.count)
                    resultsContent(results)
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background {
                JournalBackground()
            }
            .toolbar(.hidden, for: .navigationBar)
            .tabTopBar()
        }
        .tint(JournalTheme.accent)
        .sheet(item: $detailEntry) { entry in
            EntryDetailView(entry: entry)
                .environmentObject(store)
        }
        .onChange(of: fromDate) { _, newDate in
            if toDate < newDate {
                toDate = newDate
            }
        }
        .onChange(of: availableTags) { _, tags in
            if !selectedTag.isEmpty && !tags.contains(selectedTag) {
                selectedTag = ""
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(JournalTheme.accent)

            TextField("Search your journal…", text: $query)
                .font(.system(.body, design: .rounded))
                .textFieldStyle(.plain)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .accessibilityLabel("Search journal entries")

            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Clear search text")
            }
        }
        .padding(17)
        .journalSurface(radius: 19)
    }

    private var filterControls: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                filterButton
                Spacer()
                resetButton
            }

            VStack(alignment: .leading, spacing: 8) {
                filterButton
                resetButton
            }
        }
    }

    private var filterButton: some View {
        Button {
            showFilters.toggle()
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "line.3.horizontal.decrease")
                Text("Filters")

                if activeFilterCount > 0 {
                    Text("\(activeFilterCount)")
                        .font(.caption.bold())
                }

                Image(
                    systemName: showFilters
                        ? "chevron.up"
                        : "chevron.down"
                )
                .font(.caption2.weight(.semibold))
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(.thinMaterial, in: Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(JournalTheme.accent)
        .accessibilityLabel("Filters")
        .accessibilityValue(showFilters ? "Expanded" : "Collapsed")
    }

    @ViewBuilder
    private var resetButton: some View {
        if canReset {
            Button("Reset", action: resetSearch)
                .font(.subheadline.weight(.medium))
        }
    }

    private var filterPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("NARROW YOUR SEARCH")
                .font(.caption2.weight(.bold))
                .tracking(1.5)
                .foregroundStyle(.secondary)

            HStack {
                Label("Mood", systemImage: "face.smiling")
                Spacer()

                Picker("Mood", selection: $selectedMood) {
                    Text("All moods").tag("")

                    ForEach(Emotion.allCases) { emotion in
                        Text("\(emotion.rawValue) \(emotion.name)")
                            .tag(emotion.rawValue)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
            .font(.subheadline)

            Divider()

            HStack {
                Label("Tag", systemImage: "number")
                Spacer()

                Picker("Tag", selection: $selectedTag) {
                    Text("All tags").tag("")

                    ForEach(availableTags, id: \.self) { tag in
                        Text("#\(tag)").tag(tag)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
            .font(.subheadline)

            Text(
                "Choose an automatically found topic, activity, person, or place."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)

            Divider()

            Toggle(isOn: $useDateFilter) {
                Label("Date range", systemImage: "calendar")
                    .font(.subheadline)
            }

            if useDateFilter {
                DatePicker(
                    "From",
                    selection: $fromDate,
                    displayedComponents: .date
                )

                DatePicker(
                    "To",
                    selection: $toDate,
                    in: fromDate...,
                    displayedComponents: .date
                )

                Text("Includes entries overlapping these dates.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .journalSurface(radius: 22)
    }

    private func resultsHeader(count: Int) -> some View {
        HStack {
            Text(
                "\(count) " +
                (count == 1 ? "memory found" : "memories found")
            )
            .font(
                .system(
                    .subheadline,
                    design: .rounded,
                    weight: .semibold
                )
            )

            Spacer()

            Menu {
                Picker("Result order", selection: $newestFirst) {
                    Text("Newest first").tag(true)
                    Text("Oldest first").tag(false)
                }
            } label: {
                Label(
                    newestFirst ? "Newest" : "Oldest",
                    systemImage: "arrow.up.arrow.down"
                )
                .font(.caption.weight(.medium))
                .padding(.vertical, 8)
            }
            .accessibilityLabel("Sort search results")
        }
    }

    @ViewBuilder
    private func resultsContent(
        _ results: [JournalEntry]
    ) -> some View {
        if store.entries.isEmpty {
            JournalEmptyState(
                symbol: "book.closed",
                title: "Your memories will live here",
                message: "Tap + to add your first journal entry."
            )
        } else if results.isEmpty {
            VStack(spacing: 14) {
                JournalEmptyState(
                    symbol: "magnifyingglass",
                    title: "No memories found",
                    message: "Try another word, mood, tag, or date."
                )

                Button("Clear search and filters") {
                    resetSearch()
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
            }
        } else {
            LazyVStack(spacing: 18) {
                ForEach(results) { entry in
                    JournalTimelineCard(entry: entry) {
                        detailEntry = entry
                    }
                }
            }
        }
    }

    private func normalisedTag(_ tag: String) -> String {
        tag.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }

    private func overlapsSelectedDates(
        _ entry: JournalEntry
    ) -> Bool {
        let filterStart = calendar.startOfDay(for: fromDate)
        let filterEnd = calendar.startOfDay(for: toDate)

        let entryStart = calendar.startOfDay(
            for: min(entry.startDate, entry.endDate)
        )

        let entryEnd = calendar.startOfDay(
            for: max(entry.startDate, entry.endDate)
        )

        return entryStart <= filterEnd && entryEnd >= filterStart
    }

    private func resetSearch() {
        query = ""
        selectedMood = ""
        selectedTag = ""
        useDateFilter = false
        newestFirst = true

        let today = calendar.startOfDay(for: Date())
        fromDate = today
        toDate = today
    }
}

#Preview("iPhone 17 Pro", traits: .fixedLayout(width: 402, height: 874)) {
    SearchView()
        .environmentObject(JournalStore())
}
