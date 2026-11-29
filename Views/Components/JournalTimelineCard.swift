import SwiftUI
import UIKit

struct JournalTimelineCard: View {
    let entry: JournalEntry
    var onOpen: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayScale) private var displayScale
    @AppStorage("useEmotionColors")
    private var useEmotionColors = true

    private var tags: [String] {
        let values = entry.tags
            .map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            .filter { !$0.isEmpty }

        return values.reduce(into: [String]()) { result, tag in
            if !result.contains(tag) {
                result.append(tag)
            }
        }
    }

    private var surfaceTint: [Color] {
        Self.surfaceTint(for: entry, useEmotionColors: useEmotionColors)
    }

    static func surfaceTint(
        for entry: JournalEntry,
        useEmotionColors: Bool
    ) -> [Color] {
        surfaceTint(
            primary: entry.emotion,
            secondary: entry.secondaryEmotion,
            useEmotionColors: useEmotionColors
        )
    }

    static func surfaceTint(
        primary: Emotion,
        secondary: Emotion?,
        useEmotionColors: Bool
    ) -> [Color] {
        guard useEmotionColors else { return [] }
        let base = primary.color

        if let second = secondary?.color {
            return [
                base.opacity(0.45),
                base.mix(with: second, by: 0.5)
                    .mix(with: .white, by: 0.4)
                    .opacity(0.20),
                second.opacity(0.45)
            ]
        }

        return [
            base.opacity(0.45),
            base.mix(with: .white, by: 0.5).opacity(0.15),
            base.mix(with: .blue, by: 0.4).opacity(0.40)
        ]
    }

    private var dateLabel: String {
        let start = entry.startDate.formatted(
            .dateTime.month(.abbreviated).day().year()
        )

        if Calendar.current.isDate(
            entry.startDate,
            inSameDayAs: entry.endDate
        ) {
            return start
        }

        let end = entry.endDate.formatted(
            .dateTime.month(.abbreviated).day().year()
        )

        return "\(start) – \(end)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            if let data = entry.photoData,
               let image = UIImage(data: data) {
                GeometryReader { geometry in
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(
                            width: geometry.size.width,
                            height: geometry.size.height
                        )
                        .clipped()
                }
                .aspectRatio(1.55, contentMode: .fit)
                .clipShape(
                    RoundedRectangle(cornerRadius: 17)
                )
                .accessibilityLabel("Journal photo")
            } else if let drawingData = entry.drawingData {
                JournalDrawingPreview(
                    data: drawingData,
                    displayScale: displayScale
                )
                .aspectRatio(1.55, contentMode: .fit)
            }

            if entry.text.trimmingCharacters(
                in: .whitespacesAndNewlines
            ).isEmpty {
                Label(
                    entry.hasPhoto
                        ? "A moment in pictures"
                        : "A quiet moment",
                    systemImage: entry.hasPhoto ? "photo" : "leaf"
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
            } else {
                Text(JournalLinks.attributed(entry.text))
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineSpacing(5)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .journalSurface(tint: surfaceTint)
        .contentShape(
            RoundedRectangle(cornerRadius: 24)
        )
        .onTapGesture(perform: onOpen)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens this journal entry")
    }

    @ViewBuilder
    private var emojiArea: some View {
        if let second = entry.secondaryEmotion {
            ZStack {
                Text(entry.emotion.rawValue)
                    .font(.system(size: 26))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

                Text(second.rawValue)
                    .font(.system(size: 26))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
            .frame(width: 56, height: 56)
        } else {
            Text(entry.emotion.rawValue)
                .font(.system(size: 27))
                .frame(minWidth: 48, minHeight: 48)
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            emojiArea
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    if let title = entry.title, !title.isEmpty {
                        Text(title)
                            .font(
                                .system(
                                    .headline,
                                    design: .rounded,
                                    weight: .semibold
                                )
                            )
                            .foregroundStyle(.primary)
                    }

                    if !tags.isEmpty {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 8) {
                                tagLabels
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                tagLabels
                            }
                        }
                        .padding(.top, 2)
                    }
                }

                Text(dateLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
    }

    private var tagLabels: some View {
        ForEach(tags, id: \.self) { tag in
            Text("#\(tag)")
                .font(
                    .system(
                        .caption,
                        design: .rounded,
                        weight: .medium
                    )
                )
                .foregroundStyle(
                    useEmotionColors
                        ? entry.emotion.textColor
                        : JournalTheme.accent
                )
        }
    }
}
