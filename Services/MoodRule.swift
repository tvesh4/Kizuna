// MoodRule.swift — the frozen post-processing rule.
// Model: MoodClassifier.mlmodelc (untrained copy, never modified).
import Foundation
import NaturalLanguage

enum CalmMode {
    /// Calm can never be output (dropped before ranking).
    case off
    /// Calm only when the lexicon positively detects a calm word.
    case lexicon
}

enum GuardMode {
    /// No first-person / ! / ? marker => never output.
    case hardOn
    /// No guard.
    case off
    /// Silence only when there is no first-person marker AND the text has a digit.
    case digit
    /// Silence only when there is no marker AND (a digit OR fewer than 8 words).
    case digit8
}

struct MoodRule {
    var w = 0.3
    var tau = 0.05
    var r = 0.8
    var k = 0.6
    var calm = CalmMode.lexicon
    var guardMode = GuardMode.hardOn
    var autoEnabled = false

    enum Config: String {
        case strict, safe, wide, digitguard, digitguard8
    }

    static func named(_ name: Config) -> MoodRule {
        var rule = MoodRule()
        switch name {
        case .strict:
            rule.calm = .off
            rule.guardMode = .hardOn
            rule.k = 1.0
        case .safe:
            rule.calm = .lexicon
            rule.guardMode = .hardOn
            rule.k = 0.6
        case .wide:
            rule.calm = .lexicon
            rule.guardMode = .off
            rule.k = 0.6
        case .digitguard:
            rule.calm = .lexicon
            rule.guardMode = .digit
            rule.k = 0.6
        case .digitguard8:
            rule.calm = .lexicon
            rule.guardMode = .digit8
            rule.k = 0.6
        }
        rule.autoEnabled = (name == .digitguard8)
        return rule
    }

    /// First-person / exclamation marker required by the hard guard.
    static func hasMarker(_ text: String) -> Bool {
        let t = " " + text.lowercased() + " "
        if t.contains(" i ") || t.contains("i'm") || t.contains(" my ")
            || t.contains(" we ") || t.contains(" me ") { return true }
        return text.contains("!") || text.contains("?")
    }

    /// Any ASCII digit in the entry.
    static func hasDigit(_ text: String) -> Bool {
        text.contains { $0 >= "0" && $0 <= "9" }
    }

    static func wordCount(_ text: String) -> Int {
        text.split { $0.isWhitespace || $0.isNewline }.count
    }

    /// One entry in, one suggestion out. `confident` is nil whenever the auto-set
    /// step is disabled or its conditions fail; the caller shows `chips`.
    func evaluate(text: String, model: NLModel) -> (confident: String?, chips: [String]) {
        let moods = calm == .lexicon
            ? lexiconMoods
            : lexiconMoods.filter { $0 != "Calm" }

        // 1. Model signal: max raw probability per label over the clauses.
        var probability = Dictionary(uniqueKeysWithValues: moods.map { ($0, 0.0) })
        var ratio = 0.0
        for clause in clauses(in: text) {
            let hypotheses = model.predictedLabelHypotheses(for: clause, maximumCount: 6)
            for mood in moods where mood != "Calm" {
                probability[mood] = max(probability[mood]!, hypotheses[mood] ?? 0)
            }
            if moods.contains("Calm") {
                probability["Calm"] = max(probability["Calm"]!, hypotheses["Calm"] ?? 0)
            }
            let calmP = hypotheses["Calm"] ?? 0
            let topNonCalm = lexiconMoods
                .filter { $0 != "Calm" }
                .map { hypotheses[$0] ?? 0 }
                .max() ?? 0
            ratio = max(ratio, calmP <= 1e-9 ? .infinity : topNonCalm / calmP)
        }

        // 2. Lexicon signal, normalised to its own maximum.
        let match = lexiconMatch(text)
        let lexiconMax = max(1.0, moods.map { match.scores[$0] ?? 0 }.max() ?? 0)

        // 3. Combined score. Calm exists only when the lexicon names it.
        var score = [String: Double]()
        for mood in moods {
            let normalised = (match.scores[mood] ?? 0) / lexiconMax
            if mood == "Calm" && (match.scores["Calm"] ?? 0) <= 0 {
                score[mood] = 0
            } else {
                score[mood] = probability[mood]! + w * normalised
            }
        }
        let ranked = moods.enumerated().sorted {
            score[$0.element]! != score[$1.element]!
                ? score[$0.element]! > score[$1.element]!
                : $0.offset < $1.offset
        }.map { $0.element }

        // 4. Gates.
        guard let top = ranked.first, score[top]! >= tau else { return (nil, []) }
        if ratio < r && (match.scores[top] ?? 0) <= 0 { return (nil, []) }

        // 5. Guard.
        switch guardMode {
        case .hardOn:
            if !MoodRule.hasMarker(text) { return (nil, []) }
        case .off:
            break
        case .digit:
            if !MoodRule.hasMarker(text) && MoodRule.hasDigit(text) { return (nil, []) }
        case .digit8:
            if !MoodRule.hasMarker(text)
                && (MoodRule.hasDigit(text) || MoodRule.wordCount(text) < 8) {
                return (nil, [])
            }
        }

        // 6. Chips.
        var chips = [top]
        if ranked.count > 1 {
            let second = ranked[1]
            if k >= 1.0 || score[second]! >= k * score[top]! { chips.append(second) }
        }

        // 7. Auto-set: rare and conservative. Requires one non-Calm chip,
        //    a positive lexicon hit for that mood, and a clear model margin.
        var confident: String? = nil
        if autoEnabled && chips.count == 1 && top != "Calm" {
            let p1 = probability[top]!
            let p2 = moods.filter { $0 != top }.map { probability[$0]! }.max() ?? 0
            let supported = (match.scores[top] ?? 0) > 0
            if supported && p1 >= 0.6 && p1 >= 6 * p2 { confident = top }
        }
        return (confident, chips)
    }
}
