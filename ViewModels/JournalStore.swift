//
//  JournalStore.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import Foundation
import Combine

final class JournalStore: ObservableObject {
    @Published var entries: [JournalEntry] = []
    @Published var selectedDate: Date = Date()

    private let key = "journal_entries_v1"

    init() { load() }

    // MARK: - CRUD

    func add(_ entry: JournalEntry) {
        entries.append(entry)
        entries.sort { $0.startDate > $1.startDate }
        save()
    }

    func update(_ entry: JournalEntry) {
        if let idx = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[idx] = entry
            save()
        }
    }

    func delete(_ entry: JournalEntry) {
        entries.removeAll { $0.id == entry.id }
        save()
    }

    // MARK: - Queries

    func entries(on date: Date) -> [JournalEntry] {
        let cal = Calendar.current
        return entries.filter { cal.isDate($0.startDate, inSameDayAs: date) }
    }

    func entries(inMonth month: Date) -> [JournalEntry] {
        let cal = Calendar.current
        return entries.filter {
            cal.isDate($0.startDate, equalTo: month, toGranularity: .month)
        }
    }

    /// "Memories" — entries from past months grouped by month
    var memoriesByMonth: [(String, [JournalEntry])] {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        let grouped = Dictionary(grouping: entries) {
            f.string(from: $0.startDate)
        }
        return grouped.sorted { $0.key > $1.key }
    }

    var todayEntries: [JournalEntry] { entries(on: Date()) }

    func search(_ query: String) -> [JournalEntry] {
        guard !query.isEmpty else { return entries }
        let q = query.lowercased()
        return entries.filter {
            $0.text.lowercased().contains(q) ||
            $0.tag1.lowercased().contains(q) ||
            $0.tag2.lowercased().contains(q) ||
            $0.emotion.name.lowercased().contains(q)
        }
    }

    // MARK: - Persistence

    private func save() {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([JournalEntry].self, from: data)
        else { return }
        entries = decoded.sorted { $0.startDate > $1.startDate }
    }
}
