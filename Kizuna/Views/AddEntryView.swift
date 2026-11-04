//
//  AddEntryView.swift
//  Kizuna
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI
import PhotosUI
import AVFoundation
import MapKit
import CoreLocation

struct AddEntryView: View {
    @EnvironmentObject var store: JournalStore
    @Environment(\.dismiss) private var dismiss

    var existing: JournalEntry?

    // MARK: - State
    @State private var startDate = Date()
    @State private var endDate = Date()
    @State private var emotion: Emotion = .happy
    @State private var tag1 = "tag1"
    @State private var tag2 = "tag2"
    @State private var text = ""

    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?

    @State private var musicTrack: MusicTrack?
    @State private var showMusicPicker = false

    @State private var voiceURL: URL?
    @State private var isRecording = false
    @State private var audioRecorder: AVAudioRecorder?

    @State private var showDiscardConfirm = false

    // MARK: - Location state
    @State private var locationName: String?
    @State private var locationCoordinate: CLLocationCoordinate2D?
    @State private var showLocationPicker = false

    @FocusState private var textFocused: Bool

    private var isEditing: Bool { existing != nil }
    private var hasPhoto: Bool { photoData != nil }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ZStack {
                background.ignoresSafeArea()

                VStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: 20) {
                            dateRow
                            emotionRow
                            tagRow
                            textEditor

                            if hasPhoto, let data = photoData, let ui = UIImage(data: data) {
                                photoPreview(ui)
                            }

                            if let track = musicTrack {
                                MusicTrackCard(track: track) {
                                    musicTrack = nil
                                }
                            }

                            // MARK: - Location preview card
                            if let locationCoordinate, let locationName {
                                locationPreviewCard(
                                    name: locationName,
                                    coordinate: locationCoordinate
                                )
                            }

                            if voiceURL != nil {
                                Label("Voice memo attached", systemImage: "waveform")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding()
                        .padding(.bottom, 20)
                    }
                    .scrollDismissesKeyboard(.interactively)

                    photoToolbar
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                }
            }
            .onAppear(perform: loadExisting)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button {
                        if isEditing && hasChanges {
                            showDiscardConfirm = true
                        } else {
                            dismiss()
                        }
                    } label: {
                        Image(systemName: "trash")
                            .font(.title3)
                            .foregroundStyle(.purple)
                            .padding(8)
                            .background(Circle().stroke(Color.purple.opacity(0.6), lineWidth: 2))
                    }
                    .accessibilityLabel("Delete entry")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button(action: save) {
                        Image(systemName: "checkmark")
                            .font(.title3)
                            .foregroundStyle(.purple)
                            .padding(8)
                            .background(Circle().stroke(Color.purple.opacity(0.6), lineWidth: 2))
                    }
                    .disabled(text.isEmpty
                              && !hasPhoto
                              && voiceURL == nil
                              && musicTrack == nil
                              && locationCoordinate == nil)
                    .accessibilityLabel("Save")
                }
            }
            .alert("Discard entry?", isPresented: $showDiscardConfirm) {
                Button("Discard", role: .destructive) { dismiss() }
                Button("Cancel", role: .cancel) {}
            }
            // MARK: - Sheets
            .sheet(isPresented: $showMusicPicker) {
                MusicPickerView(mood: emotion, selectedTrack: $musicTrack)
            }
            .sheet(isPresented: $showLocationPicker) {
                LocationPickerView(
                    locationName: $locationName,
                    coordinate: $locationCoordinate
                )
            }
        }
    }

    // MARK: - Background

    @ViewBuilder
    private var background: some View {
        LinearGradient(
            colors: [emotion.color.opacity(0.6), Color(.systemBackground)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    // MARK: - Rows

    private var dateRow: some View {
        HStack(spacing: 12) {
            DatePicker("", selection: $startDate, displayedComponents: .date)
                .labelsHidden()
            Text("~")
            DatePicker("", selection: $endDate, displayedComponents: .date)
                .labelsHidden()
        }
        .padding(.top, 8)
    }

    private var emotionRow: some View {
        HStack(spacing: 14) {
            Menu {
                ForEach(Emotion.allCases) { e in
                    Button("\(e.rawValue) \(e.name)") { emotion = e }
                }
            } label: {
                Text(emotion.rawValue)
                    .font(.system(size: 28))
            }
            Spacer()
        }
    }

    private var tagRow: some View {
        HStack(spacing: 10) {
            TagField(text: $tag1)
            TagField(text: $tag2)
            Spacer()
        }
    }

    private var textEditor: some View {
        ZStack(alignment: .topLeading) {
            if text.isEmpty {
                Text("What's on your mind?")
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 12)
            }
            TextEditor(text: $text)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 180)
                .padding(4)
                .focused($textFocused)
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground).opacity(0.6))
        )
    }

    private func photoPreview(_ ui: UIImage) -> some View {
        ZStack(alignment: .topTrailing) {
            Image(uiImage: ui)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 220)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            Button {
                photoData = nil
                photoItem = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.white, .black.opacity(0.6))
                    .padding(6)
            }
        }
    }

    // MARK: - Location preview card

    private func locationPreviewCard(
        name: String,
        coordinate: CLLocationCoordinate2D
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(name, systemImage: "mappin.circle.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.purple)
                    .lineLimit(1)
                Spacer()
                Button {
                    locationName = nil
                    locationCoordinate = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            Map(initialPosition: .region(
                MKCoordinateRegion(
                    center: coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                )
            )) {
                Marker(name, coordinate: coordinate)
                    .tint(.purple)
            }
            .frame(height: 140)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .allowsHitTesting(false)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.systemBackground).opacity(0.7))
        )
    }

    // MARK: - Toolbar

    private var photoToolbar: some View {
        HStack(spacing: 14) {
            // ✏️ Focus text editor
            Button {
                textFocused = true
            } label: {
                toolbarIcon("pencil", tint: .purple)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Write")

            // Photo picker
            PhotosPicker(selection: $photoItem, matching: .images) {
                toolbarIcon("photo", tint: .purple)
            }
            .accessibilityLabel("Add photo")

            // Camera (falls back to photo picker on simulator)
            PhotosPicker(selection: $photoItem, matching: .images) {
                toolbarIcon("camera", tint: .purple)
            }
            .accessibilityLabel("Take photo")

            // Voice recording
            Button {
                toggleRecording()
            } label: {
                toolbarIcon(
                    isRecording ? "stop.circle.fill" : "waveform",
                    tint: isRecording ? .red : .purple
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isRecording ? "Stop recording" : "Record voice")

            // Music picker
            Button {
                showMusicPicker = true
            } label: {
                toolbarIcon(
                    musicTrack == nil ? "music.note" : "music.note.list",
                    tint: musicTrack == nil ? .purple : .pink
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose music")

            //  Location picker
            Button {
                showLocationPicker = true
            } label: {
                toolbarIcon(
                    locationCoordinate == nil ? "mappin" : "mappin.circle.fill",
                    tint: locationCoordinate == nil ? .purple : .pink
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add location")

            //  Others
            Menu {
                Button("Add drawing", systemImage: "pencil.tip") { }
                Button("Add link",    systemImage: "link") { }
            } label: {
                toolbarIcon("ellipsis", tint: .purple)
            }
            .accessibilityLabel("More options")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(
            Capsule()
                .fill(Color(.systemBackground))
                .overlay(Capsule().stroke(Color.purple.opacity(0.6), lineWidth: 2))
        )
        .onChange(of: photoItem) { _, newItem in
            Task {
                if let data = try? await newItem?.loadTransferable(type: Data.self) {
                    photoData = data
                }
            }
        }
    }

    private func toolbarIcon(_ name: String, tint: Color) -> some View {
        Image(systemName: name)
            .font(.title3)
            .foregroundStyle(tint)
            .frame(width: 34, height: 34)
            .contentShape(Rectangle())
    }

    // MARK: - Voice recording

    private func toggleRecording() {
        if isRecording {
            audioRecorder?.stop()
            audioRecorder = nil
            isRecording = false
            return
        }

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default)
        try? session.setActive(true)

        requestMicPermission { granted in
            guard granted else {
                print("Microphone permission denied")
                return
            }

            DispatchQueue.main.async {
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("voice-\(UUID().uuidString).m4a")
                let settings: [String: Any] = [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: 44_100,
                    AVNumberOfChannelsKey: 1
                ]
                do {
                    let recorder = try AVAudioRecorder(url: url, settings: settings)
                    recorder.record()
                    self.audioRecorder = recorder
                    self.voiceURL = url
                    self.isRecording = true
                } catch {
                    print("Recording failed:", error)
                }
            }
        }
    }

    private func requestMicPermission(completion: @escaping (Bool) -> Void) {
        if #available(iOS 17.0, *) {
            AVAudioApplication.requestRecordPermission { granted in
                completion(granted)
            }
        } else {
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                completion(granted)
            }
        }
    }

    // MARK: - Logic

    private var hasChanges: Bool {
        guard let existing else { return true }
        return text != existing.text
            || startDate != existing.startDate
            || endDate != existing.endDate
            || emotion != existing.emotion
            || tag1 != existing.tag1
            || tag2 != existing.tag2
            || photoData != existing.photoData
            || musicTrack != existing.musicTrack
            || voiceURL != existing.voiceMemoURL
            || locationName != existing.locationName
            || locationCoordinate?.latitude != existing.latitude
            || locationCoordinate?.longitude != existing.longitude
    }

    private func loadExisting() {
        guard let existing else { return }
        startDate = existing.startDate
        endDate = existing.endDate
        emotion = existing.emotion
        tag1 = existing.tag1
        tag2 = existing.tag2
        text = existing.text
        photoData = existing.photoData
        musicTrack = existing.musicTrack
        voiceURL = existing.voiceMemoURL
        locationName = existing.locationName
        if let lat = existing.latitude, let lon = existing.longitude {
            locationCoordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        }
    }

    private func save() {
        let entry = JournalEntry(
            id: existing?.id ?? UUID(),
            startDate: startDate,
            endDate: endDate,
            emotion: emotion,
            tag1: tag1,
            tag2: tag2,
            text: text,
            photoData: photoData,
            voiceMemoURL: voiceURL,
            musicTrack: musicTrack,
            createdAt: existing?.createdAt ?? Date(),
            locationName: locationName,
            latitude: locationCoordinate?.latitude,
            longitude: locationCoordinate?.longitude
        )
        if isEditing { store.update(entry) } else { store.add(entry) }
        dismiss()
    }
}

// MARK: - Tag field

struct TagField: View {
    @Binding var text: String
    var body: some View {
        TextField("tag", text: $text)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().stroke(Color.purple.opacity(0.6), lineWidth: 1.5))
            .frame(width: 90)
    }
}
