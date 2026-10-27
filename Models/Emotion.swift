//
//  Emotion.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

enum Emotion: String, CaseIterable, Codable, Identifiable {
    case happy = "😊"
    case excited = "🤩"
    case calm = "😌"
    case neutral = "😐"
    case sad = "😢"
    case angry = "😠"
    case anxious = "😰"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .happy: return "Happy"
        case .excited: return "Excited"
        case .calm: return "Calm"
        case .neutral: return "Neutral"
        case .sad: return "Sad"
        case .angry: return "Angry"
        case .anxious: return "Anxious"
        }
    }

    /// Background color from the prototype: "happy -> yellow, angry -> red..."
    var color: Color {
        switch self {
        case .happy: return .yellow.opacity(0.35)
        case .excited: return .orange.opacity(0.35)
        case .calm: return .green.opacity(0.35)
        case .neutral: return .gray.opacity(0.25)
        case .sad: return .blue.opacity(0.35)
        case .angry: return .red.opacity(0.35)
        case .anxious: return .purple.opacity(0.35)
        }
    }

    /// Darker shade for accessibility in dark mode
    var darkModeColor: Color {
        switch self {
        case .happy: return .yellow.opacity(0.20)
        case .excited: return .orange.opacity(0.20)
        case .calm: return .green.opacity(0.20)
        case .neutral: return .gray.opacity(0.15)
        case .sad: return .blue.opacity(0.20)
        case .angry: return .red.opacity(0.20)
        case .anxious: return .purple.opacity(0.20)
        }
    }
}
