//
//  SearchView.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

struct SearchView: View {
    @EnvironmentObject var store: JournalStore
    @State private var query = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Search entries, tags, emotions…", text: $query)
                        .textFieldStyle(.plain)
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(.systemGray6))
                )
                .padding()

                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(store.search(query)) { entry in
                            EntryRowView(entry: entry)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 100)
                }
            }
            .navigationTitle("Search")
        }
    }
}
