//
//  MusicTrack.swift
//  Kizuna
//


import Foundation

struct MusicTrack: Identifiable, Hashable, Codable {
    let id: String
    let title: String
    let artist: String
    let mood: Emotion
    let audioFileName: String
    let duration: Double

    // MARK: - Sample Tracks

    static var sampleHappy: MusicTrack {
        MusicTrack(
            id: "happy_1",
            title: "Sunny Day",
            artist: "Kizuna Audio",
            mood: .happy,
            audioFileName: "happy.wav",
            duration: 5.0
        )
    }

    static var sampleCalm: MusicTrack {
        MusicTrack(
            id: "calm_1",
            title: "Morning Mist",
            artist: "Kizuna Audio",
            mood: .calm,
            audioFileName: "calm.wav",
            duration: 5.0
        )
    }
}
