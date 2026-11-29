//
//  MusicTrackCard.swift
//  Kizuna
//

import SwiftUI

struct MusicTrackCard: View {
    let track: MusicTrack
    @StateObject private var musicService = MusicService.shared
    var onRemove: (() -> Void)? = nil
    
    private var isThisPlaying: Bool {
        musicService.currentTrack?.id == track.id && musicService.isPlaying
    }
    
    var body: some View {
        HStack(spacing: 12) {
            Button {
                musicService.play(track)
            } label: {
                Image(systemName: isThisPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                .frame(minWidth: 44, minHeight: 44)
                    .background(Circle().fill(track.mood.color))
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text(track.artist)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            
            Spacer()
            
            if let onRemove = onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .padding(.trailing, 4)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground).opacity(0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(track.mood.color.opacity(0.3), lineWidth: 1)
        )
    }
}

#Preview {
    MusicTrackCard(track: .sampleCalm)
        .padding()
}
