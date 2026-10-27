//
//  EntryRowView.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

struct EntryRowView: View {
    let entry: JournalEntry
    var large: Bool = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Photo / emotion block
            Group {
                if let data = entry.photoData, let ui = UIImage(data: data) {
                    Image(uiImage: ui)
                        .resizable().scaledToFill()
                } else {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(entry.emotion.color)
                        .overlay(
                            Text(entry.emotion.rawValue)
                                .font(.system(size: large ? 34 : 24))
                        )
                }
            }
            .frame(width: large ? 90 : 60, height: large ? 90 : 60)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(entry.dateRangeText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TagChip(text: entry.tag1)
                    TagChip(text: entry.tag2)
                }
                if !entry.text.isEmpty {
                    Text(entry.text)
                        .font(large ? .body : .subheadline)
                        .lineLimit(large ? 3 : 2)
                }
            }
            Spacer()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
        )
    }
}

struct TagChip: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().stroke(Color.purple.opacity(0.6), lineWidth: 1))
            .foregroundStyle(.purple)
    }
}
