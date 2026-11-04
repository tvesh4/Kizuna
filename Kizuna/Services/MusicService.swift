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
    
    private init() {
        prepareSampleAudio()
    }
    
    func tracks(for mood: Emotion) -> [MusicTrack] {
        switch mood {
        case .happy:
            return [
                MusicTrack(id: "h1", title: "Sunny Morning", artist: "Kizuna Ambient", mood: .happy, audioFileName: "happy.wav", duration: 5),
                MusicTrack(id: "h2", title: "Cheerful Walk", artist: "Kizuna Ambient", mood: .happy, audioFileName: "happy.wav", duration: 5)
            ]
        case .calm:
            return [
                MusicTrack(id: "c1", title: "Gentle Rain", artist: "Kizuna Ambient", mood: .calm, audioFileName: "calm.wav", duration: 5),
                MusicTrack(id: "c2", title: "Deep Forest", artist: "Kizuna Ambient", mood: .calm, audioFileName: "calm.wav", duration: 5)
            ]
        case .sad:
            return [
                MusicTrack(id: "s1", title: "Blue Moon", artist: "Kizuna Ambient", mood: .sad, audioFileName: "sad.wav", duration: 5),
                MusicTrack(id: "s2", title: "Lonely Pier", artist: "Kizuna Ambient", mood: .sad, audioFileName: "sad.wav", duration: 5)
            ]
        case .angry:
            return [
                MusicTrack(id: "a1", title: "Thunderstorm", artist: "Kizuna Ambient", mood: .angry, audioFileName: "angry.wav", duration: 5)
            ]
        case .excited:
            return [
                MusicTrack(id: "e1", title: "Electric Pulse", artist: "Kizuna Ambient", mood: .excited, audioFileName: "excited.wav", duration: 5)
            ]
        case .neutral:
            return [
                MusicTrack(id: "n1", title: "City Hum", artist: "Kizuna Ambient", mood: .neutral, audioFileName: "neutral.wav", duration: 5)
            ]
        case .anxious:
            return [
                MusicTrack(id: "ax1", title: "Fast Clock", artist: "Kizuna Ambient", mood: .anxious, audioFileName: "anxious.wav", duration: 5)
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
        
        let fileURL = getDocumentsDirectory().appendingPathComponent(track.audioFileName)
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: fileURL)
            audioPlayer?.numberOfLoops = -1 // Loop indefinitely for preview
            audioPlayer?.play()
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
    
    private func getDocumentsDirectory() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    
    // MARK: - Sample Audio Generation
    
    private func prepareSampleAudio() {
        let moods = Emotion.allCases
        for mood in moods {
            let fileName = "\(mood.audioFileName)"
            let fileURL = getDocumentsDirectory().appendingPathComponent(fileName)
            
            if !FileManager.default.fileExists(atPath: fileURL.path) {
                generateSampleWav(for: mood, to: fileURL)
            }
        }
    }
    
    private func generateSampleWav(for mood: Emotion, to url: URL) {
        let sampleRate: Double = 44100.0
        let duration: Double = 5.0
        let numSamples = Int(sampleRate * duration)
        
        var audioData = Data()
        
        // WAV Header (44 bytes)
        audioData.append("RIFF".data(using: .ascii)!)
        let fileSize = UInt32(36 + numSamples * 2)
        audioData.append(withUnsafeBytes(of: fileSize.littleEndian) { Data($0) })
        audioData.append("WAVE".data(using: .ascii)!)
        
        // fmt chunk
        audioData.append("fmt ".data(using: .ascii)!)
        audioData.append(withUnsafeBytes(of: UInt32(16).littleEndian) { Data($0) }) // Subchunk1Size
        audioData.append(withUnsafeBytes(of: UInt16(1).littleEndian) { Data($0) }) // AudioFormat (PCM)
        audioData.append(withUnsafeBytes(of: UInt16(1).littleEndian) { Data($0) }) // NumChannels (Mono)
        audioData.append(withUnsafeBytes(of: UInt32(sampleRate).littleEndian) { Data($0) }) // SampleRate
        audioData.append(withUnsafeBytes(of: UInt32(sampleRate * 2).littleEndian) { Data($0) }) // ByteRate
        audioData.append(withUnsafeBytes(of: UInt16(2).littleEndian) { Data($0) }) // BlockAlign
        audioData.append(withUnsafeBytes(of: UInt16(16).littleEndian) { Data($0) }) // BitsPerSample
        
        // data chunk
        audioData.append("data".data(using: .ascii)!)
        let dataSize = UInt32(numSamples * 2)
        audioData.append(withUnsafeBytes(of: dataSize.littleEndian) { Data($0) })
        
        // Frequency based on mood
        let frequency: Double = {
            switch mood {
            case .happy: return 880.0 // A5
            case .calm: return 220.0 // A3
            case .sad: return 330.0 // E4 (minor vibe)
            case .angry: return 110.0 // A2 (low)
            case .excited: return 1320.0 // E6 (high)
            case .neutral: return 440.0 // A4
            case .anxious: return 660.0 // E5
            }
        }()
        
        // Generate Sine Wave
        for i in 0..<numSamples {
            let time = Double(i) / sampleRate
            var value = sin(2.0 * .pi * frequency * time)
            
            // Add some "character" based on mood
            if mood == .anxious {
                // Warble
                value *= (0.8 + 0.2 * sin(2.0 * .pi * 10.0 * time))
            } else if mood == .excited {
                // Buzz
                value = value > 0 ? 0.5 : -0.5
            }
            
            let sample = Int16(value * 32767.0)
            audioData.append(withUnsafeBytes(of: sample.littleEndian) { Data($0) })
        }
        
        try? audioData.write(to: url)
    }
}

extension Emotion {
    var audioFileName: String {
        switch self {
        case .happy: return "happy.wav"
        case .excited: return "excited.wav"
        case .calm: return "calm.wav"
        case .neutral: return "neutral.wav"
        case .sad: return "sad.wav"
        case .angry: return "angry.wav"
        case .anxious: return "anxious.wav"
        }
    }
}
