//
//  MoodSuggester.swift
//  Kizuna
//

import Foundation
import NaturalLanguage

struct MoodSuggestion {
    /// Clear enough to apply automatically.
    var confident: Emotion?
    /// Shown as chips for the user to pick.
    var options: [Emotion]
}

/// On-device mood suggestions from a Core ML text classifier trained in
/// Create ML (see `ML/`).
final class MoodSuggester {
    static let shared = MoodSuggester()

    /// Validated post-processing rule (see ML/ML_discovery.md). The model is
    /// unchanged; this only reinterprets its label probabilities.
    private static let rule = MoodRule.named(.digitguard8)
    private static let minimumWords = 5
    private static let maxCharacters = 2_000

    private let model: NLModel?

    private init() {
        guard let url = Bundle.main.url(
            forResource: "MoodClassifier",
            withExtension: "mlmodelc"
        ) else {
            model = nil
            return
        }

        guard let loaded = try? NLModel(contentsOf: url) else {
            model = nil
            return
        }

        #if targetEnvironment(simulator)
        Self.configureSimulatorEmbeddingCache(for: loaded)
        #endif

        model = loaded
    }

    #if targetEnvironment(simulator)
    /// In the iOS Simulator, `NLContextualEmbedding` defaults `_cachePath` to
    /// `/private/var/db/com.apple.naturallanguaged`, which points to the macOS
    /// host filesystem and fails with EACCES when compiling `mBERT.bundle`.
    private static func configureSimulatorEmbeddingCache(for model: NLModel) {
        guard let modelClass = object_getClass(model),
              let implIvar = class_getInstanceVariable(modelClass, "_modelImpl"),
              let impl = object_getIvar(model, implIvar) as AnyObject?,
              let implClass = object_getClass(impl),
              let ceIvar = class_getInstanceVariable(implClass, "_contextualEmbedding"),
              let ce = object_getIvar(impl, ceIvar) as AnyObject?,
              let ceClass = object_getClass(ce),
              let cacheIvar = class_getInstanceVariable(ceClass, "_cachePath") else {
            return
        }

        let cacheURL = FileManager.default
            .urls(for: .cachesDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("com.apple.naturallanguaged", isDirectory: true)
            ?? FileManager.default.temporaryDirectory
                .appendingPathComponent("com.apple.naturallanguaged", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: cacheURL,
            withIntermediateDirectories: true
        )
        object_setIvar(ce, cacheIvar, cacheURL.path as NSString)
    }
    #endif

    /// - Clear winner: `confident` is set and applied automatically.
    /// - Close top two: both moods as `options`, nothing applied.
    /// - Otherwise: no suggestion. Calm is never suggested on its own.
    func suggestion(for text: String) async -> MoodSuggestion {
        guard let model else { return MoodSuggestion(confident: nil, options: []) }
        return await Task.detached(priority: .userInitiated) {
            MoodSuggester.suggestion(for: text, model: model)
        }.value
    }

    static func suggestion(for text: String, model: NLModel) -> MoodSuggestion {
        let limited = String(text.prefix(maxCharacters))
        guard wordCount(limited) >= minimumWords else {
            return MoodSuggestion(confident: nil, options: [])
        }
        let result = rule.evaluate(text: limited, model: model)
        return MoodSuggestion(
            confident: result.confident.flatMap(emotion(named:)),
            options: result.chips.compactMap(emotion(named:))
        )
    }

    private static func emotion(named label: String) -> Emotion? {
        Emotion.allCases.first { $0.name == label }
    }

    private static func wordCount(_ text: String) -> Int {
        text.split { $0.isWhitespace || $0.isNewline }.count
    }
}
