import SwiftUI

// MARK: - Suggestion types

enum AssistSuggestion {
    case recap(String)
    case title(String)
    case tags(String, String)
    case prompt(String)

    var id: String {
        switch self {
        case .recap:
            return "recap"
        case .title:
            return "title"
        case .tags:
            return "tags"
        case .prompt(let value):
            return "prompt-\(value)"
        }
    }
}

// MARK: - Assist sheet

struct AssistSheet: View {
    let isEnabled: Bool
    let text: String
    let title: String?
    let emotion: Emotion
    let tag1: String
    let tag2: String
    let startDate: Date
    let endDate: Date
    let onAccept: (AssistSuggestion) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var availability:
        WritingSuggestionService.Availability?

    @State private var result: JournalAssistResult?
    @State private var errorMessage: String?
    @State private var isGenerating = false
    @State private var generationTask: Task<Void, Never>?
    @State private var dismissedSuggestions: Set<String> = []

    // MARK: - Derived state

    private var hasText: Bool {
        !text.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty
    }

    private var isAvailable: Bool {
        if case .available = availability {
            return true
        }

        return false
    }

    private var canGenerate: Bool {
        isEnabled
            && isAvailable
            && hasText
            && !isGenerating
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    availabilityCard

                    if let errorMessage {
                        errorCard(errorMessage)
                    }

                    if isGenerating {
                        loadingCard
                    } else if let result {
                        suggestions(result)
                    } else if !hasText {
                        emptyEntryCard
                    } else {
                        generateButton
                    }
                }
                .padding(20)
            }
            .background(JournalBackground())
            .navigationTitle("Assist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        generationTask?.cancel()
                        dismiss()
                    }
                }
            }
            .task {
                // Checking availability does not generate suggestions.
                availability = WritingSuggestionService.availability()
            }
            .onDisappear {
                generationTask?.cancel()
            }
        }
        .tint(JournalTheme.accent)
    }

    // MARK: - Status cards

    private var availabilityCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                "On-device AI",
                systemImage: "iphone"
            )
            .font(.headline)
            .foregroundStyle(JournalTheme.accent)

            if !isEnabled {
                Text(
                    "AI Writing Suggestions are turned off in "
                    + "Settings. Turn them on to use Assist."
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
            } else {
                switch availability {
                case .available:
                    Text(
                        "Tap Generate suggestions to use Apple’s "
                        + "on-device language model. Your journal text "
                        + "stays on this device. Nothing is added until "
                        + "you accept a suggestion."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                case .unavailable(let reason):
                    Text(reason)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Button("Check again") {
                        availability =
                            WritingSuggestionService.availability()
                    }
                    .buttonStyle(.bordered)

                case nil:
                    Text(
                        "Checking Apple Intelligence availability…"
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .journalSurface(radius: 18)
    }

    private func errorCard(_ message: String) -> some View {
        Text(message)
            .font(.subheadline)
            .foregroundStyle(.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .journalSurface(radius: 16)
    }

    private var loadingCard: some View {
        ProgressView("Generating on-device suggestions…")
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .journalSurface(radius: 16)
    }

    private var emptyEntryCard: some View {
        Text(
            "Write some entry text before generating suggestions. "
            + "A title alone isn’t enough."
        )
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .journalSurface(radius: 16)
    }

    private var generateButton: some View {
        Button(action: generate) {
            Label(
                errorMessage == nil
                    ? "Generate suggestions"
                    : "Try again",
                systemImage: errorMessage == nil
                    ? "sparkles"
                    : "arrow.clockwise"
            )
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(!canGenerate)
        .accessibilityLabel(
            errorMessage == nil
                ? "Generate on-device title, tags, recap, "
                    + "and reflection questions"
                : "Try generating on-device suggestions again"
        )
    }

    // MARK: - Generated suggestions

    private func suggestions(
        _ result: JournalAssistResult
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Suggestions")
                .font(.title3.weight(.semibold))

            Text(
                "AI suggestions can miss context. "
                + "Keep only what feels right to you."
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            if !result.recap.isEmpty {
                suggestionCard(
                    id: "recap",
                    title: "Range recap",
                    content: result.recap,
                    suggestion: .recap(result.recap)
                )
            }

            if !result.title.isEmpty {
                suggestionCard(
                    id: "title",
                    title: "Title",
                    content: result.title,
                    suggestion: .title(result.title)
                )
            }

            let tags = [result.tag1, result.tag2].filter {
                !$0.isEmpty
            }

            if !tags.isEmpty {
                suggestionCard(
                    id: "tags",
                    title: "Tags",
                    content: tags
                        .map { "#\($0)" }
                        .joined(separator: "  "),
                    suggestion: .tags(
                        result.tag1,
                        result.tag2
                    )
                )
            }

            let prompts = [
                result.prompt1,
                result.prompt2,
                result.prompt3
            ]

            if prompts.contains(where: { !$0.isEmpty }) {
                Text("Reflection questions")
                    .font(.headline)
                    .padding(.top, 4)

                ForEach(
                    Array(prompts.enumerated()),
                    id: \.offset
                ) { item in
                    if !item.element.isEmpty {
                        suggestionCard(
                            id: "prompt-\(item.offset)",
                            title: "Question",
                            content: item.element,
                            suggestion: .prompt(item.element)
                        )
                    }
                }
            }
        }
    }

    // MARK: - Suggestion card

    @ViewBuilder
    private func suggestionCard(
        id: String,
        title: String,
        content: String,
        suggestion: AssistSuggestion
    ) -> some View {
        if !dismissedSuggestions.contains(id) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title)
                        .font(.subheadline.weight(.semibold))

                    Spacer(minLength: 8)

                    Label(
                        "On-device",
                        systemImage: "iphone"
                    )
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                }

                Text(content)
                    .font(.body)
                    .frame(
                        maxWidth: .infinity,
                        alignment: .leading
                    )
                    .textSelection(.enabled)

                ViewThatFits(in: .horizontal) {
                    HStack {
                        acceptButton(
                            suggestion,
                            id: id,
                            title: title
                        )

                        dismissButton(
                            id: id,
                            title: title
                        )
                    }

                    VStack(alignment: .leading) {
                        acceptButton(
                            suggestion,
                            id: id,
                            title: title
                        )

                        dismissButton(
                            id: id,
                            title: title
                        )
                    }
                }
            }
            .padding(14)
            .journalSurface(radius: 16)
        }
    }

    private func acceptButton(
        _ suggestion: AssistSuggestion,
        id: String,
        title: String
    ) -> some View {
        Button("Accept") {
            onAccept(suggestion)

            // Use the card's ID, including for reflection questions.
            dismissedSuggestions.insert(id)
        }
        .buttonStyle(.borderedProminent)
        .accessibilityLabel(
            "Accept \(title.lowercased()) suggestion"
        )
    }

    private func dismissButton(
        id: String,
        title: String
    ) -> some View {
        Button("Dismiss", role: .cancel) {
            dismissedSuggestions.insert(id)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel(
            "Dismiss \(title.lowercased()) suggestion"
        )
    }

    // MARK: - LLM generation

    @MainActor
    private func generate() {
        guard isEnabled,
              hasText,
              !isGenerating else {
            return
        }

        // Refresh availability in case it changed after opening.
        let currentAvailability =
            WritingSuggestionService.availability()

        availability = currentAvailability

        guard case .available = currentAvailability else {
            return
        }

        generationTask?.cancel()

        isGenerating = true
        errorMessage = nil
        result = nil
        dismissedSuggestions.removeAll()

        generationTask = Task { @MainActor in
            defer {
                isGenerating = false
                generationTask = nil
            }

            do {
                try Task.checkCancellation()

                // This service calls LanguageModelSession.respond(...)
                // to generate structured output with Apple's LLM.
                let generatedResult =
                    try await WritingSuggestionService.suggestions(
                        for: text,
                        title: title,
                        emotion: emotion,
                        tags: [tag1, tag2],
                        startDate: startDate,
                        endDate: endDate
                    )

                try Task.checkCancellation()

                result = generatedResult
            } catch is CancellationError {
                // Dismissing the sheet should not show an error.
                return
            } catch {
                guard !Task.isCancelled else { return }

                if let suggestionError = error as?
                    WritingSuggestionService.SuggestionError {
                    errorMessage =
                        suggestionError.errorDescription
                        ?? "On-device suggestions couldn't be generated."
                } else {
                    errorMessage =
                        "On-device suggestions couldn't be generated. "
                        + "Try again."
                }
            }
        }
    }
}

// MARK: - Previews

#Preview(
    "iPhone 17 Pro",
    traits: .fixedLayout(width: 402, height: 874)
) {
    AssistSheet(
        isEnabled: true,
        text: """
        I went for a walk with a friend today. We talked about \
        work and stopped for coffee. I felt calmer afterward.
        """,
        title: nil,
        emotion: .calm,
        tag1: "",
        tag2: "",
        startDate: .now,
        endDate: .now,
        onAccept: { _ in }
    )
}

#Preview(
    "Assist disabled",
    traits: .fixedLayout(width: 402, height: 874)
) {
    AssistSheet(
        isEnabled: false,
        text: "A quiet afternoon at home.",
        title: nil,
        emotion: .calm,
        tag1: "",
        tag2: "",
        startDate: .now,
        endDate: .now,
        onAccept: { _ in }
    )
}

// MARK: - Manual service verification preview
//
// These checks call the LLM service directly when you tap the button.
// They intentionally bypass AssistSheet's empty-text and app-setting
// checks so you can test service-level behavior.

private struct SuggestionInputVerificationPreview: View {
    @State private var isRunning = false
    @State private var results: [String] = []
    @State private var verificationTask: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Manual LLM service checks")
                .font(.headline)

            Text(
                "Tapping Run sends three test inputs to the "
                + "on-device model. These checks bypass the "
                + "app’s AI preference."
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            Button(
                isRunning
                    ? "Running checks…"
                    : "Run suggestion input checks"
            ) {
                runChecks()
            }
            .disabled(isRunning)

            ForEach(
                Array(results.enumerated()),
                id: \.offset
            ) { item in
                Text(item.element)
                    .font(.caption)
            }
        }
        .padding()
        .onDisappear {
            verificationTask?.cancel()
        }
    }

    @MainActor
    private func runChecks() {
        guard !isRunning else { return }

        isRunning = true
        results = []

        verificationTask = Task { @MainActor in
            defer {
                isRunning = false
                verificationTask = nil
            }

            let now = Date()

            let inputs = [
                ("Blank entry", ""),
                (
                    "50-word entry",
                    Array(
                        repeating: "journal",
                        count: 50
                    ).joined(separator: " ")
                ),
                (
                    "6000-character entry",
                    String(repeating: "x", count: 6_000)
                )
            ]

            for (name, input) in inputs {
                do {
                    try Task.checkCancellation()

                    _ = try await WritingSuggestionService.suggestions(
                        for: input,
                        title: nil,
                        emotion: .calm,
                        tags: [],
                        startDate: now,
                        endDate: now
                    )

                    try Task.checkCancellation()

                    results.append("\(name): completed.")
                } catch is CancellationError {
                    return
                } catch {
                    guard !Task.isCancelled else { return }

                    results.append(
                        "\(name): \(friendlyDescription(for: error))"
                    )
                }
            }
        }
    }

    private func friendlyDescription(
        for error: Error
    ) -> String {
        guard let suggestionError = error as?
            WritingSuggestionService.SuggestionError else {
            return "On-device suggestions couldn't be generated."
        }

        return suggestionError.errorDescription
            ?? "On-device suggestions couldn't be generated."
    }
}

#Preview("Suggestion input verification") {
    SuggestionInputVerificationPreview()
}
