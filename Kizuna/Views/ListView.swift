import SwiftUI

struct ListView: View {
    @EnvironmentObject var store: JournalStore

    @State private var newestFirst = true
    @State private var editing: JournalEntry?
    @State private var pendingDeletion: JournalEntry?
    @State private var showDeleteConfirmation = false
    

    private var sortedEntries: [JournalEntry] {
        JournalTheme.sorted(
            store.entries,
            newestFirst: newestFirst
        )
    }

    var body: some View {
        NavigationStack {
            List {
                header
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(
                        EdgeInsets(
                            top: 20,
                            leading: 20,
                            bottom: 16,
                            trailing: 20
                        )
                    )

                if store.entries.isEmpty {
                    JournalEmptyState(
                        symbol: "leaf",
                        title: "Your story starts here",
                        message: "Tap + to capture your first moment."
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(
                        EdgeInsets(
                            top: 8,
                            leading: 20,
                            bottom: 8,
                            trailing: 20
                        )
                    )
                } else {
                    ForEach(sortedEntries) { entry in
                        Button {
                            editing = entry
                        } label: {
                            JournalTimelineCard(entry: entry)
                        }
                        .buttonStyle(.plain)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(
                            EdgeInsets(
                                top: 8,
                                leading: 20,
                                bottom: 8,
                                trailing: 20
                            )
                        )
                        .swipeActions(
                            edge: .trailing,
                            allowsFullSwipe: false
                        ) {
                            Button(role: .destructive) {
                                pendingDeletion = entry
                                showDeleteConfirmation = true
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background {
                JournalBackground()
            }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: 100)
            }
        }
        .tint(JournalTheme.accent)
        .sheet(item: $editing) { entry in
            AddEntryView(existing: entry)
                .environmentObject(store)
        }
        .alert(
            "Delete this memory?",
            isPresented: $showDeleteConfirmation
        ) {
            Button("Cancel", role: .cancel) {
                pendingDeletion = nil
            }

            Button("Delete", role: .destructive) {
                if let entry = pendingDeletion {
                    store.delete(entry)
                }

                pendingDeletion = nil
            }
        } message: {
            Text("This entry will be removed from your journal.")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 20) {
            JournalPageHeader(
                eyebrow: "Your journal",
                title: "Timeline",
                subtitle: "Little moments, kept close."
            )

            HStack {
                Label(
                    "\(store.entries.count) " +
                    (store.entries.count == 1 ? "memory" : "memories"),
                    systemImage: "sparkles"
                )
                .font(.caption.weight(.medium))
                .foregroundStyle(JournalTheme.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.thinMaterial, in: Capsule())

                Spacer()

                Menu {
                    Picker("Entry order", selection: $newestFirst) {
                        Text("Newest first").tag(true)
                        Text("Oldest first").tag(false)
                    }
                } label: {
                    Label(
                        newestFirst ? "Newest first" : "Oldest first",
                        systemImage: "arrow.up.arrow.down"
                    )
                    .font(.caption.weight(.medium))
                    .foregroundStyle(JournalTheme.accent)
                    .padding(.vertical, 10)
                }
                .accessibilityLabel("Sort entries")
            }
        }
    }
}
