//
//  JournalStore.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import Foundation
import Combine
import Network

@MainActor
final class JournalStore: ObservableObject {
    @Published var entries: [JournalEntry] = []
    @Published var selectedDate: Date = Date()
    @Published private(set) var syncStatus = "Off"
    @Published private(set) var syncError: String?
    @Published private(set) var lastSyncDate: Date?
    @Published private(set) var persistenceError: String?

    private let key = "journal_entries_v1"
    private let deletionsKey = "journal_entry_deletions_v1"
    private let pathMonitor = NWPathMonitor()
    private let pathQueue = DispatchQueue(label: "JournalStore.NetworkPath")
    private var networkPath: NWPath?
    private var deletedEntries: [UUID: Date] = [:]
    private var syncEnabled = false
    private var wifiOnlySync = true
    private var syncTask: Task<Void, Never>?
    private var syncIdentifier: UUID?
    private var revision = 0

    init() {
        load()
        lastSyncDate = UserDefaults.standard.object(forKey: "journal_last_sync_v1") as? Date
        pathMonitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                self?.networkPath = path
                self?.startSyncIfNeeded()
            }
        }
        pathMonitor.start(queue: pathQueue)
    }

    // MARK: - CRUD

    func add(_ entry: JournalEntry) {
        var entry = applyingAutomaticTags(to: entry)
        entry.modifiedAt = Date()
        deletedEntries.removeValue(forKey: entry.id)
        entries.append(entry)
        entries.sort { $0.startDate > $1.startDate }
        revision += 1
        save()
        startSyncIfNeeded()
    }

    func update(_ entry: JournalEntry) {
        if let idx = entries.firstIndex(where: { $0.id == entry.id }) {
            var updatedEntry = applyingAutomaticTags(to: entry)
            updatedEntry.modifiedAt = Date()
            entries[idx] = updatedEntry
            revision += 1
            save()
            startSyncIfNeeded()
        }
    }

    func delete(_ entry: JournalEntry) {
        entries.removeAll { $0.id == entry.id }
        deletedEntries[entry.id] = Date()
        revision += 1
        save()
        startSyncIfNeeded()
    }

    func configureCloudSync(enabled: Bool, wifiOnly: Bool) {
        syncEnabled = enabled
        wifiOnlySync = wifiOnly
        guard enabled else {
            cancelSync(status: "Off")
            syncError = nil
            return
        }
        startSyncIfNeeded()
    }

    func syncNow() {
        startSyncIfNeeded()
    }

    var mediaStorageBytes: Int64 {
        entries.reduce(Int64.zero) { total, entry in
            let photoBytes = Int64(entry.photoData?.count ?? 0)
            let drawingBytes = Int64(entry.drawingData?.count ?? 0)
            let roomMapBytes = Int64(entry.arWorldMapData?.count ?? 0)
            let voiceBytes = entry.voiceMemoURL
                .flatMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize }
                .map(Int64.init) ?? 0
            return total + photoBytes + drawingBytes + roomMapBytes + voiceBytes
        }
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
            ($0.title?.lowercased().contains(q) ?? false) ||
            $0.tags.contains { $0.lowercased().contains(q) } ||
            $0.emotion.name.lowercased().contains(q) ||
            ($0.secondaryEmotion?.name.lowercased().contains(q) ?? false)
        }
    }

    // MARK: - Persistence

    private func save() {
        do {
            let data = try JSONEncoder().encode(entries)
            UserDefaults.standard.set(data, forKey: key)
            UserDefaults.standard.set(
                Dictionary(uniqueKeysWithValues: deletedEntries.map {
                    ($0.key.uuidString, $0.value)
                }),
                forKey: deletionsKey
            )
            persistenceError = nil
        } catch {
            persistenceError = error.localizedDescription
        }
    }

    private func load() {
        var needsSave = false
        if let data = UserDefaults.standard.data(forKey: key) {
            do {
                let decoded = try JSONDecoder().decode([JournalEntry].self, from: data)
                let taggedEntries = decoded.map(applyingAutomaticTags)
                needsSave = zip(decoded, taggedEntries).contains {
                    $0.0.tags != $0.1.tags
                        || $0.0.autoTags != $0.1.autoTags
                        || $0.0.languageCode != $0.1.languageCode
                }
                entries = taggedEntries.sorted { $0.startDate > $1.startDate }
            } catch {
                persistenceError = error.localizedDescription
            }
        }
        let storedDeletions = UserDefaults.standard.dictionary(forKey: deletionsKey) ?? [:]
        deletedEntries = storedDeletions.reduce(into: [:]) { result, item in
            guard let id = UUID(uuidString: item.key), let date = item.value as? Date else { return }
            result[id] = date
        }
        if needsSave {
            save()
        }
    }

    private func applyingAutomaticTags(to entry: JournalEntry) -> JournalEntry {
        var updatedEntry = entry
        let manualTags = entry.tags.filter { tag in
            !entry.autoTags.contains {
                $0.caseInsensitiveCompare(tag) == .orderedSame
            }
        }
        let languageCode = AutomaticTagger.languageCode(
            title: entry.title,
            text: entry.text
        )
        let generatedTags = AutomaticTagger.tags(
            title: entry.title,
            text: entry.text,
            locationName: entry.locationName,
            languageCode: languageCode
        )

        updatedEntry.autoTags = generatedTags
        updatedEntry.languageCode = languageCode
        updatedEntry.tags = uniqueTags(manualTags + generatedTags)
        return updatedEntry
    }

    private func uniqueTags(_ tags: [String]) -> [String] {
        var seen = Set<String>()
        return tags.filter {
            seen.insert($0.lowercased()).inserted
        }
    }

    private func startSyncIfNeeded() {
        guard syncEnabled else { return }
        guard let networkPath, networkPath.status == .satisfied else {
            cancelSync(status: "Waiting for network")
            return
        }
        guard !wifiOnlySync || networkPath.usesInterfaceType(.wifi) else {
            cancelSync(status: "Waiting for Wi-Fi")
            return
        }
        guard syncTask == nil else { return }

        syncStatus = "Syncing"
        syncError = nil
        let startingRevision = revision
        let taskIdentifier = UUID()
        let localEntries = entries
        let localDeletions = deletedEntries
        syncIdentifier = taskIdentifier
        syncTask = Task { [weak self] in
            guard let self else { return }
            defer {
                if self.syncIdentifier == taskIdentifier {
                    self.syncTask = nil
                    self.syncIdentifier = nil
                    if self.revision != startingRevision {
                        self.startSyncIfNeeded()
                    }
                }
            }
            do {
                let result = try await CloudKitJournalSync().synchronize(
                    entries: localEntries,
                    deletions: localDeletions
                )
                guard !Task.isCancelled else { return }
                if self.revision == startingRevision {
                    self.entries = result.entries
                        .map(self.applyingAutomaticTags)
                        .sorted { $0.startDate > $1.startDate }
                    self.deletedEntries = result.deletions
                    self.revision += 1
                    self.save()
                    self.lastSyncDate = Date()
                    UserDefaults.standard.set(self.lastSyncDate, forKey: "journal_last_sync_v1")
                    self.syncStatus = "Up to date"
                } else {
                    self.syncStatus = "Syncing changes"
                }
            } catch {
                guard !Task.isCancelled else { return }
                self.syncError = error.localizedDescription
                self.syncStatus = "Sync failed"
            }
        }
    }

    private func cancelSync(status: String) {
        syncIdentifier = nil
        syncTask?.cancel()
        syncTask = nil
        syncStatus = status
    }
}
