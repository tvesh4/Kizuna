//
//  HomeView.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: JournalStore
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {

                    // Header
                    HStack {
                        Text("Home")
                            .font(.largeTitle.bold())
                        Spacer()
                        Button { showSettings = true } label: {
                            Image(systemName: "gearshape")
                                .font(.title2)
                                .foregroundStyle(.purple)
                                .padding(8)
                                .background(Circle().stroke(Color.purple.opacity(0.5), lineWidth: 2))
                        }
                    }

                    // "Today" section — emotion color glow around photo
                    SectionHeader("Today")
                    if store.todayEntries.isEmpty {
                        emptyToday
                    } else {
                        ForEach(store.todayEntries) { entry in
                            EntryRowView(entry: entry, large: true)
                        }
                    }

                    // "Memories" section — grouped by month
                    SectionHeader("Memories")
                    if store.entries.isEmpty {
                        Text("No memories yet — add your first entry.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.memoriesByMonth, id: \.0) { month, entries in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(month)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(entries) { e in
                                            MemoryCard(entry: e)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 100)
            }
            .background(Color(.systemGroupedBackground))
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
    }

    private var emptyToday: some View {
        VStack(spacing: 8) {
            Text("🌱")
                .font(.system(size: 40))
            Text("No entry for today yet")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("Tap + to start journaling")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
        )
    }
}

struct SectionHeader: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        Text(title)
            .font(.title2.bold())
            .padding(.top, 8)
    }
}

struct MemoryCard: View {
    let entry: JournalEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let data = entry.photoData, let ui = UIImage(data: data) {
                Image(uiImage: ui)
                    .resizable().scaledToFill()
                    .frame(width: 150, height: 110)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(entry.emotion.color)
                    .frame(width: 150, height: 110)
                    .overlay(Text(entry.emotion.rawValue).font(.system(size: 40)))
            }
            Text(entry.startDate.formatted(date: .abbreviated, time: .omitted))
                .font(.caption.weight(.semibold))
            Text(entry.text.isEmpty ? "No text" : entry.text)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(width: 150)
    }
}
