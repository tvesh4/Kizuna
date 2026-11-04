import SwiftUI

struct CalendarView: View {
    @EnvironmentObject var store: JournalStore

    @State private var month = Date()
    @State private var selectedDate = Date()
    @State private var showSettings = false
    @State private var editing: JournalEntry?

    @AppStorage("useEmotionColors")
    private var useEmotionColors = true

    private let calendar = Calendar.current

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: 4),
        count: 7
    )

    // MARK: - Derived dates

    private var monthStart: Date {
        calendar.dateInterval(of: .month, for: month)?.start
            ?? calendar.startOfDay(for: month)
    }

    private var monthEntries: [JournalEntry] {
        store.entries(inMonth: month)
    }

    /// Entries that START on the selected date (used for the day list below).
    private var selectedEntries: [JournalEntry] {
        JournalTheme.sorted(entriesStarting(on: selectedDate))
    }

    // MARK: - Weekday header

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let offset = calendar.firstWeekday - 1
        return Array(symbols[offset...]) + Array(symbols[..<offset])
    }

    // MARK: - Days grid

    private var days: [Date] {
        guard let dayRange = calendar.range(
            of: .day,
            in: .month,
            for: monthStart
        ) else {
            return []
        }

        let weekday = calendar.component(.weekday, from: monthStart)
        let leading = (weekday - calendar.firstWeekday + 7) % 7

        let occupiedCells = leading + dayRange.count
        let totalCells = ((occupiedCells + 6) / 7) * 7

        return (0..<totalCells).compactMap { index in
            calendar.date(
                byAdding: .day,
                value: index - leading,
                to: monthStart
            )
        }
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(alignment: .top) {
                        JournalPageHeader(
                            eyebrow: "Day by day",
                            title: "Calendar",
                            subtitle: "Every day holds a little story."
                        )

                        JournalSettingsButton {
                            showSettings = true
                        }
                    }

                    calendarPanel
                    selectedDaySection
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 110)
            }
            .background {
                JournalBackground()
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .tint(JournalTheme.accent)
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(item: $editing) { entry in
            AddEntryView(existing: entry)
                .environmentObject(store)
        }
    }

    // MARK: - Calendar panel

    private var calendarPanel: some View {
        VStack(spacing: 20) {
            monthNavigation

            HStack {
                Label(
                    "\(monthEntries.count) " +
                    (monthEntries.count == 1 ? "memory" : "memories"),
                    systemImage: "sparkles"
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                Spacer()

                Button("Today") {
                    let today = Date()
                    month = today
                    selectedDate = today
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background {
                    Capsule()
                        .fill(JournalTheme.accent.opacity(0.09))
                }
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(weekdaySymbols.indices, id: \.self) { index in
                    Text(weekdaySymbols[index])
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 8)
                }

                ForEach(days, id: \.self) { date in
                    let covering = entriesCovering(date)
                    dayButton(
                        date,
                        entries: covering,
                        rangeStyle: rangeStyle(for: date, covering: covering)
                    )
                }
            }

            HStack(spacing: 7) {
                Circle()
                    .fill(JournalTheme.accent)
                    .frame(width: 6, height: 6)

                Text("Dots mark saved entries · bands span multi-day entries")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Spacer()
            }
        }
        .padding(18)
        .journalSurface(radius: 28)
    }

    // MARK: - Month navigation

    private var monthNavigation: some View {
        HStack(spacing: 8) {
            Button {
                shiftMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background {
                        Circle()
                            .fill(JournalTheme.accent.opacity(0.07))
                    }
            }
            .accessibilityLabel("Previous month")

            Spacer(minLength: 0)

            Text(month.formatted(.dateTime.month(.wide).year()))
                .font(
                    .system(
                        .headline,
                        design: .rounded,
                        weight: .bold
                    )
                )
                .multilineTextAlignment(.center)

            Spacer(minLength: 0)

            Button {
                shiftMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background {
                        Circle()
                            .fill(JournalTheme.accent.opacity(0.07))
                    }
            }
            .accessibilityLabel("Next month")
        }
    }

    // MARK: - Day button

    private func dayButton(
        _ date: Date,
        entries: [JournalEntry],
        rangeStyle: DayRangeStyle
    ) -> some View {
        let isSelected = calendar.isDate(
            date,
            inSameDayAs: selectedDate
        )

        let isToday = calendar.isDateInToday(date)

        let isCurrentMonth = calendar.isDate(
            date,
            equalTo: month,
            toGranularity: .month
        )

        return Button {
            selectedDate = date

            if !isCurrentMonth {
                month = date
            }
        } label: {
            VStack(spacing: 6) {
                Text("\(calendar.component(.day, from: date))")
                    .font(
                        .system(
                            .subheadline,
                            design: .rounded,
                            weight: isSelected || isToday
                                ? .bold
                                : .regular
                        )
                    )
                    .foregroundStyle(
                        isCurrentMonth
                            ? Color.primary
                            : Color.secondary
                    )

                HStack(spacing: 3) {
                    ForEach(entries.prefix(3)) { entry in
                        Circle()
                            .fill(
                                useEmotionColors
                                    ? entry.emotion.color
                                    : JournalTheme.accent.opacity(0.55)
                            )
                            .frame(width: 6, height: 6)
                    }
                }
                .frame(height: 6)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            // Selected day wins over range band
            .background {
                ZStack {
                    if isSelected {
                        JournalFeatureGradient()
                            .clipShape(
                                RoundedRectangle(cornerRadius: 13)
                            )
                    } else {
                        rangeBackground(
                            for: rangeStyle,
                            covering: entries
                        )
                    }
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .stroke(
                        isToday
                            ? JournalTheme.accent.opacity(0.65)
                            : Color.clear,
                        lineWidth: 1.5
                    )
            }
            .contentShape(
                RoundedRectangle(cornerRadius: 13)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            date.formatted(date: .complete, time: .omitted)
        )
        .accessibilityValue(
            "\(entries.count) " +
            (entries.count == 1 ? "entry" : "entries") +
            (isSelected ? ", selected" : "") +
            (isToday ? ", today" : "")
        )
    }

    // MARK: - Selected day list

    private var selectedDaySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(
                        selectedDate.formatted(
                            .dateTime.month(.wide).day()
                        )
                    )
                    .font(
                        .system(
                            .title2,
                            design: .rounded,
                            weight: .bold
                        )
                    )

                    Text(
                        selectedDate.formatted(
                            .dateTime.weekday(.wide).year()
                        )
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }

                Spacer()

                Text("\(selectedEntries.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(JournalTheme.accent)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(.thinMaterial, in: Capsule())
            }

            if selectedEntries.isEmpty {
                JournalEmptyState(
                    symbol: "cloud.sun",
                    title: "A little space for a memory",
                    message:
                        "No entries start on this day. Tap + and " +
                        "choose this date to add one."
                )
            } else {
                ForEach(selectedEntries) { entry in
                    Button {
                        editing = entry
                    } label: {
                        JournalTimelineCard(entry: entry)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Month shifting

    private func shiftMonth(_ delta: Int) {
        guard let newMonth = calendar.date(
            byAdding: .month,
            value: delta,
            to: monthStart
        ) else {
            return
        }

        month = newMonth
        selectedDate = newMonth
    }

    // MARK: - Multi-day helpers

    /// All entries whose date range contains `date` (inclusive).
    private func entriesCovering(_ date: Date) -> [JournalEntry] {
        let day = calendar.startOfDay(for: date)
        return store.entries.filter { entry in
            let start = calendar.startOfDay(for: entry.startDate)
            let end   = calendar.startOfDay(for: entry.endDate)
            return day >= start && day <= end
        }
    }

    /// Entries that START on `date` (used for the day list).
    private func entriesStarting(on date: Date) -> [JournalEntry] {
        store.entries(on: date)
    }

    private enum DayRangeStyle {
        case none
        case single
        case start
        case middle
        case end
        case startAndEnd
    }

    /// Works out how `date` participates in any multi-day entry range.
    /// If several multi-day entries overlap, we use the widest one so the
    /// band stays visually continuous.
    private func rangeStyle(
        for date: Date,
        covering: [JournalEntry]
    ) -> DayRangeStyle {
        guard !covering.isEmpty else { return .none }

        let day = calendar.startOfDay(for: date)

        let multiDay = covering.filter {
            calendar.startOfDay(for: $0.startDate)
                != calendar.startOfDay(for: $0.endDate)
        }

        guard let widest = multiDay.max(by: { lhs, rhs in
            let lDays = calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: lhs.startDate),
                to: calendar.startOfDay(for: lhs.endDate)
            ).day ?? 0

            let rDays = calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: rhs.startDate),
                to: calendar.startOfDay(for: rhs.endDate)
            ).day ?? 0

            return lDays < rDays
        }) else {
            return .single
        }

        let start = calendar.startOfDay(for: widest.startDate)
        let end   = calendar.startOfDay(for: widest.endDate)

        if start == end { return .single }
        if day == start && day == end { return .startAndEnd }
        if day == start { return .start }
        if day == end   { return .end }
        return .middle
    }

    /// Draws the multi-day band behind the day content.
    @ViewBuilder
    private func rangeBackground(
        for style: DayRangeStyle,
        covering entries: [JournalEntry]
    ) -> some View {
        let tint: Color = {
            // Prefer the widest multi-day entry's colour.
            if let multi = entries.first(where: {
                calendar.startOfDay(for: $0.startDate)
                    != calendar.startOfDay(for: $0.endDate)
            }) {
                return useEmotionColors
                    ? multi.emotion.color
                    : JournalTheme.accent.opacity(0.25)
            }
            if let first = entries.first {
                return useEmotionColors
                    ? first.emotion.color.opacity(0.85)
                    : JournalTheme.accent.opacity(0.25)
            }
            return .clear
        }()

        switch style {
        case .none:
            Color.clear

        case .single, .startAndEnd:
            RoundedRectangle(cornerRadius: 13)
                .fill(tint)
                .padding(.vertical, 6)

        case .start:
            UnevenRoundedRectangle(
                topLeadingRadius: 13,
                bottomLeadingRadius: 13,
                bottomTrailingRadius: 0,
                topTrailingRadius: 0
            )
            .fill(tint)
            .padding(.vertical, 6)
            .padding(.trailing, -4)

        case .middle:
            Rectangle()
                .fill(tint)
                .padding(.vertical, 6)
                .padding(.horizontal, -4)

        case .end:
            UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 13,
                topTrailingRadius: 13
            )
            .fill(tint)
            .padding(.vertical, 6)
            .padding(.leading, -4)
        }
    }
}
