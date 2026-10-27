//
//  AddEntryView.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI
import PhotosUI

struct AddEntryView: View {
    @EnvironmentObject var store: JournalStore
    @Environment(\.dismiss) private var dismiss

    var existing: JournalEntry?

    @State private var startDate = Date()
    @State private var endDate = Date()
    @State private var emotion: Emotion = .happy
    @State private var tag1 = "tag1"
    @State private var tag2 = "tag2"
    @State private var text = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var showDiscardConfirm = false

    private var isEditing: Bool { existing != nil }
    private var hasPhoto: Bool { photoData != nil }

    var body: some View {
        NavigationStack {
            ZStack {
                background
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        dateRow
                        emotionRow
                        tagRow
                        textEditor
                        if hasPhoto, let data = photoData, let ui = UIImage(data: data) {
                            photoPreview(ui)
                        }
                    }
                    .padding()
                    .padding(.bottom, 120)
                }

                VStack {
                    Spacer()
                    photoToolbar
                        .padding(.bottom, 8)
                }
            }
            .navigationBarHidden(true)
            .onAppear(perform: loadExisting)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button {
                        if isEditing && hasChanges {
                            showDiscardConfirm = true
                        } else { dismiss() }
                    } label: {
                        Image(systemName: "trash")
                            .font(.title3)
                            .foregroundStyle(.purple)
                            .padding(8)
                            .background(Circle().stroke(Color.purple.opacity(0.6), lineWidth: 2))
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button(action: save) {
                        Image(systemName: "checkmark")
                            .font(.title3)
                            .foregroundStyle(.purple)
                            .padding(8)
                            .background(Circle().stroke(Color.purple.opacity(0.6), lineWidth: 2))
                    }
                    .disabled(text.isEmpty && !hasPhoto)
                }
            }
            .alert("Discard entry?", isPresented: $showDiscardConfirm) {
                Button("Discard", role: .destructive) { dismiss() }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    // MARK: - Background (prototype: "background colour based on emotions")

    @ViewBuilder
    private var background: some View {
        LinearGradient(
            colors: [emotion.color.opacity(0.6), Color(.systemBackground)],
            startPoint: .top, endPoint: .bottom
        )
    }

    // MARK: - Subviews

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
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground).opacity(0.6))
        )
    }

    private func photoPreview(_ ui: UIImage) -> some View {
        ZStack(alignment: .topTrailing) {
            Image(uiImage: ui)
                .resizable().scaledToFit()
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

    // MARK: - Photo toolbar ("Suggested staff to write, photo, camera, voice recording, others")

    private var photoToolbar: some View {
        HStack(spacing: 26) {
            // Suggested staff (pencil — focus text)
            Button { /* focus text editor – stub */ } label: {
                Image(systemName: "pencil")
                    .font(.title3)
            }

            PhotosPicker(selection: $photoItem, matching: .images) {
                Image(systemName: "photo")
                    .font(.title3)
            }

            // Camera (stub)
            Button { /* present camera */ } label: {
                Image(systemName: "camera")
                    .font(.title3)
            }

            // Voice recording (stub)
            Button { /* start recording */ } label: {
                Image(systemName: "waveform")
                    .font(.title3)
            }

            // Others
            Menu {
                Button("Add location", systemImage: "mappin") { }
                Button("Add drawing", systemImage: "pencil.tip") { }
                Button("Add link", systemImage: "link") { }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.title3)
            }
        }
        .foregroundStyle(.purple)
        .padding(.horizontal, 26)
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
            createdAt: existing?.createdAt ?? Date()
        )
        if isEditing { store.update(entry) } else { store.add(entry) }
        dismiss()
    }
}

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
