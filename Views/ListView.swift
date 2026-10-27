//
//  ListView.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

struct ListView: View {
    @EnvironmentObject var store: JournalStore
    @State private var editing: JournalEntry?

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.entries) { entry in
                    Button { editing = entry } label: {
                        EntryRowView(entry: entry)
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            store.delete(entry)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("List")
            .overlay {
                if store.entries.isEmpty {
                    ContentUnavailableView(
                        "No entries yet",
                        systemImage: "book.closed",
                        description: Text("Tap + to write your first entry.")
                    )
                }
            }
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 90) }
        }
        .sheet(item: $editing) { entry in
            AddEntryView(existing: entry)
        }
    }
}
