//
//  MusicPickerView.swift
//  Kizuna
//

import SwiftUI

struct MusicPickerView: View {
    let mood: Emotion
    @Binding var selectedTrack: MusicTrack?
    @Environment(\.dismiss) private var dismiss
    @StateObject private var musicService = MusicService.shared

    private var tracks: [MusicTrack] {
        musicService.tracks(for: mood)
    }

    var body: some View {
        NavigationStack {
            List(tracks) { track in
                HStack {
                    // ▶ Tap the card to preview / pause
                    Button {
                        musicService.play(track)
                    } label: {
                        MusicTrackCard(track: track)
                            .contentShape(Rectangle())
                    }

                    .buttonStyle(.plain)

                    Spacer()

                    // Currently previewing?
                    if musicService.currentTrack?.id == track.id {
                        Image(systemName: musicService.isPlaying
                              ? "pause.circle.fill" : "play.circle.fill")
                            .foregroundStyle(JournalTheme.accent)
                            .font(.title3)
                    }

                    // ✓ Select & dismiss
                    Button {
                        selectedTrack = track
                        musicService.stop()
                        dismiss()
                    } label: {
                        Image(systemName: selectedTrack?.id == track.id
                              ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(JournalTheme.accent)
                            .font(.title2)
                    }
                    .buttonStyle(.plain)
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .navigationTitle("Choose Music")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        musicService.stop()
                        dismiss()
                    }
                }
            }

            .background(JournalBackground())
            .onDisappear {
                // safety: stop preview if user swipes down
                if selectedTrack == nil { musicService.stop() }
            }
        }
    }

}

#Preview("iPhone 17 Pro", traits: .fixedLayout(width: 402, height: 874)) {
    MusicPickerView(mood: .calm, selectedTrack: .constant(nil))
}
