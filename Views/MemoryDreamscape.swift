//
//  MemoryDreamscape.swift
//  Kizuna
//
//  A drifting field of memories for the Memories tab. Each visible memory
//  is a photo, a place or a tag pulled from a different journal entry.
//

import NaturalLanguage
import SwiftUI
import UIKit

struct MemoryDreamscape: View {
    let entries: [JournalEntry]
    var onOpen: (JournalEntry) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var plan: [DreamBucket] = []
    @State private var thumbnails: [UUID: UIImage] = [:]

    // MARK: - Timing and layout

    private let displayLength = 9.5
    private let gapLength = 2.0

    private var slotStagger: Double {
        (displayLength + gapLength) / 3
    }

    /// Three groups a third of a cycle apart: the two diagonal pairs and
    /// the single centre memory.
    private static let groups = [0, 2, 2, 0, 1]

    private static let zones: [CGPoint] = [
        CGPoint(x: 0.24, y: 0.24),
        CGPoint(x: 0.76, y: 0.24),
        CGPoint(x: 0.22, y: 0.74),
        CGPoint(x: 0.78, y: 0.74),
        CGPoint(x: 0.50, y: 0.49)
    ]

    private let slotCount = 5

    // MARK: - Body

    var body: some View {
        VStack(spacing: 10) {
            if entries.isEmpty {
                emptyState
            } else {
                dreamscape
            }

            if !plan.isEmpty {
                Text("Tap a memory to open it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .task(id: signature) {
            await rebuildPlan()
        }
    }

    private var signature: String {
        entries.map {
            [
                $0.id.uuidString,
                String($0.photoData?.count ?? 0),
                $0.emotion.rawValue,
                $0.tags.joined(separator: ","),
                $0.locationName ?? "",
                $0.title ?? ""
            ].joined(separator: "-")
        }
        .joined(separator: "|")
    }

    // MARK: - Empty state

    private var emptyState: some View {
        Text("Your memories will drift here once you save one.")
            .font(.system(.subheadline, design: .rounded))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 120)
            .padding(16)
            .journalSurface(radius: 18)
    }

    // MARK: - Dreamscape

    private var dreamscape: some View {
        TimelineView(
            .animation(
                minimumInterval: 1.0 / 30.0,
                paused: reduceMotion
            )
        ) { context in
            GeometryReader { proxy in
                let time = reduceMotion
                    ? 0
                    : context.date.timeIntervalSinceReferenceDate

                ZStack {
                    ForEach(0..<slotCount, id: \.self) { slot in
                        if let display = display(
                            slot: slot,
                            time: time,
                            size: proxy.size
                        ) {
                            floating(display)
                        }
                    }
                }
            }
        }
        .frame(height: 360)
        .background {
            RadialGradient(
                colors: [
                    Color.white.opacity(colorScheme == .dark ? 0.06 : 0.7),
                    JournalTheme.mint.opacity(
                        colorScheme == .dark ? 0.08 : 0.22
                    ),
                    Color.clear
                ],
                center: .center,
                startRadius: 20,
                endRadius: 260
            )
        }
    }

    private func floating(_ display: DreamDisplay) -> some View {
        Button {
            onOpen(display.dream.entry)
        } label: {
            memoryView(display.dream, item: display.item)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .position(display.point)
        .scaleEffect(display.scale)
        .opacity(display.opacity)
        .blur(radius: display.blur)
        .zIndex(display.opacity)
        .allowsHitTesting(display.opacity > 0.35)
        .accessibilityLabel(display.dream.accessibilityLabel(display.item))
        .accessibilityHint("Opens this memory")
    }

    /// Extracted memories blend into the surface: no card, chip or border.
    /// Each shows one thing only: an image, a phrase, or a place.
    @ViewBuilder
    private func memoryView(
        _ dream: DreamEntry,
        item: DreamItem
    ) -> some View {
        switch item {
        case .photo:
            if let image = thumbnails[dream.entry.id] {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 116, height: 116)
                    .mask(
                        RadialGradient(
                            stops: [
                                .init(color: .black, location: 0),
                                .init(color: .black, location: 0.45),
                                .init(color: .clear, location: 1)
                            ],
                            center: .center,
                            startRadius: 6,
                            endRadius: 52
                        )
                    )
                    .background {
                        Circle()
                            .fill(
                                dream.entry.emotion.textColor.opacity(0.38)
                            )
                            .frame(width: 150, height: 150)
                            .blur(radius: 40)
                            .accessibilityHidden(true)
                    }
                    .shadow(
                        color: dream.entry.emotion.textColor.opacity(0.5),
                        radius: 18,
                        y: 4
                    )
            }

        case .keyword(let tag):
            keywordLabel(tag)
                .foregroundStyle(.primary)
                .background {
                    textGlow(
                        keywordLabel(tag),
                        color: dream.entry.emotion.textColor
                    )
                }

        case .place(let name):
            placeLabel(name)
                .foregroundStyle(.primary)
                .background {
                    textGlow(
                        placeLabel(name),
                        color: dream.entry.emotion.textColor
                    )
                }
        }
    }

    /// A soft coloured cloud under a label, so the emotion is obvious even
    /// on thin text.
    private func textGlow(
        _ label: some View,
        color: Color
    ) -> some View {
        ZStack {
            Capsule()
                .fill(color.opacity(0.5))
                .blur(radius: 22)
                .padding(-20)

            label
                .foregroundStyle(color)
                .blur(radius: 12)
                .opacity(0.9)
        }
        .accessibilityHidden(true)
    }

    private func keywordLabel(_ tag: String) -> some View {
        Text(tag)
            .font(
                .system(
                    .title3,
                    design: .rounded,
                    weight: .medium
                )
            )
    }

    private func placeLabel(_ name: String) -> some View {
        HStack(spacing: 4) {
            Text("📍")

            Text(name)
                .font(
                    .system(
                        .title3,
                        design: .rounded,
                        weight: .medium
                    )
                )
        }
    }

    // MARK: - Timing and placement

    private struct DreamDisplay {
        let dream: DreamEntry
        let item: DreamItem
        let point: CGPoint
        let opacity: Double
        let scale: CGFloat
        let blur: CGFloat
    }

    private func display(
        slot: Int,
        time: Double,
        size: CGSize
    ) -> DreamDisplay? {
        guard slot < plan.count, !plan[slot].isEmpty else { return nil }

        let bucket = plan[slot]
        let cycleLength = displayLength + gapLength
        let group = Self.groups[slot % Self.groups.count]
        let elapsed = time - Double(group) * slotStagger
        let cycle = Int(floor(elapsed / cycleLength))
        let position = elapsed - Double(cycle) * cycleLength

        if !reduceMotion, position >= displayLength {
            return nil
        }

        let entryIndex = ((cycle % bucket.count) + bucket.count) % bucket.count
        let dream = bucket[entryIndex]
        let itemIndex = ((cycle % dream.items.count) + dream.items.count)
            % dream.items.count
        let item = dream.items[itemIndex]

        let alpha: Double

        if reduceMotion {
            alpha = 1
        } else {
            let fadeIn = 1.5
            let fadeOutStart = displayLength - 1.5

            if position < fadeIn {
                alpha = position / fadeIn
            } else if position > fadeOutStart {
                alpha = max(
                    0,
                    (displayLength - position)
                        / (displayLength - fadeOutStart)
                )
            } else {
                alpha = 1
            }
        }

        var random = SeededRandom(
            seed: UInt64(bitPattern: Int64(dream.entry.id.hashValue))
                &+ UInt64(
                    bitPattern: Int64(cycle * 7919 + slot * 104_729)
                )
        )

        let zone = Self.zones[slot % Self.zones.count]
        let jitterX = (random.unit() - 0.5) * 0.08
        let jitterY = (random.unit() - 0.5) * 0.07

        let base = CGPoint(
            x: CGFloat(zone.x + jitterX) * size.width,
            y: CGFloat(zone.y + jitterY) * size.height
        )
        let depth = random.unit()

        // A slow clockwise orbit around the landing point. With y growing
        // downward, a growing angle turns clockwise on screen.
        let radius = 20 + random.unit() * 12
        let startAngle = random.unit() * 2 * .pi
        let speed = 0.16 + random.unit() * 0.06
        let angle = startAngle + time * speed

        let point = CGPoint(
            x: base.x + CGFloat(cos(angle) * radius),
            y: base.y + CGFloat(sin(angle) * radius)
        )

        return DreamDisplay(
            dream: dream,
            item: item,
            point: point,
            opacity: alpha * (0.72 + 0.28 * depth),
            scale: CGFloat(0.86 + 0.18 * depth),
            blur: CGFloat((1 - depth) * 1.6)
        )
    }

    // MARK: - Data

    private func rebuildPlan() async {
        let sorted = JournalTheme.sorted(entries)
        let decoded = await Self.thumbnailImages(for: sorted)

        guard !Task.isCancelled else { return }

        var buckets = Array(repeating: [DreamEntry](), count: slotCount)
        var index = 0

        for entry in sorted {
            guard let dream = DreamEntry(
                entry: entry,
                hasPhoto: decoded[entry.id] != nil
            ) else {
                continue
            }

            buckets[index % slotCount].append(dream)
            index += 1
        }

        thumbnails = decoded
        plan = buckets
    }

    private static func thumbnailImages(
        for entries: [JournalEntry]
    ) async -> [UUID: UIImage] {
        let payloads: [(UUID, Data)] = entries.compactMap { entry in
            guard let data = entry.photoData else { return nil }
            return (entry.id, data)
        }

        guard !payloads.isEmpty else { return [:] }

        return await Task.detached(priority: .utility) {
            var images: [UUID: UIImage] = [:]
            let target = CGSize(width: 260, height: 260)

            for (id, data) in payloads {
                guard let image = UIImage(data: data) else { continue }
                images[id] = image.preparingThumbnail(of: target) ?? image
            }

            return images
        }.value
    }
}

// MARK: - Entry fragments

private struct DreamEntry {
    let entry: JournalEntry
    let items: [DreamItem]

    init?(entry: JournalEntry, hasPhoto: Bool) {
        var items: [DreamItem] = []

        if hasPhoto {
            items.append(.photo)
        }

        if let name = entry.locationName?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty {
            items.append(.place(name))
        }

        if let keyword = Self.keyword(for: entry) {
            items.append(.keyword(keyword))
        }

        guard !items.isEmpty else { return nil }

        self.entry = entry
        self.items = items
    }

    /// A phrase for the dreamscape: the entry title, or else a key noun
    /// phrase taken from the text. Tags are never used.
    private static func keyword(for entry: JournalEntry) -> String? {
        let phrase: String?

        if let title = entry.title?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !title.isEmpty {
            phrase = title
        } else {
            phrase = keyPhrase(from: entry.text)
        }

        return phrase.map { shortened($0, limit: phraseLimit) }
    }

    /// Keeps the drifting phrase short enough to sit in one zone.
    private static func shortened(_ text: String, limit: Int) -> String {
        guard text.count > limit else { return text }

        let allowed = text.prefix(limit - 1)
        let trimmed = allowed.lastIndex(of: " ").map { index in
            String(allowed[..<index])
        } ?? String(allowed)

        return (trimmed.isEmpty ? String(allowed) : trimmed) + "…"
    }

    private static let phraseLimit = 16

    private static func keyPhrase(from text: String) -> String? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        let tagger = NLTagger(tagSchemes: [.nameType, .lexicalClass])
        tagger.string = text
        let range = text.startIndex..<text.endIndex

        if let name = fittingName(in: text, range: range, tagger: tagger) {
            return cleanedPhrase(name)
        }

        var tokens: [Token] = []

        tagger.enumerateTags(
            in: range,
            unit: .word,
            scheme: .lexicalClass,
            options: [.omitWhitespace, .omitPunctuation]
        ) { tag, tokenRange in
            tokens.append(
                Token(word: String(text[tokenRange]), tag: tag)
            )
            return true
        }

        if let phrase = firstPair(
            in: tokens,
            tags: (.adjective, .noun),
            limit: phraseLimit
        ) {
            return cleanedPhrase(phrase)
        }

        if let phrase = firstPair(
            in: tokens,
            tags: (.noun, .noun),
            limit: phraseLimit
        ) {
            return cleanedPhrase(phrase)
        }

        if let noun = tokens.first(where: {
            $0.tag == .noun
                && isMeaningful($0.word)
                && cleanedWord($0.word).count <= phraseLimit
        }) {
            return cleanedPhrase(noun.word)
        }

        // Nothing fits: use the shortest two-word pair, cut to the limit.
        if let pair = shortestPair(in: tokens) {
            return cleanedPhrase(
                shortened(pair, limit: phraseLimit)
            )
        }

        return nil
    }

    private struct Token {
        let word: String
        let tag: NLTag?
    }

    private static func fittingName(
        in text: String,
        range: Range<String.Index>,
        tagger: NLTagger
    ) -> String? {
        var name: String?

        tagger.enumerateTags(
            in: range,
            unit: .word,
            scheme: .nameType,
            options: [.omitWhitespace, .omitPunctuation, .joinNames]
        ) { tag, tokenRange in
            guard let tag else { return true }

            switch tag {
            case .personalName, .placeName, .organizationName:
                let value = cleanedPhrase(String(text[tokenRange]))
                guard value.count >= 3,
                      value.count <= phraseLimit else {
                    return true
                }

                name = value
                return false
            default:
                return true
            }
        }

        return name
    }

    private static func firstPair(
        in tokens: [Token],
        tags: (NLTag, NLTag),
        limit: Int
    ) -> String? {
        guard tokens.count > 1 else { return nil }

        for index in 1..<tokens.count {
            let previous = tokens[index - 1]
            let current = tokens[index]

            guard previous.tag == tags.0,
                  current.tag == tags.1,
                  isMeaningful(previous.word),
                  isMeaningful(current.word) else {
                continue
            }

            let phrase = joined(previous.word, current.word)
            if phrase.count <= limit {
                return phrase
            }
        }

        return nil
    }

    private static func shortestPair(in tokens: [Token]) -> String? {
        guard tokens.count > 1 else { return nil }

        var shortest: String?

        for index in 1..<tokens.count {
            let previous = tokens[index - 1]
            let current = tokens[index]

            let isPair =
                (previous.tag == .adjective && current.tag == .noun)
                || (previous.tag == .noun && current.tag == .noun)

            guard isPair,
                  isMeaningful(previous.word),
                  isMeaningful(current.word) else {
                continue
            }

            let phrase = joined(previous.word, current.word)

            if let shortest, shortest.count <= phrase.count {
                continue
            }

            shortest = phrase
        }

        return shortest
    }

    private static func joined(_ first: String, _ second: String) -> String {
        "\(cleanedWord(first)) \(cleanedWord(second))"
    }

    private static func isMeaningful(_ word: String) -> Bool {
        let clean = cleanedWord(word)
        return clean.count >= 3
            && !stopWords.contains(clean.lowercased())
    }

    private static func cleanedWord(_ word: String) -> String {
        word.trimmingCharacters(in: .punctuationCharacters)
    }

    private static let stopWords: Set<String> = [
        "all", "also", "and", "any", "are", "but", "can", "day", "did",
        "does", "doing", "done", "for", "from", "get", "got", "had",
        "has", "have", "her", "here", "him", "his", "how", "into", "its",
        "just", "like", "lot", "made", "make", "many", "more", "most",
        "much", "not", "now", "off", "one", "only", "other", "our", "out",
        "over", "really", "said", "she", "should", "some", "something",
        "still", "such", "than", "that", "the", "their", "them", "then",
        "there", "these", "they", "thing", "things", "this", "those",
        "through", "time", "today", "too", "very", "was", "way", "were",
        "what", "when", "where", "which", "while", "who", "will", "with",
        "would", "you", "your"
    ]

    private static func cleanedPhrase(_ phrase: String) -> String {
        var value = phrase
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: .punctuationCharacters)

        if let first = value.first {
            value = first.uppercased() + value.dropFirst()
        }

        return value
    }

    func accessibilityLabel(_ item: DreamItem) -> String {
        switch item {
        case .photo:
            return "Photo memory, \(entry.title ?? entry.emotion.name)"
        case .place(let name):
            return "Place, \(name)"
        case .keyword(let tag):
            return "Keyword, \(tag)"
        }
    }
}

private enum DreamItem {
    case photo
    case place(String)
    case keyword(String)
}

private typealias DreamBucket = [DreamEntry]

// MARK: - Deterministic randomness

/// Small reproducible generator so each slot can be computed from the
/// clock alone, with no stored state.
private struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }

    mutating func unit() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }
}
