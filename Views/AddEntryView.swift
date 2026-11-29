//
//  AddEntryView.swift
//  Kizuna
//

import SwiftUI
import PhotosUI
import AVFoundation
import ARKit
import MapKit
import CoreLocation
import UIKit

struct AddEntryView: View {
    @EnvironmentObject var store: JournalStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayScale) private var displayScale
    @AppStorage("useEmotionColors") private var useEmotionColors = true
    @AppStorage("moodSuggestionEnabled") private var moodSuggestionEnabled = true
    @AppStorage("moodAutoApply") private var moodAutoApply = false
    @State private var toolbarWidth: CGFloat = 0

    var existing: JournalEntry?

    // MARK: - Entry

    @State private var startDate = Date()
    @State private var endDate = Date()
    @State private var multipleDays = false
    @State private var emotion: Emotion?
    @State private var secondaryEmotion: Emotion?
    @State private var tags: [String] = []
    @State private var showDatePicker = false
    @State private var title = ""
    @State private var text = ""

    @State private var didLoadExisting = false
    @State private var textFocused = false
    @State private var showDiscardConfirm = false
    @State private var isClosing = false

    // MARK: - Photos and camera

    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var arWorldMapData: Data?
    @State private var arAnchorIdentifier: UUID?
    @State private var showCamera = false
    @State private var requestingCamera = false
    @State private var activeNotice: EditorNotice?

    // MARK: - Drawing

    @State private var drawingData: Data?
    @State private var showDrawingCanvas = false

    // MARK: - Music

    @State private var musicTrack: MusicTrack?
    @State private var showMusicPicker = false

    // MARK: - Voice

    @State private var voiceURL: URL?
    @State private var isRecording = false
    @State private var requestingMicrophone = false
    @State private var audioRecorder: AVAudioRecorder?
    @StateObject private var voicePlayer = VoiceMemoPlayer()

    // MARK: - Location

    @State private var locationName: String?
    @State private var locationCoordinate: CLLocationCoordinate2D?
    @State private var showLocationPicker = false

    // MARK: - Assistance

    @AppStorage("aiSuggestions")
    private var aiSuggestionsEnabled = false

    @State private var showAssistSheet = false
    @State private var moodSuggestions: [Emotion] = []
    @State private var moodIsSuggested = false
    @State private var secondaryMoodIsSuggested = false
    @State private var moodSlotPrompt: Emotion?
    @State private var reflection: LocalReflection?
    @State private var lastReflectionPrompt: String?

    // MARK: - Derived state

    private var isEditing: Bool {
        existing != nil
    }

    private var hasPhoto: Bool {
        photoData != nil
    }

    private var canSave: Bool {
        let hasText = !text.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty

        let hasTitle = !title.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty

        return emotion != nil && (hasText || hasTitle || hasAttachments)
    }

    private var hasAttachments: Bool {
        photoData != nil
            || drawingData != nil
            || voiceURL != nil
            || musicTrack != nil
            || locationCoordinate != nil
            || arWorldMapData != nil
    }

    private var hasUnsavedChanges: Bool {
        if isEditing {
            return hasChanges
        }

        return canSave
            || emotion != nil
            || multipleDays
            || !tags.isEmpty
    }

    /// Starter tags always offered in the tag menu.
    private static let builtInTags = [
        "Scenery",
        "School Day",
        "Eateateat 😋"
    ]

    /// Only the built-in tags are suggested; new tags are still added freely.
    private var tagOptions: [String] {
        Self.builtInTags
    }

    private var shouldPreventDismissal: Bool {
        hasUnsavedChanges
            || isRecording
            || requestingMicrophone
            || requestingCamera
    }

    // MARK: - Body
    //
    // Each stage has its own opaque View type. This reduces the
    // amount of work Swift must do in any single expression.

    var body: some View {
        NavigationStack {
            editorLifecycle
        }
        .tint(JournalTheme.accent)
    }

    private var editorLifecycle: some View {
        editorFullScreenCovers
            .onAppear(perform: loadExistingOnce)
            .onChange(of: text) { _, _ in
                moodSuggestions = []
            }
            .onChange(of: aiSuggestionsEnabled) { _, _ in
                moodSuggestions = []
            }
            .onChange(of: moodSuggestionEnabled) { _, enabled in
                if !enabled {
                    moodSuggestions = []
                }
            }
            .task(id: photoItem) {
                await loadSelectedPhoto()
            }
            .task(id: text) {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }

                // Mood suggestions off: the model is never run.
                guard moodSuggestionEnabled else {
                    moodSuggestions = []
                    return
                }

                let result = await MoodSuggester.shared.suggestion(for: text)
                guard !Task.isCancelled else { return }

                if moodAutoApply {
                    moodSuggestions = []
                    applySuggestedMoods(result.options)
                } else {
                    moodSuggestions = result.options
                }
            }
    }

    private var editorFullScreenCovers: some View {
        editorReflectionSheet
            .fullScreenCover(isPresented: $showCamera) {
                cameraSheetContent
            }
            .fullScreenCover(isPresented: $showDrawingCanvas) {
                drawingSheetContent
            }
    }

    private var editorReflectionSheet: some View {
        editorPickerSheets
            .sheet(item: $reflection) { result in
                reflectionSheetContent(result)
            }
    }

    private var editorPickerSheets: some View {
        editorDialogs
            .sheet(isPresented: $showMusicPicker) {
                musicSheetContent
            }
            .sheet(isPresented: $showLocationPicker) {
                locationSheetContent
            }
            .sheet(isPresented: $showAssistSheet) {
                assistSheetContent
            }
    }

    private var editorDialogs: some View {
        editorBase
            .confirmationDialog(
                "Discard changes?",
                isPresented: $showDiscardConfirm,
                titleVisibility: .visible
            ) {
                Button("Discard changes", role: .destructive) {
                    finishClosing()
                }

                Button("Keep writing", role: .cancel) {}
            } message: {
                Text("Your unsaved changes will be lost.")
            }
            .alert(item: $activeNotice) { notice in
                makeAlert(for: notice)
            }
            .confirmationDialog(
                "Both moods are set",
                isPresented: Binding(
                    get: { moodSlotPrompt != nil },
                    set: { if !$0 { moodSlotPrompt = nil } }
                ),
                titleVisibility: .visible,
                presenting: moodSlotPrompt
            ) { mood in
                Button("Primary mood") {
                    assign(mood, to: .primary)
                }
                Button("Secondary mood") {
                    assign(mood, to: .secondary)
                }
                Button("Cancel", role: .cancel) {
                    moodSlotPrompt = nil
                }
            } message: { mood in
                Text("Add \(mood.name) as your primary or secondary mood?")
            }
    }

    private var editorBase: some View {
        editorScrollContent
            .scrollDismissesKeyboard(.interactively)
            .background {
                ZStack {
                    JournalBackground()

                    if emotion != nil && useEmotionColors {
                        Color(.secondarySystemGroupedBackground)
                            .ignoresSafeArea()
                    }

                    if let emotion {
                        let tint = JournalTimelineCard.surfaceTint(
                            primary: emotion,
                            secondary: secondaryEmotion,
                            useEmotionColors: useEmotionColors
                        )

                        LinearGradient(
                            stops: tint.isEmpty ? [] : [
                                .init(color: tint[0], location: 0.4),
                                .init(color: tint[tint.count - 1], location: 0.6)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .ignoresSafeArea()
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaBar(edge: .top, spacing: 0) {
                headerButtons
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 8)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomToolbar
            }
            .interactiveDismissDisabled(shouldPreventDismissal)
    }

    private var editorScrollContent: some View {
        ScrollView {
            editorSections
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 24)
        }
    }

    private var editorSections: some View {
        VStack(alignment: .leading, spacing: 26) {
            pageHeader
            writingSection
            moodCard
            datesSection
            tagsSection

            if hasAttachments {
                attachmentsSection
            }
        }
    }

    private var bottomToolbar: some View {
        attachmentToolbar
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, -8)
    }

    // MARK: - Sheet content

    private var musicSheetContent: some View {
        MusicPickerView(
            mood: emotion ?? .calm,
            selectedTrack: $musicTrack
        )
    }

    private var locationSheetContent: some View {
        LocationPickerView(
            locationName: $locationName,
            coordinate: $locationCoordinate
        )
    }

    private var assistSheetContent: some View {
        AssistSheet(
            isEnabled: aiSuggestionsEnabled,
            text: text,
            title: title,
            emotion: emotion ?? .calm,
            tag1: tags.first ?? "",
            tag2: tags.dropFirst().first ?? "",
            startDate: startDate,
            endDate: effectiveEndDate,
            onAccept: applySuggestion
        )
    }

    private var cameraSheetContent: some View {
        ARMemoryPlacementView(
            title: title,
            text: text,
            photoData: photoData,
            worldMapData: arWorldMapData,
            anchorIdentifier: arAnchorIdentifier,
            onPhotoCapture: handleARPhotoCapture,
            onSavePin: { data, identifier in
                arWorldMapData = data
                arAnchorIdentifier = identifier
                showCamera = false
            }
        )
        .ignoresSafeArea()
    }

    private var drawingSheetContent: some View {
        DrawingCanvasView(
            initialDrawing: drawingData,
            onSave: { data in
                drawingData = data
            },
            onCancel: {}
        )
    }

    private func reflectionSheetContent(
        _ result: LocalReflection
    ) -> some View {
        LocalReflectionSheet(
            result: result,
            onUseMood: useReflectionMood,
            onUseTags: useReflectionTags,
            onAddPrompt: addReflectionPrompt
        )
    }

    private func chooseMood(_ mood: Emotion, automatically: Bool = false) {
        withAnimation(.easeInOut(duration: automatically ? 2 : 0.8)) {
            emotion = mood
        }
        moodIsSuggested = automatically
    }

    /// Auto Apply: the rule's moods fill the slots that are not already
    /// holding a mood the person chose. Hand-picked moods are never changed.
    private func applySuggestedMoods(_ suggestions: [Emotion]) {
        let current = MoodSlots(
            primary: emotion,
            secondary: secondaryEmotion,
            primaryIsAutomatic: moodIsSuggested,
            secondaryIsAutomatic: secondaryMoodIsSuggested
        )
        let next = MoodSlotChoice.applying(suggestions, to: current)
        guard next != current else { return }

        withAnimation(.easeInOut(duration: 2)) {
            emotion = next.primary
            secondaryEmotion = next.secondary
        }
        moodIsSuggested = next.primaryIsAutomatic
        secondaryMoodIsSuggested = next.secondaryIsAutomatic
    }

    /// A tapped "Possible mood" chip counts as a manual choice.
    private func chooseSuggestion(_ suggestion: Emotion) {
        guard let slot = MoodSlotChoice.freeSlot(
            primary: emotion,
            secondary: secondaryEmotion
        ) else {
            moodSlotPrompt = suggestion
            return
        }

        assign(suggestion, to: slot)
    }

    private func assign(_ mood: Emotion, to slot: MoodSlot) {
        withAnimation(.easeInOut(duration: 0.8)) {
            switch slot {
            case .primary:
                emotion = mood
                if secondaryEmotion == mood {
                    secondaryEmotion = nil
                    secondaryMoodIsSuggested = false
                }
                moodIsSuggested = false
            case .secondary:
                secondaryEmotion = mood
                secondaryMoodIsSuggested = false
            }
        }
        moodSlotPrompt = nil
    }

    private func useReflectionMood(_ suggestedMood: Emotion) {
        chooseMood(suggestedMood)
        moodSuggestions = []
    }

    private func useReflectionTags(_ words: [String]) {
        words.forEach(addTag)
    }

    private func addTag(_ tag: String) {
        let cleaned = tag
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "#"))

        guard !cleaned.isEmpty,
              !tags.contains(where: {
                  $0.caseInsensitiveCompare(cleaned) == .orderedSame
              }) else {
            return
        }

        tags.append(cleaned)
    }

    private func addReflectionPrompt(_ prompt: String) {
        let addition = "\(prompt)\n"
        let cleanText = text.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        if cleanText.isEmpty {
            text = addition
        } else {
            text += "\n\n\(addition)"
        }

        textFocused = true
    }

    private func makeAlert(for notice: EditorNotice) -> Alert {
        if notice.offersSettings {
            return Alert(
                title: Text(notice.title),
                message: Text(notice.message),
                primaryButton: .default(Text("Open Settings")) {
                    openAppSettings()
                },
                secondaryButton: .cancel()
            )
        }

        return Alert(
            title: Text(notice.title),
            message: Text(notice.message),
            dismissButton: .default(Text("OK"))
        )
    }

    // MARK: - Header

    private var pageHeader: some View {
        JournalPageHeader(
            eyebrow: "Kizuna",
            title: isEditing ? "Edit memory" : "New memory",
            subtitle: "A little piece of your day, kept close."
        )
    }

    private var headerButtons: some View {
        HStack(alignment: .center) {
            Button(action: closeEditor) {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(JournalTheme.accent)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: Circle())
            .accessibilityLabel("Close editor")

            Spacer(minLength: 12)

            saveButton
        }
    }

    private var saveButton: some View {
        Button(action: save) {
            Label(
                isEditing ? "Save changes" : "Save memory",
                systemImage: "checkmark"
            )
            .font(
                .system(
                    .subheadline,
                    design: .rounded,
                    weight: .semibold
                )
            )
            .foregroundStyle(JournalTheme.accent)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 48)
            .opacity(canSave ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Capsule())
        .disabled(!canSave)
    }

    // MARK: - Mood

    private var moodCard: some View {
        VStack(spacing: 12) {
            moodMenu

            if emotion != nil {
                secondaryMoodMenu
            }
        }
    }

    private var secondaryMoodMenu: some View {
        Menu {
            if secondaryEmotion != nil {
                Button("None", role: .destructive) {
                    secondaryEmotion = nil
                }
            }

            ForEach(Emotion.allCases.filter { $0 != emotion }) { item in
                Button("\(item.rawValue) \(item.name)") {
                    secondaryEmotion = item
                }
            }
        } label: {
            moodBlock(
                secondaryEmotion,
                placeholder: "Add a second mood (optional)",
                placeholderSymbol: "plus.circle",
                dotted: true
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            "Second mood: \(secondaryEmotion?.name ?? "none")"
        )
    }

    private var moodMenu: some View {
        Menu {
            ForEach(Emotion.allCases) { item in
                Button("\(item.rawValue) \(item.name)") {
                    chooseMood(item)
                    if secondaryEmotion == item {
                        secondaryEmotion = nil
                        secondaryMoodIsSuggested = false
                    }
                    moodSuggestions = []
                }
            }
        } label: {
            moodMenuLabel
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Mood: \(emotion?.name ?? "not chosen")")
        .accessibilityHint("Choose a mood")
    }

    private struct MoodBlockSurface: ViewModifier {
        let filled: Bool

        func body(content: Content) -> some View {
            if filled {
                content
            } else {
                content.journalSurface(radius: 20)
            }
        }
    }

    private var moodMenuLabel: some View {
        VStack(alignment: .leading, spacing: 6) {
            moodBlock(
                emotion,
                placeholder: "Choose a mood",
                placeholderSymbol: "face.smiling",
                dotted: false
            )

            if moodIsSuggested || secondaryMoodIsSuggested {
                Text("Suggested from your writing")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 14)
            }
        }
    }

    private func moodBlock(
        _ mood: Emotion?,
        placeholder: String,
        placeholderSymbol: String,
        dotted: Bool
    ) -> some View {
        HStack(spacing: 12) {
            if let mood {
                Text(mood.rawValue)
                    .font(.system(size: 30))
            } else {
                Image(systemName: placeholderSymbol)
                    .font(.system(size: 30))
                    .foregroundStyle(.secondary)
            }

            Text(mood?.name ?? placeholder)
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.primary)

            Spacer(minLength: 8)

            Image(systemName: "chevron.up.chevron.down")
                .font(.caption.weight(.semibold))
                .foregroundStyle(JournalTheme.accent)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if let mood {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(mood.color.mix(with: .white, by: 0.3))
            }
        }
        .overlay {
            if mood == nil && dotted {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(
                        Color.secondary.opacity(0.6),
                        style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])
                    )
            }
        }
        .modifier(MoodBlockSurface(filled: mood != nil || dotted))
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: - Dates

    private var datesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader("When it happened")

            dateRow
                .padding(18)
                .journalSurface(radius: 22)
        }
    }

    private var effectiveEndDate: Date {
        multipleDays ? endDate : startDate
    }

    private var dateRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                datePickers

                Spacer(minLength: 12)

                multipleDaysToggle
            }

            VStack(alignment: .leading, spacing: 12) {
                datePickers

                multipleDaysToggle
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    private var datePickers: some View {
        Button {
            showDatePicker = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "calendar")
                    .foregroundStyle(JournalTheme.accent)

                Text(startDate, format: .dateTime.day().month().year())

                if multipleDays {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Text(endDate, format: .dateTime.day().month().year())
                }
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(
                JournalTheme.accent.opacity(0.10),
                in: Capsule()
            )
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showDatePicker) {
            DateRangePickerSheet(
                startDate: $startDate,
                endDate: $endDate,
                multipleDays: multipleDays
            )
        }
        .accessibilityLabel(
            multipleDays ? "Choose start and end dates" : "Choose date"
        )
    }

    private var multipleDaysToggle: some View {
        HStack(spacing: 8) {
            Text("Multiple days")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Toggle("Multiple days", isOn: $multipleDays)
                .labelsHidden()
        }
        .fixedSize()
    }

    // MARK: - Writing

    private var writingSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                SectionHeader("Your little story")

                Text("It doesn’t have to be perfect. Just yours.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            writingCard

            if !visibleMoodSuggestions.isEmpty {
                moodSuggestionCard(visibleMoodSuggestions)
            }
        }
    }

    private var writingCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                TextField(
                    "Give this moment a title",
                    text: $title,
                    axis: .vertical
                )
                .font(
                    .system(
                        .title3,
                        design: .rounded,
                        weight: .semibold
                    )
                )
                .lineLimit(1...3)
                .accessibilityLabel("Entry title")
            }

            Divider()

            journalTextEditor
        }
        .padding(18)
        .journalSurface(radius: 22)
    }

    private var journalTextEditor: some View {
        ZStack(alignment: .topLeading) {
            LinkAwareTextEditor(
                text: $text,
                isFocused: $textFocused
            )
            .frame(minHeight: 230)
            .accessibilityLabel("Journal text")

            if text.isEmpty {
                Text("What would you like to remember?")
                    .foregroundStyle(.secondary)
                    .padding(.leading, 16)
                    .padding(.top, 14)
                    .allowsHitTesting(false)
            }
        }
    }

    // MARK: - Reflection
    //
    // Reflect uses predefined questions.
    // The separate Assist sheet uses WritingSuggestionService.

    private func openReflection() {
        let cleanText = text.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let questions: [String]

        if cleanText.isEmpty {
            questions = [
                "What is one small moment from today you want to keep?",
                "How are you feeling right now?",
                "What has been on your mind today?",
                "What surprised you today?"
            ]
        } else {
            questions = [
                "What stood out most about this moment?",
                "How did you feel before and after this happened?",
                "What would you like your future self to remember?",
                "What did you need most in that moment?",
                "Is there anything you wish had gone differently?",
                "What did you notice about yourself?",
                "What small detail feels worth remembering?",
                "Is there anything you want to do next?",
                "What feels clear, and what still feels unresolved?",
                "If you shared this moment with someone, what would you tell them?"
            ]
        }

        let availableQuestions = questions.filter {
            $0 != lastReflectionPrompt
        }

        let selectedQuestion = availableQuestions.randomElement()
            ?? questions[0]

        lastReflectionPrompt = selectedQuestion

        reflection = LocalReflection(
            suggestedMood: nil,
            keywords: [],
            prompt: selectedQuestion,
            isEmpty: cleanText.isEmpty
        )
    }

    private var visibleMoodSuggestions: [Emotion] {
        moodSuggestions.filter {
            $0 != emotion && $0 != secondaryEmotion
        }
    }

    private func moodSuggestionCard(
        _ suggestions: [Emotion]
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(
                "Possible mood",
                systemImage: "sparkles"
            )
            .font(.subheadline.weight(.medium))
            .foregroundStyle(JournalTheme.accent)

            Text("Only you know how it felt.")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                ForEach(suggestions) { suggestion in
                    Button {
                        chooseSuggestion(suggestion)
                    } label: {
                        Text("\(suggestion.rawValue) \(suggestion.name)")
                            .lineLimit(1)
                    }
                    .buttonStyle(.bordered)
                }

                Spacer(minLength: 0)

                Button("Not now") {
                    moodSuggestions = []
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .journalSurface(radius: 22)
    }

    // MARK: - Tags

    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                SectionHeader("Little details")

                Text("Add your own tags; up to two keywords are detected when you save.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            TagEditor(
                tags: $tags,
                options: tagOptions.filter { option in
                    !tags.contains {
                        $0.caseInsensitiveCompare(option) == .orderedSame
                    }
                },
                onAdd: addTag
            )
        }
    }

    // MARK: - Attachments

    private var attachmentsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                SectionHeader("Pieces of the moment")

                Text("The sights, sounds, and places around you.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            attachmentCards
        }
    }

    @ViewBuilder
    private var attachmentCards: some View {
        if let data = photoData,
           let image = UIImage(data: data) {
            photoPreview(image)
        }

        if let track = musicTrack {
            MusicTrackCard(track: track) {
                musicTrack = nil
            }
        }

        if let coordinate = locationCoordinate {
            locationPreviewCard(
                name: locationName ?? "Saved place",
                coordinate: coordinate
            )
        }

        if voiceURL != nil {
            voiceMemoCard
        }

        if drawingData != nil {
            drawingCard
        }
    }

    private func photoPreview(_ image: UIImage) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                attachmentLabel(
                    "A captured moment",
                    symbol: "photo"
                )

                Spacer()

                removeButton("Remove photo") {
                    photoData = nil
                    photoItem = nil
                }
            }

            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .frame(maxHeight: 280)
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: 16,
                        style: .continuous
                    )
                )
        }
        .padding(16)
        .journalSurface(radius: 22)
    }

    private var voiceMemoCard: some View {
        HStack(spacing: 12) {
            Image(
                systemName: isRecording ? "mic.fill" : "waveform"
            )
            .font(.title3)
            .foregroundStyle(
                isRecording ? Color.red : JournalTheme.accent
            )
            .frame(width: 44, height: 44)
            .background(.thinMaterial, in: Circle())

            voiceMemoDescription

            Spacer(minLength: 4)

            voiceMemoControls
        }
        .padding(16)
        .journalSurface(radius: 22)
    }

    private var voiceMemoDescription: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(
                isRecording
                    ? "Recording your moment…"
                    : "Voice memo"
            )
            .font(.system(.headline, design: .rounded))

            Text(
                isRecording
                    ? "Tap stop when you’re finished."
                    : "A little piece of how it sounded."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var voiceMemoControls: some View {
        if isRecording {
            Button(action: stopRecording) {
                Image(systemName: "stop.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.red)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Stop recording")
        } else {
            HStack(spacing: 4) {
                Button {
                    voicePlayer.toggle(url: voiceURL)
                } label: {
                    Image(
                        systemName: voicePlayer.isPlaying
                            ? "pause.circle.fill"
                            : "play.circle.fill"
                    )
                    .font(.title2)
                    .foregroundStyle(JournalTheme.accent)
                    .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .disabled(voiceURL == nil)
                .accessibilityLabel(
                    voicePlayer.isPlaying
                        ? "Pause voice memo"
                        : "Play voice memo"
                )

                removeButton("Remove voice memo") {
                    voicePlayer.stop()
                    voiceURL = nil
                }
            }
        }
    }

    private var drawingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "pencil.tip.crop.circle")
                    .font(.title3)
                    .foregroundStyle(JournalTheme.accent)
                    .frame(width: 44, height: 44)
                    .background(.thinMaterial, in: Circle())

                Button {
                    showDrawingCanvas = true
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("A little sketch")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(.primary)

                        Text("Tap to keep drawing.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)

                removeButton("Remove drawing") {
                    drawingData = nil
                }
            }

            if let drawingData {
                JournalDrawingPreview(
                    data: drawingData,
                    displayScale: displayScale
                )
            }
        }
        .padding(16)
        .journalSurface(radius: 22)
    }

    private func locationPreviewCard(
        name: String,
        coordinate: CLLocationCoordinate2D
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                attachmentLabel(name, symbol: "mappin.circle")
                    .lineLimit(2)

                Spacer()

                removeButton("Remove location") {
                    locationName = nil
                    locationCoordinate = nil
                }
            }

            locationMap(name: name, coordinate: coordinate)
        }
        .padding(16)
        .journalSurface(radius: 22)
    }

    private func locationMap(
        name: String,
        coordinate: CLLocationCoordinate2D
    ) -> some View {
        let region = MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(
                latitudeDelta: 0.01,
                longitudeDelta: 0.01
            )
        )

        return Map(initialPosition: .region(region)) {
            Marker(name, coordinate: coordinate)
                .tint(JournalTheme.accent)
        }
        .id("\(coordinate.latitude),\(coordinate.longitude)")
        .aspectRatio(2.1, contentMode: .fit)
        .clipShape(
            RoundedRectangle(
                cornerRadius: 16,
                style: .continuous
            )
        )
        .allowsHitTesting(false)
    }

    private func attachmentLabel(
        _ title: String,
        symbol: String
    ) -> some View {
        Label(title, systemImage: symbol)
            .font(
                .system(
                    .subheadline,
                    design: .rounded,
                    weight: .semibold
                )
            )
            .foregroundStyle(JournalTheme.accent)
    }

    private func removeButton(
        _ label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .font(.title3)
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - Attachment toolbar

    /// Four full tools plus half of the fifth fill the bar, whatever its width.
    private var toolbarItemWidth: CGFloat {
        max(0, (toolbarWidth - 48) / 4.5)
    }

    private var attachmentToolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            toolbarButtons
                .buttonStyle(.plain)
                .padding(.vertical, 8)
        }
        .contentMargins(.horizontal, 24, for: .scrollContent)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            toolbarWidth = width
        }
        .clipShape(Capsule())
        .glassEffect(
            .regular,
            in: Capsule()
        )
    }

    private var toolbarButtons: some View {
        HStack(spacing: 6) {
            writingToolbarButtons
            imageToolbarButtons
            otherToolbarButtons
        }
    }

    @ViewBuilder
    private var writingToolbarButtons: some View {
        Button {
            showAssistSheet = true
        } label: {
            toolbarItem("sparkles", title: "Assist")
        }
        .id("toolbar-start")

        Button(action: openReflection) {
            toolbarItem(
                "text.magnifyingglass",
                title: "Reflect"
            )
        }
    }

    @ViewBuilder
    private var imageToolbarButtons: some View {
        PhotosPicker(
            selection: $photoItem,
            matching: .images
        ) {
            toolbarItem(
                "photo",
                title: "Photos",
                active: hasPhoto
            )
        }
        .accessibilityLabel("Choose photo from library")

        Button(action: openCamera) {
            toolbarItem("camera", title: "Camera")
        }
        .disabled(requestingCamera)
        .accessibilityLabel("Place or view this memory in AR")

        Button {
            showDrawingCanvas = true
        } label: {
            toolbarItem(
                "pencil.tip.crop.circle",
                title: "Draw",
                active: drawingData != nil
            )
        }
    }

    @ViewBuilder
    private var otherToolbarButtons: some View {
        Button(action: toggleRecording) {
            toolbarItem(
                isRecording ? "stop.circle.fill" : "waveform",
                title: isRecording ? "Stop" : "Voice",
                active: voiceURL != nil,
                recording: isRecording
            )
        }
        .disabled(requestingMicrophone)
        .accessibilityLabel(
            isRecording ? "Stop recording" : "Record voice"
        )

        Button {
            showMusicPicker = true
        } label: {
            toolbarItem(
                "music.note",
                title: "Music",
                active: musicTrack != nil
            )
        }

        Button {
            showLocationPicker = true
        } label: {
            toolbarItem(
                "mappin",
                title: "Place",
                active: locationCoordinate != nil
            )
        }
        .id("toolbar-end")
    }

    private func toolbarItem(
        _ symbol: String,
        title: String,
        active: Bool = false,
        recording: Bool = false
    ) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .medium))
                .frame(height: 24)

            Text(title)
                .font(
                    .system(
                        .caption2,
                        design: .rounded,
                        weight: .semibold
                    )
                )
        }
        .foregroundStyle(
            recording ? Color.red : JournalTheme.accent
        )
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .frame(width: toolbarItemWidth, height: 60)
        .background {
            RoundedRectangle(
                cornerRadius: 17,
                style: .continuous
            )
            .fill(
                active
                    ? JournalTheme.accent.opacity(0.12)
                    : Color.clear
            )
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }

    // MARK: - Photo loading

    @MainActor
    private func loadSelectedPhoto() async {
        guard let item = photoItem else { return }

        do {
            let data = try await item.loadTransferable(
                type: Data.self
            )

            guard !Task.isCancelled,
                  photoItem == item,
                  !isClosing else {
                return
            }

            if let data {
                photoData = data
            }
        } catch {
            guard !Task.isCancelled, !isClosing else {
                return
            }

            activeNotice = EditorNotice(
                title: "Couldn’t load photo",
                message: "Please choose the photo again."
            )
        }
    }

    private func handleARPhotoCapture(_ data: Data) {
        photoItem = nil
        photoData = data
    }

    // MARK: - Camera permission

    private func openCamera() {
        guard !requestingCamera else { return }

        textFocused = false
        stopRecording()

        guard ARWorldTrackingConfiguration.isSupported else {
            showCamera = true
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true

        case .notDetermined:
            requestingCamera = true

            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    requestingCamera = false

                    guard !isClosing else { return }

                    if granted {
                        showCamera = true
                    } else {
                        showCameraPermissionNotice()
                    }
                }
            }

        case .denied:
            showCameraPermissionNotice()

        case .restricted:
            activeNotice = EditorNotice(
                title: "Camera access restricted",
                message: """
                Camera access is restricted on this device. \
                You can still attach a photo from your library.
                """
            )

        @unknown default:
            activeNotice = EditorNotice(
                title: "Camera unavailable",
                message: "Please use Photos to attach an image."
            )
        }
    }

    private func showCameraPermissionNotice() {
        activeNotice = EditorNotice(
            title: "Allow camera access",
            message: """
            Enable Camera in Settings to place or view \
            a memory in augmented reality.
            """,
            offersSettings: true
        )
    }

    private func openAppSettings() {
        guard let url = URL(
            string: UIApplication.openSettingsURLString
        ) else {
            return
        }

        UIApplication.shared.open(url)
    }

    // MARK: - Voice recording

    private func stopRecording() {
        guard isRecording || audioRecorder != nil else {
            return
        }

        audioRecorder?.stop()
        audioRecorder = nil
        isRecording = false

        try? AVAudioSession.sharedInstance().setActive(
            false,
            options: .notifyOthersOnDeactivation
        )
    }

    private func toggleRecording() {
        if isRecording {
            stopRecording()
            return
        }

        guard !requestingMicrophone else { return }

        requestingMicrophone = true

        requestMicPermission { granted in
            DispatchQueue.main.async {
                requestingMicrophone = false

                guard !isClosing else { return }

                guard granted else {
                    activeNotice = EditorNotice(
                        title: "Allow microphone access",
                        message: """
                        Enable Microphone in Settings to \
                        record a voice memo.
                        """,
                        offersSettings: true
                    )
                    return
                }

                startRecording()
            }
        }
    }

    private func startRecording() {
        guard !showCamera, !requestingCamera else {
            return
        }

        voicePlayer.stop()

        do {
            let session = AVAudioSession.sharedInstance()

            try session.setCategory(
                .playAndRecord,
                mode: .default
            )
            try session.setActive(true)

            let documents = try FileManager.default.url(
                for: .documentDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )

            let directory = documents.appendingPathComponent(
                "VoiceMemos",
                isDirectory: true
            )

            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )

            let url = directory.appendingPathComponent(
                "voice-\(UUID().uuidString).m4a"
            )

            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1
            ]

            let recorder = try AVAudioRecorder(
                url: url,
                settings: settings
            )

            guard recorder.record() else {
                throw NSError(
                    domain: "KizunaRecording",
                    code: 1,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                            "The recorder could not start."
                    ]
                )
            }

            audioRecorder = recorder
            voiceURL = url
            isRecording = true
        } catch {
            try? AVAudioSession.sharedInstance().setActive(
                false,
                options: .notifyOthersOnDeactivation
            )

            activeNotice = EditorNotice(
                title: "Couldn’t start recording",
                message: "Please try recording your voice memo again."
            )
        }
    }

    private func requestMicPermission(
        completion: @escaping (Bool) -> Void
    ) {
        if #available(iOS 17.0, *) {
            AVAudioApplication.requestRecordPermission { granted in
                completion(granted)
            }
        } else {
            AVAudioSession.sharedInstance()
                .requestRecordPermission { granted in
                    completion(granted)
                }
        }
    }

    // MARK: - Apply AI suggestions

    private func applySuggestion(
        _ suggestion: AssistSuggestion
    ) {
        switch suggestion {
        case .recap(let recap), .prompt(let recap):
            text = text.isEmpty
                ? recap
                : "\(text)\n\n\(recap)"

        case .title(let suggestedTitle):
            title = suggestedTitle

        case .tags(let first, let second):
            addTag(first)
            addTag(second)
        }
    }

    // MARK: - Entry lifecycle

    private func loadExistingOnce() {
        guard !didLoadExisting else { return }

        didLoadExisting = true
        loadExisting()
    }

    private func closeEditor() {
        if hasUnsavedChanges || isRecording {
            showDiscardConfirm = true
        } else {
            finishClosing()
        }
    }

    private func finishClosing() {
        isClosing = true
        stopRecording()
        voicePlayer.stop()
        dismiss()
    }

    private var hasChanges: Bool {
        guard let existing else { return true }

        let writingChanged =
            text != existing.text
            || title != (existing.title ?? "")

        let detailsChanged =
            startDate != existing.startDate
            || effectiveEndDate != existing.endDate
            || emotion != existing.emotion
            || secondaryEmotion != existing.secondaryEmotion
            || tags != existing.tags.filter { tag in
                !existing.autoTags.contains {
                    $0.caseInsensitiveCompare(tag) == .orderedSame
                }
            }

        let mediaChanged =
            photoData != existing.photoData
            || drawingData != existing.drawingData
            || musicTrack != existing.musicTrack
            || voiceURL != existing.voiceMemoURL
            || arWorldMapData != existing.arWorldMapData
            || arAnchorIdentifier != existing.arAnchorIdentifier

        let locationChanged =
            locationName != existing.locationName
            || locationCoordinate?.latitude != existing.latitude
            || locationCoordinate?.longitude != existing.longitude

        return writingChanged
            || detailsChanged
            || mediaChanged
            || locationChanged
    }

    private func loadExisting() {
        guard let existing else { return }

        startDate = existing.startDate
        endDate = existing.endDate
        multipleDays = !Calendar.current.isDate(
            existing.startDate,
            inSameDayAs: existing.endDate
        )
        emotion = existing.emotion
        secondaryEmotion = existing.secondaryEmotion
        tags = existing.tags.filter { tag in
            !existing.autoTags.contains {
                $0.caseInsensitiveCompare(tag) == .orderedSame
            }
        }
        title = existing.title ?? ""
        text = existing.text

        moodSuggestions = []
        moodIsSuggested = false
        secondaryMoodIsSuggested = false

        photoData = existing.photoData
        arWorldMapData = existing.arWorldMapData
        arAnchorIdentifier = existing.arAnchorIdentifier
        drawingData = existing.drawingData
        musicTrack = existing.musicTrack
        voiceURL = existing.voiceMemoURL
        locationName = existing.locationName

        if let latitude = existing.latitude,
           let longitude = existing.longitude {
            locationCoordinate = CLLocationCoordinate2D(
                latitude: latitude,
                longitude: longitude
            )
        }
    }

    private func save() {
        guard canSave, let emotion else { return }

        guard effectiveEndDate >= startDate else {
            activeNotice = EditorNotice(
                title: "Check your dates",
                message: "The end date should not be before the start date."
            )
            return
        }

        stopRecording()
        voicePlayer.stop()

        let entry = JournalEntry(
            id: existing?.id ?? UUID(),
            startDate: startDate,
            endDate: effectiveEndDate,
            emotion: emotion,
            secondaryEmotion: secondaryEmotion,
            tags: tags,
            title: title.isEmpty ? nil : title,
            titleIsAutoGenerated: existing?.titleIsAutoGenerated ?? false,
            text: text,
            photoData: photoData,
            drawingData: drawingData,
            voiceMemoURL: voiceURL,
            musicTrack: musicTrack,
            createdAt: existing?.createdAt ?? Date(),
            locationName: locationName,
            latitude: locationCoordinate?.latitude,
            longitude: locationCoordinate?.longitude,
            arWorldMapData: arWorldMapData,
            arAnchorIdentifier: arAnchorIdentifier
        )

        if isEditing {
            store.update(entry)
        } else {
            store.add(entry)
        }

        isClosing = true
        dismiss()
    }
}

// MARK: - Voice memo playback

/// Plays a recorded voice memo and reports whether it is currently playing.
final class VoiceMemoPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var isPlaying = false

    private var player: AVAudioPlayer?

    func toggle(url: URL?) {
        guard let url else { return }

        if let player {
            if player.isPlaying {
                player.pause()
                isPlaying = false
            } else {
                player.play()
                isPlaying = true
            }
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)

            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self

            guard player.prepareToPlay(), player.play() else {
                isPlaying = false
                return
            }

            self.player = player
            isPlaying = true
        } catch {
            isPlaying = false
        }
    }

    func stop() {
        player?.stop()
        player = nil
        isPlaying = false
    }

    func audioPlayerDidFinishPlaying(
        _ player: AVAudioPlayer,
        successfully flag: Bool
    ) {
        DispatchQueue.main.async {
            self.player = nil
            self.isPlaying = false
        }
    }
}

// MARK: - Date range picker

private struct DateRangePickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var startDate: Date
    @Binding var endDate: Date
    let multipleDays: Bool

    @State private var choosingEnd = false

    var body: some View {
        VStack(spacing: 4) {
            if multipleDays {
                HStack {
                    Text(choosingEnd ? "Select end date" : "Select start date")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Spacer()

                    Button(choosingEnd ? "Done" : "Next") {
                        if choosingEnd {
                            dismiss()
                        } else {
                            advanceToEnd()
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
            }

            DatePicker(
                choosingEnd ? "End date" : "Start date",
                selection: pickerSelection,
                in: choosingEnd ? startDate... : Date.distantPast...,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .labelsHidden()
            .id(choosingEnd)
            .padding(.horizontal, 8)
        }
        .frame(width: 340)
        .presentationCompactAdaptation(.popover)
    }

    private var pickerSelection: Binding<Date> {
        Binding(
            get: { choosingEnd ? endDate : startDate },
            set: { newValue in
                if choosingEnd {
                    endDate = newValue
                    dismiss()
                } else {
                    startDate = newValue

                    if multipleDays {
                        advanceToEnd()
                    } else {
                        dismiss()
                    }
                }
            }
        )
    }

    private func advanceToEnd() {
        if endDate < startDate {
            endDate = startDate
        }

        choosingEnd = true
    }
}

// MARK: - Tag editor

struct TagEditor: View {
    @Binding var tags: [String]
    let options: [String]
    let onAdd: (String) -> Void

    @State private var showNewTag = false
    @State private var newTag = ""

    var body: some View {
        TagFlowLayout(spacing: 8) {
            ForEach(tags, id: \.self) { tag in
                tagChip(tag)
            }

            addMenu
        }
        .alert("New tag", isPresented: $showNewTag) {
            TextField("Tag name", text: $newTag)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            Button("Add") {
                onAdd(newTag)
            }

            Button("Cancel", role: .cancel) {}
        }
    }

    private func tagChip(_ tag: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "number")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(JournalTheme.accent)

            Text(tag)
                .font(.system(.subheadline, design: .rounded, weight: .medium))
                .lineLimit(1)

            Button {
                tags.removeAll { $0 == tag }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove tag \(tag)")
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .frame(minHeight: 44)
        .journalSurface(radius: 20)
    }

    private var addMenu: some View {
        Menu {
            ForEach(options, id: \.self) { tag in
                Button(tag) {
                    onAdd(tag)
                }
            }

            Button {
                newTag = ""
                showNewTag = true
            } label: {
                Label("Add new tag", systemImage: "plus")
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.footnote.weight(.semibold))

                Text("Add tag")
                    .font(.system(.subheadline, design: .rounded, weight: .medium))
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(
                        Color.secondary.opacity(0.6),
                        style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add tag")
    }
}

private struct TagFlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let result = arrange(width: bounds.width, subviews: subviews)

        for (index, point) in result.points.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y),
                proposal: .unspecified
            )
        }
    }

    private func arrange(
        width: CGFloat,
        subviews: Subviews
    ) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxX: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)

            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }

            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxX = max(maxX, x - spacing)
        }

        return (points, CGSize(width: maxX, height: y + rowHeight))
    }
}

// MARK: - Notice

private struct EditorNotice: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    var offersSettings = false
}

// MARK: - Local reflection result

private struct LocalReflection: Identifiable {
    let id = UUID()
    let suggestedMood: Emotion?
    let keywords: [String]
    let prompt: String
    let isEmpty: Bool
}

// MARK: - Reflection sheet

private struct LocalReflectionSheet: View {
    @Environment(\.dismiss) private var dismiss

    let result: LocalReflection
    let onUseMood: (Emotion) -> Void
    let onUseTags: ([String]) -> Void
    let onAddPrompt: (String) -> Void

    @State private var appliedMood = false
    @State private var appliedTags = false

    var body: some View {
        NavigationStack {
            reflectionScrollContent
                .background {
                    JournalBackground()
                }
                .navigationTitle("Reflect")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") {
                            dismiss()
                        }
                    }
                }
        }
        .tint(JournalTheme.accent)
    }

    private var reflectionScrollContent: some View {
        ScrollView {
            reflectionSections
                .padding(20)
                .padding(.bottom, 20)
        }
    }

    private var reflectionSections: some View {
        VStack(alignment: .leading, spacing: 24) {
            JournalPageHeader(
                eyebrow: "Kizuna · Reflect",
                title: "A little perspective",
                subtitle: "Suggestions to explore—not conclusions."
            )

            privacyCard

            if result.isEmpty {
                emptyEntryCard
            }

            if let mood = result.suggestedMood {
                moodCard(mood)
            }

            if !result.keywords.isEmpty {
                keywordsCard
            }

            promptCard
        }
    }

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(
                "A guided reflection",
                systemImage: "lock.shield"
            )
            .font(.headline)
            .foregroundStyle(JournalTheme.accent)

            Text(
                "Reflect chooses a question from a predefined set. "
                + "It does not send your entry to an AI service."
            )
            .font(.subheadline)

            Text(
                "For AI-generated recaps, titles, tags, and "
                + "reflection questions, use Assist."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .journalSurface(radius: 22)
    }

    private var emptyEntryCard: some View {
        Text(
            "Start with the question below. "
            + "You can add it to your entry and write from there."
        )
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .padding(20)
        .journalSurface(radius: 22)
    }

    private func moodCard(_ mood: Emotion) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(
                "A possible mood",
                systemImage: "heart.text.square"
            )
            .font(.system(.headline, design: .rounded))
            .foregroundStyle(JournalTheme.accent)

            Text("\(mood.rawValue) \(mood.name)")
                .font(
                    .system(
                        .title2,
                        design: .rounded,
                        weight: .semibold
                    )
                )

            Text(
                "This is a rough reading of the words—not a "
                + "judgment about how you feel."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Button(
                appliedMood ? "Mood applied" : "Use this mood"
            ) {
                onUseMood(mood)
                appliedMood = true
            }
            .buttonStyle(.bordered)
            .disabled(appliedMood)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .journalSurface(radius: 22)
    }

    private var keywordsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(
                "Words to revisit",
                systemImage: "number"
            )
            .font(.system(.headline, design: .rounded))
            .foregroundStyle(JournalTheme.accent)

            Text(formattedKeywords)
                .font(.system(.body, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)

            Text("Possible tags for your entry.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button(
                appliedTags
                    ? "Tags applied"
                    : "Use suggested tags"
            ) {
                onUseTags(Array(result.keywords.prefix(2)))
                appliedTags = true
            }
            .buttonStyle(.bordered)
            .disabled(appliedTags)

            Text("Replaces up to two current tags.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .journalSurface(radius: 22)
    }

    private var formattedKeywords: String {
        result.keywords
            .map { "#\($0)" }
            .joined(separator: "  ")
    }

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(
                "One gentle question",
                systemImage: "quote.bubble"
            )
            .font(.system(.headline, design: .rounded))

            Text(result.prompt)
                .font(
                    .system(
                        .title3,
                        design: .rounded,
                        weight: .medium
                    )
                )
                .fixedSize(horizontal: false, vertical: true)

            Button {
                onAddPrompt(result.prompt)
                dismiss()
            } label: {
                Label(
                    "Add question to my entry",
                    systemImage: "plus"
                )
                .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.bordered)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            JournalFeatureGradient()
        }
        .clipShape(
            RoundedRectangle(
                cornerRadius: 28,
                style: .continuous
            )
        )
        .overlay {
            RoundedRectangle(
                cornerRadius: 28,
                style: .continuous
            )
            .stroke(Color.white.opacity(0.3), lineWidth: 1)
        }
    }
}

// MARK: - Previews

#Preview(
    "iPhone 17 Pro",
    traits: .fixedLayout(width: 402, height: 874)
) {
    AddEntryView()
        .environmentObject(JournalStore())
}

#Preview(
    "iPhone 17 Pro · Dark · AX3",
    traits: .fixedLayout(width: 402, height: 874)
) {
    AddEntryView()
        .environmentObject(JournalStore())
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, .accessibility3)
}
