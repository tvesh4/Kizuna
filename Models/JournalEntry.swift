//
//  JournalEntry.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import Foundation

struct JournalEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var startDate: Date
    var endDate: Date
    var emotion: Emotion
    var tag1: String = "tag1"
    var tag2: String = "tag2"
    var text: String = ""
    var photoData: Data?      // highlighted photo (with photo page)
    var voiceMemoURL: URL?
    var createdAt: Date = Date()

    // Display helpers
    var dateRangeText: String {
        let f = DateFormatter()
        f.dateFormat = "dd/MM/yy"
        return "\(f.string(from: startDate)) ~ \(f.string(from: endDate))"
    }

    var hasPhoto: Bool { photoData != nil }

    static func == (lhs: JournalEntry, rhs: JournalEntry) -> Bool {
        lhs.id == rhs.id
    }
}
