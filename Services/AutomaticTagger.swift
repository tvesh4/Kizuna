import Foundation
import NaturalLanguage

enum AutomaticTagger {
    static func languageCode(title: String?, text: String) -> String? {
        let source = [title, text]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
        guard !source.isEmpty else { return nil }

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(source)
        return recognizer.dominantLanguage?.rawValue
    }

    static func tags(
        title: String?,
        text: String,
        locationName: String?,
        languageCode: String?
    ) -> [String] {
        let source = [title, text]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")

        var people: [String: Int] = [:]
        var places: [String: Int] = [:]
        var activities: [String: Int] = [:]
        var topics: [String: Int] = [:]
        var namedRanges: [Range<String.Index>] = []

        if !source.isEmpty {
            let tagger = NLTagger(tagSchemes: [.nameType, .lexicalClass])
            tagger.string = source
            let fullRange = source.startIndex..<source.endIndex
            if let languageCode {
                tagger.setLanguage(
                    NLLanguage(rawValue: languageCode),
                    range: fullRange
                )
            }

            tagger.enumerateTags(
                in: fullRange,
                unit: .word,
                scheme: .nameType,
                options: [.omitWhitespace, .omitPunctuation, .joinNames]
            ) { tag, range in
                guard let tag else { return true }

                switch tag {
                case .personalName:
                    people[normalized(source[range]), default: 0] += 1
                case .placeName:
                    places[normalized(source[range]), default: 0] += 1
                default:
                    return true
                }

                namedRanges.append(range)
                return true
            }

            tagger.enumerateTags(
                in: fullRange,
                unit: .word,
                scheme: .lexicalClass,
                options: [.omitWhitespace, .omitPunctuation]
            ) { tag, range in
                guard let tag,
                      !namedRanges.contains(where: { $0.overlaps(range) }) else {
                    return true
                }

                let value = normalized(source[range])
                guard value.rangeOfCharacter(from: .letters) != nil else {
                    return true
                }

                switch tag {
                case .verb:
                    activities[value, default: 0] += 1
                case .noun:
                    topics[value, default: 0] += 1
                default:
                    break
                }

                return true
            }
        }

        if let locationName {
            let place = normalized(locationName[...])
            if !place.isEmpty {
                places[place, default: 0] += 1
            }
        }

        let candidates: [(tag: String, count: Int, priority: Int)] =
            people.map {
                (tag: "person: \($0.key)", count: $0.value, priority: 0)
            }
            + places.map {
                (tag: "place: \($0.key)", count: $0.value, priority: 1)
            }
            + activities.map {
                (tag: "activity: \($0.key)", count: $0.value, priority: 2)
            }
            + topics.map {
                (tag: "topic: \($0.key)", count: $0.value, priority: 3)
            }

        return candidates
            .sorted {
                if $0.count != $1.count {
                    return $0.count > $1.count
                }
                if $0.priority != $1.priority {
                    return $0.priority < $1.priority
                }
                return $0.tag < $1.tag
            }
            .prefix(2)
            .map { $0.tag }
    }

    private static func normalized(_ value: Substring) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }

}
