//
//  MusicService.swift
//  Kizuna
//

import Foundation
import AVFoundation
import Combine

class MusicService: ObservableObject {
    static let shared = MusicService()
    
    @Published var currentTrack: MusicTrack?
    @Published var isPlaying = false
    
    private var audioPlayer: AVAudioPlayer?
    
    private init() {}
    
    func tracks(for mood: Emotion) -> [MusicTrack] {
        switch mood {
        case .calm:
            return [
                MusicTrack(id: "c1", title: "Gentle Rain", artist: "Kizuna Original", mood: .calm, audioFileName: "calm_rain.wav", duration: 8),
                MusicTrack(id: "c2", title: "Deep Forest", artist: "Kizuna Original", mood: .calm, audioFileName: "calm_forest.wav", duration: 8)
            ]
        case .sad:
            return [
                MusicTrack(id: "s1", title: "Blue Moon", artist: "Kizuna Original", mood: .sad, audioFileName: "sad_moon.wav", duration: 8),
                MusicTrack(id: "s2", title: "Lonely Pier", artist: "Kizuna Original", mood: .sad, audioFileName: "sad_pier.wav", duration: 8)
            ]
        case .angry:
            return [
                MusicTrack(id: "a1", title: "Thunderstorm", artist: "Kizuna Original", mood: .angry, audioFileName: "angry_storm.wav", duration: 8)
            ]
        case .excited:
            return [
                MusicTrack(id: "e1", title: "Electric Pulse", artist: "Kizuna Original", mood: .excited, audioFileName: "excited_pulse.wav", duration: 8)
            ]
        case .love:
            return [
                MusicTrack(id: "n1", title: "City Hum", artist: "Kizuna Original", mood: .love, audioFileName: "neutral_city.wav", duration: 8)
            ]
        case .anxious:
            return [
                MusicTrack(id: "ax1", title: "Fast Clock", artist: "Kizuna Original", mood: .anxious, audioFileName: "anxious_clock.wav", duration: 8)
            ]
        }
    }
    
    func play(_ track: MusicTrack) {
        if currentTrack?.id == track.id && audioPlayer != nil {
            if isPlaying {
                audioPlayer?.pause()
                isPlaying = false
            } else {
                audioPlayer?.play()
                isPlaying = true
            }
            return
        }
        
        stop()
        
        let bundledTrackName = URL(fileURLWithPath: track.audioFileName)
            .deletingPathExtension()
            .lastPathComponent
        let bundledURL = Bundle.main.url(forResource: bundledTrackName, withExtension: "wav")
        let fallbackURL = tracks(for: track.mood).first.flatMap { fallbackTrack in
            let fallbackName = URL(fileURLWithPath: fallbackTrack.audioFileName)
                .deletingPathExtension()
                .lastPathComponent
            return Bundle.main.url(forResource: fallbackName, withExtension: "wav")
        }
        guard let fileURL = bundledURL ?? fallbackURL else {
            print("Bundled music not found for mood: \(track.mood)")
            return
        }

        do {
            let player = try AVAudioPlayer(contentsOf: fileURL)
            player.numberOfLoops = -1
            guard player.prepareToPlay(), player.play() else {
                print("Playback failed to start for track: \(track.title)")
                return
            }
            audioPlayer = player
            currentTrack = track
            isPlaying = true
        } catch {
            print("Playback failed: \(error)")
        }
    }
    
    func stop() {
        audioPlayer?.stop()
        audioPlayer = nil
        currentTrack = nil
        isPlaying = false
    }
}
