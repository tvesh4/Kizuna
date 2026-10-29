import SwiftUI

// Timeline and search card — implemented by Yeji.
struct JournalTimelineCard: View {
    let entry: JournalEntry

    @AppStorage("useEmotionColors")
    private var useEmotionColors = true

    private var accentColor: Color {
        useEmotionColors ? entry.emotion.color : Color.gray.opacity(0.15)
    }

    private var tags: [String] {
        let values = [entry.tag1, entry.tag2]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        // Avoid displaying the same tag twice.
        return values.reduce(into: [String]()) { result, tag in
            if !result.contains(tag) {
                result.append(tag)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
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
                .frame(height: 180)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .accessibilityLabel("Journal photo")
            }

            if !entry.text.trimmingCharacters(
                in: .whitespacesAndNewlines
            ).isEmpty {
                Text(entry.text)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(entry.hasPhoto ? "Photo entry" : "No written content")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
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
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(.secondarySystemGroupedBackground))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(accentColor, lineWidth: 2)
        }
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(entry.emotion.rawValue)
                .font(.system(size: 28))
                .frame(width: 48, height: 48)
                .background {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(accentColor)
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.emotion.name)
                    .font(.headline)

                Label(entry.dateRangeText, systemImage: "calendar")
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
                .font(.caption.weight(.medium))
                .foregroundStyle(.purple)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background {
                    Capsule()
                        .fill(Color.purple.opacity(0.10))
                }
        }
    }
}