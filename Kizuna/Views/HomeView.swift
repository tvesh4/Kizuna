import SwiftUI
import UIKit
import MapKit 

struct HomeView: View {
    @EnvironmentObject var store: JournalStore

    @State private var showSettings = false
    @State private var editing: JournalEntry?

    private let calendar = Calendar.current

    private struct MemoryMonth: Identifiable {
        let date: Date
        let entries: [JournalEntry]

        var id: Date { date }
    }

    private var todayEntries: [JournalEntry] {
        JournalTheme.sorted(store.todayEntries)
    }

    private var memoryMonths: [MemoryMonth] {
        let grouped = Dictionary(grouping: store.entries) { entry in
            calendar.dateInterval(
                of: .month,
                for: entry.startDate
            )?.start ?? calendar.startOfDay(for: entry.startDate)
        }

        return grouped.map { item in
            MemoryMonth(
                date: item.key,
                entries: JournalTheme.sorted(item.value)
            )
        }
        .sorted { $0.date > $1.date }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack(alignment: .top) {
                        JournalPageHeader(
                            eyebrow: "Kizuna",
                            title: "Home",
                            subtitle: "Your little world, all in one place."
                        )

                        JournalSettingsButton {
                            showSettings = true
                        }
                    }

                    welcomeCard
                    todaySection
                    memoriesSection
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

    private var welcomeCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label(
                Date().formatted(
                    .dateTime.weekday(.wide).month(.abbreviated).day()
                ),
                systemImage: "sun.horizon"
            )
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)

            Text("Make room for\nsmall moments.")
                .font(
                    .system(
                        .largeTitle,
                        design: .rounded,
                        weight: .bold
                    )
                )
                .fixedSize(horizontal: false, vertical: true)

            Text("A thought, a feeling, a photo.\nKeep a little piece of today.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineSpacing(4)

            Label(
                "\(store.entries.count) " +
                (store.entries.count == 1
                    ? "memory collected"
                    : "memories collected"),
                systemImage: "book.closed"
            )
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .background(.thinMaterial, in: Capsule())
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            JournalFeatureGradient()
        }
        .clipShape(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.3), lineWidth: 1)
        }
    }

    private var todaySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionHeader("Today")

                Spacer()

                Text("\(todayEntries.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(JournalTheme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.thinMaterial, in: Capsule())
            }

            if todayEntries.isEmpty {
                JournalEmptyState(
                    symbol: "leaf",
                    title: "A fresh page awaits",
                    message: "Tap + to save a moment from today."
                )
            } else {
                ForEach(todayEntries) { entry in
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

    private var memoriesSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                SectionHeader("Memories")

                Text("Little chapters of your life.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if memoryMonths.isEmpty {
                Text("Your saved moments will appear here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .journalSurface()
            } else {
                ForEach(memoryMonths) { group in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(
                                group.date.formatted(
                                    .dateTime.month(.wide).year()
                                )
                            )
                            .font(
                                .system(
                                    .subheadline,
                                    design: .rounded,
                                    weight: .semibold
                                )
                            )

                            Spacer()

                            Text("\(group.entries.count)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: 14) {
                                ForEach(group.entries) { entry in
                                    Button {
                                        editing = entry
                                    } label: {
                                        MemoryCard(entry: entry)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 6)
                        }
                    }
                }
            }
        }
    }
}

struct SectionHeader: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(
                .system(
                    .title2,
                    design: .rounded,
                    weight: .bold
                )
            )
            .foregroundStyle(.primary)
    }
}

struct MemoryCard: View {
    let entry: JournalEntry

    @AppStorage("useEmotionColors")
    private var useEmotionColors = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            preview

            VStack(alignment: .leading, spacing: 7) {
                Text(
                    entry.startDate.formatted(
                        .dateTime.month(.abbreviated).day()
                    )
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

                Text(entry.text.isEmpty ? "A captured moment" : entry.text)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .frame(
                        maxWidth: .infinity,
                        minHeight: 38,
                        alignment: .topLeading
                    )

                Text("\(entry.emotion.rawValue) \(entry.emotion.name)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 2)
        }
        .padding(12)
        .frame(width: 190, alignment: .leading)
        .journalSurface(radius: 22)
    }

    private var preview: some View {
        ZStack {
            if let data = entry.photoData,
               let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 166, height: 130)
                    .clipped()
            } else {
                JournalFeatureGradient()

                if useEmotionColors {
                    entry.emotion.color.opacity(0.35)
                }

                Text(entry.emotion.rawValue)
                    .font(.system(size: 44))
            }
        }
        .frame(width: 166, height: 130)
        .clipShape(
            RoundedRectangle(cornerRadius: 15)
        )
        .accessibilityLabel(
            entry.hasPhoto ? "Journal photo" : entry.emotion.name
        )
    }
}
struct AllEntriesMapView: View {
    @EnvironmentObject var store: JournalStore

    var body: some View {
        Map {
            ForEach(store.entries.filter { $0.hasLocation }) { entry in
                if let coord = entry.coordinate {
                    Marker(
                        entry.locationName ?? entry.emotion.name,
                        coordinate: coord
                    )
                    .tint(entry.emotion.color)
                }
            }
        }
    }
}
