import Foundation
import FoundationModels

@Generable
struct JournalAssistResult {
    @Guide(description: "Factual recap in two or three short sentences.")
    var recap: String

    @Guide(description: "Brief title. Return only the title.")
    var title: String

    @Guide(description: "One concise journal tag.")
    var tag1: String

    @Guide(description: "A second concise journal tag.")
    var tag2: String

    @Guide(description: "Reflection question matched to mood and entry length.")
    var prompt1: String

    @Guide(description: "A different reflection question matched to mood and entry length.")
    var prompt2: String

    @Guide(description: "Another reflection question matched to mood and entry length.")
    var prompt3: String
}

enum WritingSuggestionService {
    enum Availability {
        case available
        case unavailable(String)
    }

    enum SuggestionError: LocalizedError {
        case unavailable(String)
        case generationFailed(String)
        case requestFailed
        case invalidResponse

        var errorDescription: String? {
            switch self {
            case .unavailable(let reason):
                return reason
            case .generationFailed(let message):
                return message
            case .requestFailed:
                return "Apple’s on-device model encountered an unexpected error. Check Apple Intelligence availability and try again."
            case .invalidResponse:
                return "The on-device model returned no usable title or reflection questions. Try again."
            }
        }
    }

    private static let instructions = """
    You are a private journal assistant. Use only supplied details; do not invent \
    events or diagnose. Be warm, concise, and nonjudgmental. Return a factual recap, \
    title, two tags, and three distinct questions matched to the entry's mood and \
    length.
    """
    private static let maximumRetryCount = 2

    static func availability() -> Availability {
        let model = SystemLanguageModel.default
        guard case .available = model.availability else {
            if case .unavailable(let reason) = model.availability {
                switch reason {
                case .deviceNotEligible:
                    return .unavailable("This device doesn't support Apple Intelligence.")
                case .appleIntelligenceNotEnabled:
                    return .unavailable("Turn on Apple Intelligence in Settings to use Assist.")
                case .modelNotReady:
                    return .unavailable("The on-device model is still preparing. Try again shortly.")
                @unknown default:
                    return .unavailable("The on-device model is unavailable.")
                }
            }
            return .unavailable("The on-device model is unavailable.")
        }
        return .available
    }

    static func suggestions(
        for text: String,
        title: String?,
        emotion: Emotion,
        tags: [String],
        startDate: Date,
        endDate: Date
    ) async throws -> JournalAssistResult {
        try await request(
            for: String(text.prefix(4_000)),
            title: title,
            emotion: emotion,
            tags: tags,
            startDate: startDate,
            endDate: endDate,
            attempt: 0
        )
    }

    private static func request(
        for text: String,
        title: String?,
        emotion: Emotion,
        tags: [String],
        startDate: Date,
        endDate: Date,
        attempt: Int
    ) async throws -> JournalAssistResult {
        if case .unavailable(let reason) = availability() {
            throw SuggestionError.unavailable(reason)
        }

        let session = LanguageModelSession(instructions: instructions)
        let formatter = DateIntervalFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        let dateRange = formatter.string(from: startDate, to: endDate)
        let wordCount = text.split(whereSeparator: \.isWhitespace).count
        let context = """
        Date range: \(dateRange)
        Current title: \(title.flatMap { $0.isEmpty ? nil : $0 } ?? "(none)")
        Current mood: \(emotion.name)
        Current tags: \(tags.filter { !$0.isEmpty }.joined(separator: ", "))
        Journal text word count: \(wordCount)
        Journal text:
        \(text.isEmpty ? "(The entry is blank.)" : text)
        """

        do {
            let response = try await session.respond(
                to: context,
                generating: JournalAssistResult.self
            )
            return try normalized(response.content)
        } catch let error as LanguageModelSession.GenerationError {
            print("GenerationError:", error)
            if attempt < maximumRetryCount, shouldRetry(error) {
                try await waitBeforeRetry(attempt)
                return try await request(
                    for: text,
                    title: title,
                    emotion: emotion,
                    tags: tags,
                    startDate: startDate,
                    endDate: endDate,
                    attempt: attempt + 1
                )
            }
            throw friendlyError(for: error)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as SuggestionError {
            guard case .invalidResponse = error,
                  attempt < maximumRetryCount else {
                throw error
            }
            try await waitBeforeRetry(attempt)
            return try await request(
                for: text,
                title: title,
                emotion: emotion,
                tags: tags,
                startDate: startDate,
                endDate: endDate,
                attempt: attempt + 1
            )
        } catch {
            print("Suggestion request failed:", error)
            throw SuggestionError.requestFailed
        }
    }

    private static func shouldRetry(
        _ error: LanguageModelSession.GenerationError
    ) -> Bool {
        switch error {
        case .assetsUnavailable, .decodingFailure, .concurrentRequests, .rateLimited:
            return true
        default:
            return false
        }
    }

    private static func waitBeforeRetry(_ attempt: Int) async throws {
        try Task.checkCancellation()
        try await Task.sleep(for: .milliseconds(1_000 * (attempt + 1)))
        try Task.checkCancellation()
    }

    private static func friendlyError(
        for error: LanguageModelSession.GenerationError
    ) -> SuggestionError {
        let message: String
        switch error {
        case .exceededContextWindowSize:
            message = "This entry is too long to process. Shorten it and try again."
        case .assetsUnavailable:
            message = "Apple Intelligence resources are unavailable. Try again later."
        case .guardrailViolation:
            message = "The on-device model couldn't make suggestions for this entry."
        case .refusal:
            message = "The on-device model couldn't provide suggestions for this entry."
        case .unsupportedLanguageOrLocale:
            message = "Assist doesn't support this language or locale yet."
        case .rateLimited:
            message = "Assist is temporarily busy. Wait a moment and try again."
        case .concurrentRequests:
            message = "Another on-device request is still in progress. Try again shortly."
        case .decodingFailure:
            message = "The on-device model couldn't format its suggestions. Try again."
        case .unsupportedGuide:
            message = "The on-device model couldn't use this suggestion format."
        default:
            message = "On-device suggestions couldn't be generated. Try again."
        }
        return .generationFailed(message)
    }

    private static func normalized(
        _ result: JournalAssistResult
    ) throws -> JournalAssistResult {
        var result = result
        result.recap = result.recap.trimmingCharacters(in: .whitespacesAndNewlines)
        result.title = result.title.trimmingCharacters(in: .whitespacesAndNewlines)
        result.tag1 = normalizedTag(result.tag1)
        result.tag2 = normalizedTag(result.tag2)
        if result.tag1.caseInsensitiveCompare(result.tag2) == .orderedSame {
            result.tag2 = ""
        }

        result.prompt1 = normalizedQuestion(result.prompt1)
        result.prompt2 = normalizedQuestion(result.prompt2)
        result.prompt3 = normalizedQuestion(result.prompt3)
        let prompts = [result.prompt1, result.prompt2, result.prompt3]
        guard !result.title.isEmpty || prompts.contains(where: { !$0.isEmpty }) else {
            throw SuggestionError.invalidResponse
        }
        return result
    }

    private static func normalizedTag(_ tag: String) -> String {
        var tag = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        while tag.hasPrefix("#") {
            tag.removeFirst()
        }
        return tag.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func normalizedQuestion(_ prompt: String) -> String {
        let prompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !prompt.hasSuffix("?") else { return prompt }
        return prompt + "?"
    }
}
