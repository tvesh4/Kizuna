import MapKit
import SwiftUI
import UIKit

struct EntryDetailView: View {
    let entry: JournalEntry

    @EnvironmentObject private var store: JournalStore
    @Environment(\.displayScale) private var displayScale
    @Environment(\.dismiss) private var dismiss

    @AppStorage("useEmotionColors") private var useEmotionColors = true
    @State private var showEditor = false
    @State private var showRoomMemory = false
    @StateObject private var voicePlayer = VoiceMemoPlayer()

    private var currentEntry: JournalEntry {
        store.entries.first(where: { $0.id == entry.id }) ?? entry
    }

    private var entryTitle: String {
        let title = currentEntry.title?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        return title.isEmpty ? currentEntry.emotion.name : title
    }

    private var tags: [String] {
        currentEntry.tags.filter { !$0.isEmpty }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    pageHeader
                    memoryHeader

                    if currentEntry.arWorldMapData != nil,
                       currentEntry.arAnchorIdentifier != nil {
                        roomMemorySection
                    }

                    if let data = currentEntry.photoData,
                       let image = UIImage(data: data) {
                        photoSection(image)
                    }

                    if let drawingData = currentEntry.drawingData {
                        drawingSection(drawingData)
                    }

                    if currentEntry.coordinate != nil {
                        locationSection
                    }

                    if currentEntry.musicTrack != nil ||
                        currentEntry.voiceMemoURL != nil {
                        attachmentsSection
                    }

                    footer
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background {
                JournalBackground()
            }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaBar(edge: .top, spacing: 0) {
                topButtons
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 8)
            }
            .sheet(isPresented: $showEditor) {
                AddEntryView(existing: currentEntry)
                    .environmentObject(store)
            }
            .fullScreenCover(isPresented: $showRoomMemory) {
                ARMemoryPlacementView(
                    title: entryTitle,
                    text: currentEntry.text,
                    photoData: currentEntry.photoData,
                    worldMapData: currentEntry.arWorldMapData,
                    anchorIdentifier: currentEntry.arAnchorIdentifier,
                    onPhotoCapture: { data in
                        var updatedEntry = currentEntry
                        updatedEntry.photoData = data
                        store.update(updatedEntry)
                    },
                    onSavePin: { data, identifier in
                        var updatedEntry = currentEntry
                        updatedEntry.arWorldMapData = data
                        updatedEntry.arAnchorIdentifier = identifier
                        store.update(updatedEntry)
                    }
                )
            }
        }
        .tint(JournalTheme.accent)
        .onDisappear {
            voicePlayer.stop()
        }
    }

    // MARK: - Page header

    private var pageHeader: some View {
        JournalPageHeader(
            eyebrow: "Kizuna",
            title: "Your memory",
            subtitle: "A little moment, kept close."
        )
    }

    private var topButtons: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(JournalTheme.accent)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: Circle())
            .accessibilityLabel("Close memory")

            Spacer()

            Button {
                showEditor = true
            } label: {
                Label("Edit", systemImage: "square.and.pencil")
                    .font(
                        .system(
                            .subheadline,
                            design: .rounded,
                            weight: .semibold
                        )
                    )
                    .foregroundStyle(JournalTheme.accent)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 48)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: Capsule())
            .accessibilityLabel("Edit journal entry")
        }
    }

    // MARK: - Feature card

    private var memoryHeader: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label(
                currentEntry.dateRangeText,
                systemImage: "calendar"
            )
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            Text(entryTitle)
                .font(
                    .system(
                        .largeTitle,
                        design: .rounded,
                        weight: .bold
                    )
                )
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            HStack(alignment: .center, spacing: 8) {
                Text(
                    currentEntry.emotion.rawValue
                        + (currentEntry.secondaryEmotion?.rawValue ?? "")
                )
                .font(.title3)
                .accessibilityHidden(true)

                Text(
                    [
                        currentEntry.emotion.name,
                        currentEntry.secondaryEmotion?.name
                    ]
                    .compactMap { $0 }
                    .joined(separator: " & ")
                )
                    .font(
                        .system(
                            .subheadline,
                            design: .rounded,
                            weight: .semibold
                        )
                    )
                    .foregroundStyle(JournalTheme.accent)
            }

            if !tags.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        tagChips
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        tagChips
                    }
                }
            }

            if !currentEntry.text.isEmpty {
                Text(JournalLinks.attributed(currentEntry.text))
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineSpacing(7)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .journalSurface(
            radius: 28,
            tint: JournalTimelineCard.surfaceTint(
                for: currentEntry,
                useEmotionColors: useEmotionColors
            )
        )
    }

    private var roomMemorySection: some View {
        Button {
            showRoomMemory = true
        } label: {
            Label(
                "Find this memory in the room",
                systemImage: "viewfinder"
            )
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .foregroundStyle(JournalTheme.accent)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .journalSurface(radius: 20)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Photo

    private func photoSection(_ image: UIImage) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeading("A captured moment", symbol: "photo")

            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: 20,
                        style: .continuous
                    )
                )
                .accessibilityLabel("Journal photo")
        }
        .padding(18)
        .journalSurface(radius: 26)
    }

    // MARK: - Drawing

    private func drawingSection(_ data: Data) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeading("Little sketches", symbol: "pencil.tip")

            JournalDrawingPreview(
                data: data,
                displayScale: displayScale
            )
            .frame(maxWidth: .infinity)
        }
        .padding(18)
        .journalSurface(radius: 26)
    }

    // MARK: - Tags

    private var tagChips: some View {
        // Index IDs also allow both tags to have the same text.
        ForEach(tags.indices, id: \.self) { index in
            Text("#\(tags[index])")
                .font(.system(.caption, design: .rounded, weight: .medium))
                .foregroundStyle(
                    useEmotionColors
                        ? currentEntry.emotion.textColor
                        : JournalTheme.accent
                )
        }
    }

    // MARK: - Location

    private var locationSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeading("Where it happened", symbol: "mappin.and.ellipse")

            if let name = currentEntry.locationName,
               !name.isEmpty {
                Text(name)
                    .font(
                        .system(
                            .subheadline,
                            design: .rounded,
                            weight: .medium
                        )
                    )
                    .fixedSize(horizontal: false, vertical: true)
            }

            EntryMapView(entry: currentEntry)
                .frame(height: 220)
                .frame(maxWidth: .infinity)
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: 18,
                        style: .continuous
                    )
                )
                .accessibilityLabel(
                    currentEntry.locationName ?? "Entry location"
                )

            if let coordinate = currentEntry.coordinate {
                Text(
                    String(
                        format: "%.4f, %.4f",
                        coordinate.latitude,
                        coordinate.longitude
                    )
                )
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            }
        }
        .padding(18)
        .journalSurface(radius: 26)
    }

    // MARK: - Attachments

    private var attachmentsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionHeading("More from this moment", symbol: "paperclip")

            if currentEntry.musicTrack != nil {
                attachmentRow(
                    title: "Music",
                    subtitle: "A soundtrack to this memory",
                    symbol: "music.note"
                )
            }

            if currentEntry.musicTrack != nil &&
                currentEntry.voiceMemoURL != nil {
                Divider()
            }

            if currentEntry.voiceMemoURL != nil {
                voiceMemoRow
            }
        }
        .padding(22)
        .journalSurface(radius: 26)
    }

    private func attachmentRow(
        title: String,
        subtitle: String,
        symbol: String
    ) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title3.weight(.medium))
                .foregroundStyle(JournalTheme.accent)
                .frame(width: 46, height: 46)
                .background(
                    JournalTheme.accent.opacity(0.1),
                    in: RoundedRectangle(cornerRadius: 15)
                )
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(
                        .system(
                            .subheadline,
                            design: .rounded,
                            weight: .semibold
                        )
                    )

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
    }

    private var voiceMemoRow: some View {
        Button {
            voicePlayer.toggle(url: currentEntry.voiceMemoURL)
        } label: {
            HStack(alignment: .top, spacing: 14) {
                Image(
                    systemName: voicePlayer.isPlaying
                        ? "pause.fill"
                        : "play.fill"
                )
                .font(.title3.weight(.medium))
                .foregroundStyle(JournalTheme.accent)
                .frame(width: 46, height: 46)
                .background(
                    JournalTheme.accent.opacity(0.1),
                    in: RoundedRectangle(cornerRadius: 15)
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text("Voice memo")
                        .font(
                            .system(
                                .subheadline,
                                design: .rounded,
                                weight: .semibold
                            )
                        )

                    Text(
                        voicePlayer.isPlaying
                            ? "Tap to pause"
                            : "A little moment in your own voice"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            voicePlayer.isPlaying
                ? "Pause voice memo"
                : "Play voice memo"
        )
    }

    // MARK: - Shared styling

    private func sectionHeading(
        _ title: String,
        symbol: String
    ) -> some View {
        Label(title, systemImage: symbol)
            .font(
                .system(
                    .headline,
                    design: .rounded,
                    weight: .semibold
                )
            )
            .foregroundStyle(JournalTheme.accent)
            .accessibilityAddTraits(.isHeader)
    }

    private var footer: some View {
        Label("A little piece of your world.", systemImage: "leaf")
            .font(.system(.caption, design: .rounded))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
    }
}
#Preview {
    Color.white
        .ignoresSafeArea()
        .sheet(isPresented: .constant(true)) {
            EntryDetailView(
                entry: JournalEntry(
                    startDate: .now,
                    endDate: .now,
                    emotion: .calm,
                    text: """
                    A quiet walk near the water.

                    The air felt fresh, and the world slowed down.
                    """
                )
            )
            .environmentObject(JournalStore())
        }
}
