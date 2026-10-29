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

    private var monthStart: Date {
        calendar.dateInterval(of: .month, for: month)?.start
            ?? calendar.startOfDay(for: month)
    }

    private var monthEntries: [JournalEntry] {
        store.entries(inMonth: month)
    }

    private var selectedEntries: [JournalEntry] {
        JournalTheme.sorted(store.entries(on: selectedDate))
    }

    private var entriesByDay: [Date: [JournalEntry]] {
        Dictionary(grouping: store.entries) {
            calendar.startOfDay(for: $0.startDate)
        }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let offset = calendar.firstWeekday - 1

        return Array(symbols[offset...])
            + Array(symbols[..<offset])
    }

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

    private var calendarPanel: some View {
        let groupedEntries = entriesByDay

        return VStack(spacing: 20) {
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
                    dayButton(
                        date,
                        entries: groupedEntries[
                            calendar.startOfDay(for: date)
                        ] ?? []
                    )
                }
            }

            HStack(spacing: 7) {
                Circle()
                    .fill(JournalTheme.accent)
                    .frame(width: 6, height: 6)

                Text("Dots mark saved entries")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Spacer()
            }
        }
        .padding(18)
        .journalSurface(radius: 28)
    }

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

    private func dayButton(
        _ date: Date,
        entries: [JournalEntry]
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
            .background {
                if isSelected {
                    JournalFeatureGradient()
                }
            }
            .clipShape(
                RoundedRectangle(cornerRadius: 13)
            )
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
            "\(entries.count) entries" +
            (isSelected ? ", selected" : "") +
            (isToday ? ", today" : "")
        )
    }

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
}
