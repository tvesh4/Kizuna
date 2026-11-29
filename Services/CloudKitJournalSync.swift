import CloudKit
import Foundation

struct JournalSyncResult {
    let entries: [JournalEntry]
    let deletions: [UUID: Date]
}

struct CloudKitJournalSync {
    private let database = CKContainer.default().privateCloudDatabase
    private let recordType = "KizunaJournalEntry"

    func synchronize(
        entries: [JournalEntry],
        deletions: [UUID: Date]
    ) async throws -> JournalSyncResult {
        let accountStatus = try await CKContainer.default().accountStatus()
        guard accountStatus == .available else {
            throw SyncError.iCloudAccountUnavailable
        }

        let remoteRecords = try await fetchRecords()
        var remoteByID: [UUID: CKRecord] = [:]
        for record in remoteRecords {
            guard let id = UUID(uuidString: record.recordID.recordName) else {
                throw SyncError.invalidRecord
            }
            remoteByID[id] = record
        }

        let localByID = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        let allIDs = Set(localByID.keys)
            .union(deletions.keys)
            .union(remoteByID.keys)
        var mergedEntries: [UUID: JournalEntry] = [:]
        var mergedDeletions: [UUID: Date] = [:]
        var recordsToSave: [CKRecord] = []
        var temporaryFiles: [URL] = []
        defer { temporaryFiles.forEach { try? FileManager.default.removeItem(at: $0) } }

        for id in allIDs {
            let localEntry = localByID[id]
            let localDeletion = deletions[id]
            let localDate = localEntry?.modifiedAt ?? localDeletion
            let remoteRecord = remoteByID[id]
            let remoteDate = remoteRecord?["modifiedAt"] as? Date

            if let localDate, remoteRecord == nil || localDate > (remoteDate ?? .distantPast) {
                let record = try makeRecord(
                    id: id,
                    entry: localEntry,
                    deletionDate: localDeletion,
                    existing: remoteRecord,
                    temporaryFiles: &temporaryFiles
                )
                recordsToSave.append(record)
                if let localEntry {
                    mergedEntries[id] = localEntry
                } else {
                    mergedDeletions[id] = localDate
                }
            } else if let remoteRecord {
                let modifiedAt = remoteDate ?? .distantPast
                let isDeleted = (remoteRecord["isDeleted"] as? NSNumber)?.boolValue ?? false
                if isDeleted {
                    mergedDeletions[id] = modifiedAt
                } else {
                    let entry = try readEntry(from: remoteRecord, modifiedAt: modifiedAt)
                    mergedEntries[id] = entry
                }
            } else if let localEntry {
                let record = try makeRecord(
                    id: id,
                    entry: localEntry,
                    deletionDate: nil,
                    existing: nil,
                    temporaryFiles: &temporaryFiles
                )
                recordsToSave.append(record)
                mergedEntries[id] = localEntry
            }
        }

        for batch in recordsToSave.chunked(into: 100) {
            let result = try await database.modifyRecords(
                saving: batch,
                deleting: [],
                savePolicy: .changedKeys,
                atomically: false
            )
            guard result.saveResults.count == batch.count else {
                throw SyncError.incompleteSaveResponse
            }
            for recordResult in result.saveResults.values {
                _ = try recordResult.get()
            }
        }

        return JournalSyncResult(
            entries: Array(mergedEntries.values),
            deletions: mergedDeletions
        )
    }

    private func fetchRecords() async throws -> [CKRecord] {
        let query = CKQuery(recordType: recordType, predicate: NSPredicate(value: true))
        var page = try await database.records(matching: query)
        var records = try page.matchResults.map { try $0.1.get() }
        while let cursor = page.queryCursor {
            page = try await database.records(continuingMatchFrom: cursor)
            records.append(contentsOf: try page.matchResults.map { try $0.1.get() })
        }
        return records
    }

    private func makeRecord(
        id: UUID,
        entry: JournalEntry?,
        deletionDate: Date?,
        existing: CKRecord?,
        temporaryFiles: inout [URL]
    ) throws -> CKRecord {
        let record = existing ?? CKRecord(
            recordType: recordType,
            recordID: CKRecord.ID(recordName: id.uuidString)
        )
        if let entry {
            var payload = entry
            payload.photoData = nil
            payload.drawingData = nil
            payload.voiceMemoURL = nil
            payload.arWorldMapData = nil
            record["payload"] = try JSONEncoder().encode(payload) as CKRecordValue
            record["modifiedAt"] = entry.modifiedAt as CKRecordValue
            record["isDeleted"] = NSNumber(value: false)

            if let photoData = entry.photoData {
                let fileURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("\(id.uuidString)-photo-\(UUID().uuidString)")
                try photoData.write(to: fileURL, options: .atomic)
                temporaryFiles.append(fileURL)
                record["photoAsset"] = CKAsset(fileURL: fileURL)
            } else {
                record["photoAsset"] = nil
            }

            if let drawingData = entry.drawingData {
                let fileURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("\(id.uuidString)-drawing-\(UUID().uuidString)")
                try drawingData.write(to: fileURL, options: .atomic)
                temporaryFiles.append(fileURL)
                record["drawingAsset"] = CKAsset(fileURL: fileURL)
            } else {
                record["drawingAsset"] = nil
            }

            if let worldMapData = entry.arWorldMapData {
                let fileURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("\(id.uuidString)-room-map-\(UUID().uuidString)")
                try worldMapData.write(to: fileURL, options: .atomic)
                temporaryFiles.append(fileURL)
                record["arWorldMapAsset"] = CKAsset(fileURL: fileURL)
            } else {
                record["arWorldMapAsset"] = nil
            }

            if let voiceURL = entry.voiceMemoURL,
               FileManager.default.fileExists(atPath: voiceURL.path) {
                let fileURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("\(id.uuidString)-voice-\(UUID().uuidString).m4a")
                try FileManager.default.copyItem(at: voiceURL, to: fileURL)
                temporaryFiles.append(fileURL)
                record["voiceAsset"] = CKAsset(fileURL: fileURL)
            } else {
                record["voiceAsset"] = nil
            }
        } else if let deletionDate {
            record["payload"] = nil
            record["photoAsset"] = nil
            record["drawingAsset"] = nil
            record["arWorldMapAsset"] = nil
            record["voiceAsset"] = nil
            record["modifiedAt"] = deletionDate as CKRecordValue
            record["isDeleted"] = NSNumber(value: true)
        }
        return record
    }

    private func readEntry(from record: CKRecord, modifiedAt: Date) throws -> JournalEntry {
        guard let payload = record["payload"] as? Data else {
            throw SyncError.invalidRecord
        }
        var entry = try JSONDecoder().decode(JournalEntry.self, from: payload)
        entry.modifiedAt = modifiedAt

        if let asset = record["photoAsset"] as? CKAsset, let fileURL = asset.fileURL {
            entry.photoData = try Data(contentsOf: fileURL)
        }

        if let asset = record["drawingAsset"] as? CKAsset, let fileURL = asset.fileURL {
            entry.drawingData = try Data(contentsOf: fileURL)
        }

        if let asset = record["arWorldMapAsset"] as? CKAsset,
           let fileURL = asset.fileURL {
            entry.arWorldMapData = try Data(contentsOf: fileURL)
        } else {
            entry.arWorldMapData = nil
            entry.arAnchorIdentifier = nil
        }

        if let asset = record["voiceAsset"] as? CKAsset, let fileURL = asset.fileURL {
            let directory = try FileManager.default.url(
                for: .documentDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            .appendingPathComponent("VoiceMemos", isDirectory: true)
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            let destination = directory.appendingPathComponent("\(entry.id.uuidString).m4a")
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: fileURL, to: destination)
            entry.voiceMemoURL = destination
        } else {
            entry.voiceMemoURL = nil
        }
        return entry
    }

    private enum SyncError: LocalizedError {
        case iCloudAccountUnavailable
        case invalidRecord
        case incompleteSaveResponse

        var errorDescription: String? {
            switch self {
            case .iCloudAccountUnavailable:
                return "Sign in to an iCloud account on this device to sync journal entries."
            case .invalidRecord:
                return "A journal record in iCloud couldn't be read. No local entries were changed."
            case .incompleteSaveResponse:
                return "CloudKit didn't confirm every journal record. Sync again to retry."
            }
        }
    }
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
