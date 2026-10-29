import SwiftUI
import UIKit

struct JournalTimelineCard: View {
    let entry: JournalEntry

    @AppStorage("useEmotionColors")
    private var useEmotionColors = true

    private var tags: [String] {
        let values = [entry.tag1, entry.tag2]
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
                .frame(height: 200)
                .clipShape(
                    RoundedRectangle(cornerRadius: 17)
                )
                .accessibilityLabel("Journal photo")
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
                Text(entry.text)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineSpacing(5)
                    .lineLimit(5)
                    .frame(maxWidth: .infinity, alignment: .leading)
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
            }

            Divider()
                .opacity(0.5)

            HStack(spacing: 5) {
                Image(systemName: "pencil.line")
                Text("Tap to edit")

                Spacer()

                Image(systemName: "arrow.up.right")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .journalSurface()
        .contentShape(
            RoundedRectangle(cornerRadius: 24)
        )
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(entry.emotion.rawValue)
                .font(.system(size: 27))
                .frame(width: 52, height: 52)
                .background {
                    RoundedRectangle(cornerRadius: 17)
                        .fill(
                            useEmotionColors
                                ? entry.emotion.color
                                : JournalTheme.accent.opacity(0.10)
                        )
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(entry.emotion.name)
                    .font(
                        .system(
                            .headline,
                            design: .rounded,
                            weight: .semibold
                        )
                    )
                    .foregroundStyle(.primary)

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
                .foregroundStyle(JournalTheme.accent)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background {
                    Capsule()
                        .fill(JournalTheme.accent.opacity(0.08))
                }
        }
    }
}
