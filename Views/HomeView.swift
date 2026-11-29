import SwiftUI
import UIKit
import MapKit 

struct HomeView: View {
    @EnvironmentObject var store: JournalStore

    @State private var detailEntry: JournalEntry?

    private let calendar = Calendar.current

    private var todayEntries: [JournalEntry] {
        JournalTheme.sorted(store.todayEntries)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    JournalPageHeader(
                        eyebrow: "Kizuna",
                        title: "Today",
                        subtitle: "Your little world, all in one place."
                    )

                    welcomeCard
                    todaySection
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
                    JournalTimelineCard(entry: entry) {
                        detailEntry = entry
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

#Preview("iPhone 17 Pro", traits: .fixedLayout(width: 402, height: 874)) {
    HomeView()
        .environmentObject(JournalStore())
}
