import SwiftUI

struct MemoriesView: View {
    @EnvironmentObject var store: JournalStore

    @State private var detailEntry: JournalEntry?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    JournalPageHeader(
                        eyebrow: "Kizuna",
                        title: "Memories",
                        subtitle: "Wander back through your little world."
                    )

                    statsSection

                    MemoryDreamscape(entries: store.entries) { entry in
                        detailEntry = entry
                    }

                    discoverySection
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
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
    }

    private var discoverySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                // Avoid immediately reopening the currently selected entry.
                let otherEntries = store.entries.filter {
                    $0.id != detailEntry?.id
                }

                detailEntry = otherEntries.randomElement()
                    ?? store.entries.randomElement()
            } label: {
                Label(
                    "Rediscover a moment",
                    systemImage: "shuffle"
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .journalSurface(radius: 18)
            }
            .buttonStyle(.plain)
            .disabled(store.entries.isEmpty)

            NavigationLink {
                MoodGardenView()
                    .environmentObject(store)
            } label: {
                Label(
                    "Visit your mood garden",
                    systemImage: "leaf.fill"
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .journalSurface(radius: 18)
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(JournalTheme.accent)
    }

    /// Every calendar day covered by any entry's range, counted once.
    private var daysJournaled: Int {
        let calendar = Calendar.current
        var days = Set<Date>()

        for entry in store.entries {
            let start = calendar.startOfDay(for: entry.startDate)
            let end = max(
                start,
                calendar.startOfDay(for: entry.endDate)
            )
            var day = start

            while day <= end {
                days.insert(day)

                guard let next = calendar.date(
                    byAdding: .day,
                    value: 1,
                    to: day
                ) else {
                    break
                }

                day = next
            }
        }

        return days.count
    }

    private var statsSection: some View {
        HStack(spacing: 14) {
            statBox(
                value: store.entries.count,
                label: store.entries.count == 1
                    ? "memory\ncollected"
                    : "memories\ncollected"
            )

            statBox(
                value: daysJournaled,
                label: daysJournaled == 1
                    ? "day\njournaled"
                    : "days\njournaled"
            )
        }
    }

    private func statBox(value: Int, label: String) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: 8) {
            Text("\(value)")
                .font(
                    .system(
                        size: 72,
                        weight: .bold,
                        design: .rounded
                    )
                )
                .foregroundStyle(JournalTheme.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            Text(label)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize()
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .journalSurface(radius: 22)
        .accessibilityElement(children: .combine)
    }
}

#Preview("iPhone 17 Pro", traits: .fixedLayout(width: 402, height: 874)) {
    MemoriesView()
        .environmentObject(JournalStore())
}
