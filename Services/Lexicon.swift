// Mood lexicon + clause splitter for the shipped rule.
// Cleaned: no negation logic (the rule ignores negation by design), and the
// forms that were written while looking at the tuning sets are removed.
import Foundation

struct LexiconEntry {
    let mood: String
    let weight: Double
    let forms: [String]
}

let moodLexicon: [LexiconEntry] = [
    // Excited
    LexiconEntry(mood: "Excited", weight: 1.0, forms: ["excited", "exciting", "excitement"]),
    LexiconEntry(mood: "Excited", weight: 1.5, forms: ["thrilled", "ecstatic", "overjoyed"]),
    LexiconEntry(mood: "Excited", weight: 1.2, forms: ["thrilling", "pumped", "stoked", "hyped", "elated"]),
    LexiconEntry(mood: "Excited", weight: 1.0, forms: ["eager", "enthusiastic", "keen"]),
    LexiconEntry(mood: "Excited", weight: 1.1, forms: ["delighted", "over the moon"]),
    LexiconEntry(mood: "Excited", weight: 1.0, forms: ["looking forward", "look forward"]),
    LexiconEntry(mood: "Excited", weight: 1.5, forms: ["can't wait", "cant wait", "cannot wait"]),
    LexiconEntry(mood: "Excited", weight: 0.7, forms: ["amazing", "awesome", "incredible", "fantastic", "brilliant"]),
    LexiconEntry(mood: "Excited", weight: 0.9, forms: ["celebrate", "celebrating", "celebration", "cheering"]),
    LexiconEntry(mood: "Excited", weight: 0.8, forms: ["won", "achieved"]),
    LexiconEntry(mood: "Excited", weight: 0.8, forms: ["proud", "smiling", "laughing", "laughter"]),
    LexiconEntry(mood: "Excited", weight: 0.5, forms: ["finally", "good news"]),
    // Love
    LexiconEntry(mood: "Love", weight: 1.0, forms: ["love", "loved", "loves"]),
    LexiconEntry(mood: "Love", weight: 1.2, forms: ["adore", "adored", "adoring"]),
    LexiconEntry(mood: "Love", weight: 1.0, forms: ["cherish", "cherished", "affectionate", "affection"]),
    LexiconEntry(mood: "Love", weight: 1.0, forms: ["grateful", "thankful", "gratitude"]),
    LexiconEntry(mood: "Love", weight: 1.1, forms: ["beloved", "my darling", "soulmate"]),
    LexiconEntry(mood: "Love", weight: 0.8, forms: ["fond", "dear", "darling", "sweet"]),
    LexiconEntry(mood: "Love", weight: 0.9, forms: ["hug", "hugged", "hugs", "cuddle", "cuddled", "cuddles", "kiss", "kissed"]),
    LexiconEntry(mood: "Love", weight: 0.7, forms: ["cared", "caring", "kindness", "warm", "warmth", "tender"]),
    LexiconEntry(mood: "Love", weight: 0.6, forms: ["family", "my mum", "my dad", "my sister", "my brother"]),
    // Calm
    LexiconEntry(mood: "Calm", weight: 1.0, forms: ["calm", "calmer", "peaceful", "peace", "relaxed", "serene", "tranquil"]),
    LexiconEntry(mood: "Calm", weight: 0.9, forms: ["relax", "relaxing", "content", "contented", "settled", "unhurried"]),
    LexiconEntry(mood: "Calm", weight: 1.1, forms: ["relieved", "relief", "at ease", "no rush"]),
    LexiconEntry(mood: "Calm", weight: 0.9, forms: ["easy"]),
    LexiconEntry(mood: "Calm", weight: 0.7, forms: ["quiet", "gentle", "gently", "softly", "slow", "cosy", "cozy"]),
    LexiconEntry(mood: "Calm", weight: 0.6, forms: ["restful", "rest", "sleepy", "linger"]),
    // Sad
    LexiconEntry(mood: "Sad", weight: 1.0, forms: ["sad", "sadness", "unhappy", "down"]),
    LexiconEntry(mood: "Sad", weight: 1.2, forms: ["miserable", "hopeless", "despair", "gloomy"]),
    LexiconEntry(mood: "Sad", weight: 1.4, forms: ["grief", "grieving", "sorrow", "heartbroken", "heartbreak"]),
    LexiconEntry(mood: "Sad", weight: 1.0, forms: ["cry", "cried", "crying", "tears", "teary", "wept"]),
    LexiconEntry(mood: "Sad", weight: 0.9, forms: ["miss", "missed", "missing"]),
    LexiconEntry(mood: "Sad", weight: 1.1, forms: ["lonely", "loss", "lost"]),
    LexiconEntry(mood: "Sad", weight: 0.8, forms: ["alone", "empty", "gone", "ache", "aching"]),
    LexiconEntry(mood: "Sad", weight: 1.0, forms: ["hurt", "hurting", "disappointed", "disappointment", "regret"]),
    LexiconEntry(mood: "Sad", weight: 1.3, forms: ["passed away", "died", "death", "funeral", "bury"]),
    // Angry
    LexiconEntry(mood: "Angry", weight: 1.0, forms: ["angry", "anger", "mad", "annoyed", "irritated"]),
    LexiconEntry(mood: "Angry", weight: 1.5, forms: ["furious", "fury", "livid", "outraged"]),
    LexiconEntry(mood: "Angry", weight: 1.4, forms: ["rage", "raging", "fuming"]),
    LexiconEntry(mood: "Angry", weight: 1.1, forms: ["resent", "resentful", "indignant", "bitter", "insult", "insulted"]),
    LexiconEntry(mood: "Angry", weight: 0.9, forms: ["annoying", "irritating", "unfair", "rude", "disrespect"]),
    LexiconEntry(mood: "Angry", weight: 1.2, forms: ["hate", "hated", "fed up", "sick of"]),
    LexiconEntry(mood: "Angry", weight: 1.0, forms: ["yelled", "yelling", "shouted", "shouting", "scream", "screamed"]),
    LexiconEntry(mood: "Angry", weight: 0.9, forms: ["argue", "argued", "argument", "lied", "blamed"]),
    LexiconEntry(mood: "Angry", weight: 0.8, forms: ["ignored", "ridiculous", "slammed"]),
    // Anxious
    LexiconEntry(mood: "Anxious", weight: 1.0, forms: ["anxious", "anxiety", "worried", "worry", "worrying"]),
    LexiconEntry(mood: "Anxious", weight: 1.0, forms: ["nervous", "uneasy", "tense", "apprehensive", "jittery"]),
    LexiconEntry(mood: "Anxious", weight: 1.5, forms: ["terrified", "terrifying", "panic", "panicked", "panicking"]),
    LexiconEntry(mood: "Anxious", weight: 1.3, forms: ["dread", "dreading", "fear", "fearful", "freaking"]),
    LexiconEntry(mood: "Anxious", weight: 1.1, forms: ["scared", "afraid", "stressed", "stress"]),
    LexiconEntry(mood: "Anxious", weight: 0.9, forms: ["shaking", "shaky", "trembling", "restless", "sleepless", "palpitations"]),
    LexiconEntry(mood: "Anxious", weight: 1.0, forms: ["can't sleep", "cant sleep"]),
    LexiconEntry(mood: "Anxious", weight: 0.9, forms: ["overthink", "overthinking", "racing"]),
    LexiconEntry(mood: "Anxious", weight: 1.2, forms: ["butterflies", "clench"]),
]

/// (form, mood, weight), longest form first so phrases win over their parts.
let lexiconForms: [(form: String, mood: String, weight: Double)] = {
    var f: [(String, String, Double)] = []
    for entry in moodLexicon {
        for form in entry.forms { f.append((form, entry.mood, entry.weight)) }
    }
    return f.sorted { $0.0.count > $1.0.count }
}()

let lexiconMoods = ["Excited", "Love", "Calm", "Sad", "Angry", "Anxious"]

/// Project clause splitter: , . ! ? ; newline and " but " / " yet ".
func clauses(in text: String) -> [String] {
    let joined = text
        .replacingOccurrences(of: " but ", with: ", ", options: .caseInsensitive)
        .replacingOccurrences(of: " yet ", with: ", ", options: .caseInsensitive)
    var parts: [String] = []
    var current = ""
    for character in joined {
        if ",.!?;\n".contains(character) {
            parts.append(current)
            current = ""
        } else {
            current.append(character)
        }
    }
    parts.append(current)
    return parts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
}

struct LexiconMatch {
    var scores: [String: Double] = [:]
    var hitCount: Int = 0
}

/// Sums the weights of the lexicon forms present in the entry. Each character
/// span is counted once, so "freaking out" does not also score "freaking".
func lexiconMatch(_ text: String) -> LexiconMatch {
    var result = LexiconMatch()
    for clause in clauses(in: text) {
        let haystack = clause.lowercased().replacingOccurrences(of: "\u{2019}", with: "'") as NSString
        var consumed: [NSRange] = []
        for entry in lexiconForms {
            var position = 0
            while position <= haystack.length {
                let range = haystack.range(
                    of: entry.form,
                    options: [],
                    range: NSRange(location: position, length: haystack.length - position)
                )
                if range.location == NSNotFound || range.length == 0 { break }
                let beforeOK = range.location == 0
                    || !Character(UnicodeScalar(haystack.character(at: range.location - 1))!).isLetter
                let after = range.location + range.length
                let afterOK = after >= haystack.length
                    || !Character(UnicodeScalar(haystack.character(at: after))!).isLetter
                let overlaps = consumed.contains { NSIntersectionRange($0, range).length > 0 }
                if beforeOK && afterOK && !overlaps {
                    result.scores[entry.mood, default: 0] += entry.weight
                    result.hitCount += 1
                    consumed.append(range)
                }
                position = range.location + range.length
            }
        }
    }
    return result
}
