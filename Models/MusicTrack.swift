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

    static var sampleCalm: MusicTrack {
        MusicTrack(
            id: "calm_1",
            title: "Gentle Rain",
            artist: "Kizuna Original",
            mood: .calm,
            audioFileName: "calm_rain.wav",
            duration: 8.0
        )
    }
}
