//
//  GardenWateringView.swift
//  Kizuna
//

import SwiftUI

struct GardenWateringView: View {
    let entry: JournalEntry

    @EnvironmentObject private var careStore: GardenCareStore

    @Environment(\.dismiss)
    private var dismiss

    @Environment(\.accessibilityReduceMotion)
    private var systemReduceMotion

    @Environment(\.scenePhase)
    private var scenePhase

    @AppStorage("reduceMotion")
    private var appReduceMotion = false

    @State private var reflection = ""
    @State private var hasWatered = false
    @State private var animationFinished = false
    @State private var saveError: String?

    // Controls the graphic independently of the save operation.
    // It changes only after a successful save or when loading
    // an already-watered memory.
    @State private var showFlower = false

    @FocusState private var reflectionFocused: Bool

    private var reduceMotion: Bool {
        systemReduceMotion || appReduceMotion
    }

    private var history: [GardenWatering] {
        careStore.history(for: entry.id)
    }

    private var memoryTitle: String {
        let title = entry.title?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if let title, !title.isEmpty {
            return title
        }

        return "A little moment"
    }

    private var hasReflection: Bool {
        !reflection.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty
    }

    private var headerTitle: String {
        if hasWatered {
            return "A little care, saved."
        }

        return showFlower
            ? "A moment of care for your flower."
            : "Help this little sprout bloom."
    }

    private var headerSubtitle: String {
        if hasWatered {
            return "Your flower stays bloomed, even when you take a break."
        }

        return showFlower
            ? "Add another reflection, or simply pause with this memory."
            : "Water it with an optional reflection, or simply take a moment."
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    animationHeader
                    originalMemory

                    if let error = careStore.loadingError {
                        loadErrorMessage(error)
                    } else if hasWatered {
                        successMessage
                    } else {
                        reflectionEditor
                    }

                    if !history.isEmpty {
                        wateringHistory
                    }
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background {
                JournalBackground()
            }
            .navigationTitle("Water a memory")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(hasWatered ? "Done" : "Close") {
                        dismiss()
                    }
                }

                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()

                    Button("Done") {
                        reflectionFocused = false
                    }
                }
            }
            .alert(
                "Couldn’t save watering",
                isPresented: Binding(
                    get: {
                        saveError != nil
                    },
                    set: { showing in
                        if !showing {
                            saveError = nil
                        }
                    }
                )
            ) {
                Button("OK", role: .cancel) {
                    saveError = nil
                }
            } message: {
                Text(saveError ?? "")
            }
            .onAppear {
                // Previously watered memories open as flowers.
                showFlower = hasWatered || !history.isEmpty
            }
            .onChange(of: history.isEmpty) { _, isEmpty in
                // Handles history becoming available after appearance.
                // A new watering is animated by the task below instead.
                if !hasWatered {
                    showFlower = !isEmpty
                }
            }
            .task(id: hasWatered) {
                guard hasWatered else {
                    return
                }

                // Show the completed state immediately if animation
                // is disabled or the scene isn't active.
                guard !reduceMotion, scenePhase == .active else {
                    showFlower = true
                    animationFinished = true
                    return
                }

                do {
                    // Let the water reach the sprout first.
                    try await Task.sleep(
                        for: .milliseconds(350)
                    )

                    if reduceMotion || scenePhase != .active {
                        showFlower = true
                        animationFinished = true
                        return
                    }

                    withAnimation(
                        .easeInOut(duration: 0.8)
                    ) {
                        showFlower = true
                    }

                    try await Task.sleep(
                        for: .milliseconds(1350)
                    )

                    animationFinished = true
                } catch {
                    // Cancellation doesn't undo the successful save.
                    // Complete the visual state without animation.
                    var transaction = Transaction()
                    transaction.disablesAnimations = true

                    withTransaction(transaction) {
                        showFlower = true
                        animationFinished = true
                    }
                }
            }
        }
        .tint(JournalTheme.accent)
    }

    // MARK: - Header and transformation

    private var animationHeader: some View {
        VStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 24)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.cyan.opacity(0.12),
                                Color.green.opacity(0.12)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                // Crossfade between the shared sprout and flower.
                // Both use the same frame and ground position.
                ZStack {
                    GardenPlant(
                        emotion: entry.emotion,
                        bloom: 1,
                        isWatered: false
                    )
                    .opacity(showFlower ? 0 : 1)

                    GardenPlant(
                        emotion: entry.emotion,
                        bloom: 1,
                        isWatered: true
                    )
                    .opacity(showFlower ? 1 : 0)
                    .scaleEffect(
                        showFlower ? 1 : 0.78,
                        anchor: .bottom
                    )
                }
                .frame(width: 132, height: 180)

                if hasWatered &&
                    !animationFinished &&
                    !reduceMotion &&
                    scenePhase == .active {
                    GardenWaterDrops()
                        .allowsHitTesting(false)
                }

                if hasWatered {
                    VStack {
                        HStack {
                            Spacer()

                            Image(
                                systemName: "checkmark.circle.fill"
                            )
                            .font(.title2)
                            .foregroundStyle(.green)
                            .padding(16)
                        }

                        Spacer()
                    }
                }
            }
            .frame(height: 220)
            .accessibilityHidden(true)

            Text(headerTitle)
                .font(
                    .system(
                        .title3,
                        design: .rounded,
                        weight: .semibold
                    )
                )
                .multilineTextAlignment(.center)

            Text(headerSubtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Original entry

    private var originalMemory: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("THE ORIGINAL MEMORY")
                .font(.caption2.weight(.bold))
                .tracking(1.5)
                .foregroundStyle(.secondary)

            HStack(alignment: .top) {
                Text(entry.emotion.rawValue)
                    .font(.title)

                VStack(alignment: .leading, spacing: 5) {
                    Text(memoryTitle)
                        .font(.headline)

                    Text(
                        entry.startDate.formatted(
                            date: .long,
                            time: .omitted
                        )
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }

            if !entry.text.trimmingCharacters(
                in: .whitespacesAndNewlines
            ).isEmpty {
                Text(entry.text)
                    .font(.body)
                    .textSelection(.enabled)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: 20)
        )
    }

    // MARK: - New reflection

    private var reflectionEditor: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(
                "Looking back, what would you "
                + "tell yourself that day?"
            )
            .font(.headline)

            Text("Optional—there’s no right answer.")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextField(
                "A thought for your past self…",
                text: $reflection,
                axis: .vertical
            )
            .lineLimit(4...8)
            .focused($reflectionFocused)
            .padding(16)
            .background(
                .regularMaterial,
                in: RoundedRectangle(cornerRadius: 16)
            )
            .accessibilityLabel("Optional reflection")

            Button {
                waterMemory()
            } label: {
                Label(
                    hasReflection
                        ? "Save reflection & water"
                        : "Just take a moment & water",
                    systemImage: "drop.fill"
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.glassProminent)

            Text(
                "Your original entry stays exactly as it is. "
                + "Reflections are saved separately."
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Saved state

    private var successMessage: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                "Memory watered",
                systemImage: "checkmark.circle.fill"
            )
            .font(.headline)
            .foregroundStyle(.green)

            Text(
                hasReflection
                    ? "Your reflection is now part of this memory’s history."
                    : "You took a moment to revisit this memory."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text(
                "Come back whenever you want. "
                + "Your flower stays bloomed and doesn’t need daily watering."
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.green.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 20)
        )
    }

    // MARK: - History

    private var wateringHistory: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(
                "Moments of care",
                systemImage: "clock.arrow.circlepath"
            )
            .font(.headline)

            ForEach(history) { watering in
                VStack(alignment: .leading, spacing: 8) {
                    Label(
                        watering.date.formatted(
                            date: .abbreviated,
                            time: .shortened
                        ),
                        systemImage: "drop.fill"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    if let text = watering.reflection {
                        Text(text)
                            .textSelection(.enabled)
                    } else {
                        Text("Paused to revisit this memory.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(16)
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )
                .background(
                    .regularMaterial,
                    in: RoundedRectangle(cornerRadius: 16)
                )
            }
        }
    }

    // MARK: - Load error

    private func loadErrorMessage(
        _ message: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                "Watering history unavailable",
                systemImage: "exclamationmark.triangle"
            )
            .font(.headline)

            Text(
                "Watering is paused to protect your existing history."
            )

            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Save watering

    private func waterMemory() {
        guard !hasWatered,
              careStore.loadingError == nil else {
            return
        }

        reflectionFocused = false

        do {
            try careStore.water(
                entryID: entry.id,
                reflection: reflection
            )

            // Start the visual sequence only after saving succeeds.
            animationFinished = false
            hasWatered = true

            if reduceMotion {
                showFlower = true
                animationFinished = true
            }
        } catch {
            // Keep the current plant graphic if the save fails.
            saveError = error.localizedDescription
        }
    }
}

// MARK: - Temporary water animation

private struct GardenWaterDrops: View {
    @State private var startedAt = Date()

    var body: some View {
        TimelineView(
            .animation(minimumInterval: 1.0 / 30.0)
        ) { timeline in
            Canvas { context, size in
                let elapsed = timeline.date
                    .timeIntervalSince(startedAt)

                for index in 0..<16 {
                    let delay = Double(index) * 0.045
                    let progress = (elapsed - delay) / 0.8

                    guard progress >= 0,
                          progress <= 1 else {
                        continue
                    }

                    let spread = CGFloat(
                        (index * 37) % 100
                    ) - 50

                    let x = size.width / 2 + spread
                    let y = 12 + CGFloat(progress) * 160

                    // A small teardrop shape.
                    var drop = Path()

                    drop.move(
                        to: CGPoint(x: x, y: y)
                    )

                    drop.addQuadCurve(
                        to: CGPoint(x: x - 3, y: y + 8),
                        control: CGPoint(x: x - 1, y: y + 4)
                    )

                    drop.addCurve(
                        to: CGPoint(x: x + 3, y: y + 8),
                        control1: CGPoint(x: x - 5, y: y + 14),
                        control2: CGPoint(x: x + 5, y: y + 14)
                    )

                    drop.addQuadCurve(
                        to: CGPoint(x: x, y: y),
                        control: CGPoint(x: x + 1, y: y + 4)
                    )

                    drop.closeSubpath()

                    context.fill(
                        drop,
                        with: .color(
                            .cyan.opacity(
                                0.8 * (1 - progress * 0.5)
                            )
                        )
                    )
                }
            }
        }
        .accessibilityHidden(true)
    }
}
