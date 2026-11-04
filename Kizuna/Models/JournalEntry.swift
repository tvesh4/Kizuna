//
//  JournalEntry.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import Foundation
import CoreLocation

struct JournalEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var startDate: Date
    var endDate: Date
    var emotion: Emotion
    var tag1: String = "tag1"
    var tag2: String = "tag2"
    var text: String = ""
    var photoData: Data?
    var voiceMemoURL: URL?
    var musicTrack: MusicTrack?
    var createdAt: Date = Date()

    var locationName: String?
    var latitude: Double?
    var longitude: Double?

    var dateRangeText: String {
        let f = DateFormatter()
        f.dateFormat = "dd/MM/yy"
        return "\(f.string(from: startDate)) ~ \(f.string(from: endDate))"
    }

    var hasPhoto: Bool { photoData != nil }

    var coordinate: CLLocationCoordinate2D? {
        guard let lat = latitude, let lon = longitude else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    var hasLocation: Bool { coordinate != nil }

    static func == (lhs: JournalEntry, rhs: JournalEntry) -> Bool {
        lhs.id == rhs.id
    }
}
