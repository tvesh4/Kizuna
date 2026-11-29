//
//  Emotion.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

enum Emotion: String, CaseIterable, Codable, Identifiable {
    case excited = "🤩"
    case calm = "😌"
    case love = "🥰"
    case sad = "😢"
    case angry = "😠"
    case anxious = "😰"

    var id: String { rawValue }

    /// Removed moods load as their closest replacement:
    /// "Happy" (😊) as Excited, "Neutral" (😐) as Calm.
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        if raw == "😊" {
            self = .excited
        } else if raw == "😐" {
            self = .calm
        } else if let emotion = Emotion(rawValue: raw) {
            self = emotion
        } else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Unknown emotion \(raw)")
            )
        }
    }

    var name: String {
        switch self {
        case .excited: return "Excited"
        case .calm: return "Calm"
        case .love: return "Love"
        case .sad: return "Sad"
        case .angry: return "Angry"
        case .anxious: return "Anxious"
        }
    }

    /// Background color from the prototype: "excited -> orange, angry -> red..."
    var color: Color {
        switch self {
        case .excited: return .orange.opacity(0.35)
        case .calm: return .green.opacity(0.35)
        case .love: return Color(red: 1.0, green: 0.55, blue: 0.75).opacity(0.45)
        case .sad: return .blue.opacity(0.35)
        case .angry: return Color(red: 0.7, green: 0.08, blue: 0.12).opacity(0.5)
        case .anxious: return .purple.opacity(0.35)
        }
    }

    /// Opaque version of the colour, for text.
    var textColor: Color {
        switch self {
        case .excited: return Color(red: 0.85, green: 0.45, blue: 0.0)
        case .calm: return Color(red: 0.15, green: 0.55, blue: 0.25)
        case .love: return Color(red: 0.9, green: 0.25, blue: 0.55)
        case .sad: return Color(red: 0.15, green: 0.4, blue: 0.85)
        case .angry: return Color(red: 0.7, green: 0.08, blue: 0.12)
        case .anxious: return Color(red: 0.5, green: 0.25, blue: 0.75)
        }
    }

    /// Darker shade for accessibility in dark mode
    var darkModeColor: Color {
        switch self {
        case .excited: return .orange.opacity(0.20)
        case .calm: return .green.opacity(0.20)
        case .love: return Color(red: 1.0, green: 0.55, blue: 0.75).opacity(0.28)
        case .sad: return .blue.opacity(0.20)
        case .angry: return Color(red: 0.7, green: 0.08, blue: 0.12).opacity(0.3)
        case .anxious: return .purple.opacity(0.20)
        }
    }
}
