import SwiftUI

// MARK: - Main garden

struct MoodGardenView: View {
    @EnvironmentObject var store: JournalStore

    @StateObject private var careStore = GardenCareStore()

    @AppStorage("moodGardenTheme")
    private var themeValue = GardenSeason.spring.rawValue

    @State private var displayedMonth = Date()
    @State private var selectedTag = ""

    @State private var selectedEntry: JournalEntry?
    @State private var wateringEntry: JournalEntry?
    @State private var wateringMode = false

    private let calendar = Calendar.current

    private var theme: GardenSeason {
        GardenSeason(rawValue: themeValue) ?? .spring
    }

    private var monthStart: Date {
        calendar.dateInterval(
            of: .month,
            for: displayedMonth
        )?.start ?? displayedMonth
    }

    private var monthEntries: [JournalEntry] {
        guard let interval = calendar.dateInterval(
            of: .month,
            for: displayedMonth
        ) else {
            return []
        }

        return store.entries
            .filter {
                $0.startDate >= interval.start &&
                $0.startDate < interval.end
            }
            .sorted {
                if $0.startDate == $1.startDate {
                    return $0.id.uuidString < $1.id.uuidString
                }

                return $0.startDate < $1.startDate
            }
    }

    private var visibleEntries: [JournalEntry] {
        guard !selectedTag.isEmpty else {
            return monthEntries
        }

        return monthEntries.filter {
            gardenTags(for: $0).contains(selectedTag)
        }
    }

    private var availableTags: [String] {
        Array(
            Set(
                monthEntries.flatMap {
                    gardenTags(for: $0)
                }
            )
        )
        .sorted {
            $0.localizedStandardCompare($1) == .orderedAscending
        }
    }

    private var recordedDays: Int {
        Set(
            visibleEntries.map {
                calendar.startOfDay(for: $0.startDate)
            }
        ).count
    }

    // Saved watering history is the source of truth for blooming.
    private var wateredEntryIDs: Set<UUID> {
        Set(careStore.waterings.map(\.entryID))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                introduction
                monthPicker
                gardenControls
                wateringControls
                summary

                if visibleEntries.isEmpty {
                    emptyGarden
                } else {
                    IllustratedGarden(
                        entries: visibleEntries,
                        theme: theme,
                        wateringMode: wateringMode,
                        wateredEntryIDs: wateredEntryIDs
                    ) { entry in
                        if wateringMode {
                            wateringEntry = entry
                        } else {
                            selectedEntry = entry
                        }
                    }
                }

                footer
            }
            .padding(20)
            .padding(.bottom, 100)
        }
        .background {
            JournalBackground()
        }
        .navigationTitle("Mood Garden")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Today") {
                    displayedMonth = Date()
                    selectedTag = ""
                }
            }
        }
        .sheet(item: $selectedEntry) { entry in
            GardenMemorySheet(entryID: entry.id)
                .environmentObject(store)
                .environmentObject(careStore)
        }
        .sheet(item: $wateringEntry) { entry in
            GardenWateringView(entry: entry)
                .environmentObject(careStore)
        }
        .tint(JournalTheme.accent)
        .onChange(of: availableTags) { _, tags in
            if !selectedTag.isEmpty &&
                !tags.contains(selectedTag) {
                selectedTag = ""
            }
        }
    }

    // MARK: - Introduction

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                "Your living journal",
                systemImage: "leaf.fill"
            )
            .font(.caption.weight(.semibold))
            .foregroundStyle(JournalTheme.accent)

            Text("A place for every feeling.")
                .font(
                    .system(
                        .largeTitle,
                        design: .rounded,
                        weight: .bold
                    )
                )

            Text(
                "Each memory begins as a little sprout. "
                + "Give it some water and watch it become a flower."
            )
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Month navigation

    private var monthPicker: some View {
        HStack {
            Button {
                changeMonth(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 44, height: 44)
            }
            .glassEffect(.regular.interactive(), in: Circle())
            .accessibilityLabel("Previous month")

            Spacer(minLength: 4)

            Text(
                monthStart.formatted(
                    .dateTime.month(.wide).year()
                )
            )
            .font(.headline)
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 4)

            Button {
                changeMonth(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 44, height: 44)
            }
            .glassEffect(.regular.interactive(), in: Circle())
            .accessibilityLabel("Next month")
        }
        .buttonStyle(.plain)
    }

    // MARK: - Theme and tag controls

    private var gardenControls: some View {
        VStack(spacing: 8) {
            HStack {
                Label(
                    "Theme",
                    systemImage: "paintpalette"
                )

                Spacer()

                Picker(
                    "Garden theme",
                    selection: $themeValue
                ) {
                    ForEach(GardenSeason.allCases) { season in
                        Text(season.rawValue)
                            .tag(season.rawValue)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }

            HStack {
                Label(
                    "Garden bed",
                    systemImage: "tag"
                )

                Spacer()

                Picker(
                    "Garden bed",
                    selection: $selectedTag
                ) {
                    Text("All memories")
                        .tag("")

                    ForEach(availableTags, id: \.self) { tag in
                        Text(tag)
                            .tag(tag)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
        }
        .font(.subheadline)
        .padding(16)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: 20)
        )
    }

    // MARK: - Watering controls

    private var wateringControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $wateringMode) {
                Label(
                    "Water a memory",
                    systemImage: "drop.fill"
                )
                .font(.headline)
            }
            .tint(.cyan)

            Text(
                wateringMode
                    ? "Tap a sprout to help it bloom, or a flower to revisit its reflections."
                    : "Tap a plant to preview its memory."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)

            if careStore.loadingError != nil {
                Label(
                    "Watering history couldn’t be loaded. "
                    + "New watering is paused to protect your saved data.",
                    systemImage: "exclamationmark.triangle"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: 20)
        )
    }

    // MARK: - Summary

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(
                "\(visibleEntries.count) plants · "
                + "\(recordedDays) days captured"
            )
            .font(.subheadline.weight(.semibold))

            if !selectedTag.isEmpty {
                Text(
                    "Showing the “\(selectedTag)” garden bed"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Label(
                "A blue drop means this memory has watering history.",
                systemImage: "drop.fill"
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Empty state

    private var emptyGarden: some View {
        ContentUnavailableView {
            Label(
                "Room to grow",
                systemImage: "leaf"
            )
        } description: {
            Text(
                monthEntries.isEmpty
                    ? "There are no saved memories in this month."
                    : "There are no memories matching this garden bed."
            )
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: 24)
        )
    }

    private var footer: some View {
        Text(
            "Every memory begins as a sprout. "
            + "Water it once to help it bloom. "
            + "Flowers stay bloomed, even when you take a break."
        )
        .font(.footnote)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private func changeMonth(by amount: Int) {
        guard let next = calendar.date(
            byAdding: .month,
            value: amount,
            to: monthStart
        ) else {
            return
        }

        displayedMonth = next
        selectedTag = ""
    }
}

// MARK: - Garden themes

private enum GardenSeason: String, CaseIterable, Identifiable {
    case spring = "Spring"
    case summer = "Summer"
    case autumn = "Autumn"
    case winter = "Winter"
    case moonlight = "Moonlight"

    var id: String { rawValue }

    var sky: Color {
        switch self {
        case .spring:
            return Color(red: 0.79, green: 0.91, blue: 0.98)
        case .summer:
            return Color(red: 0.56, green: 0.83, blue: 0.98)
        case .autumn:
            return Color(red: 0.98, green: 0.83, blue: 0.68)
        case .winter:
            return Color(red: 0.78, green: 0.85, blue: 0.94)
        case .moonlight:
            return Color(red: 0.10, green: 0.13, blue: 0.28)
        }
    }

    var ground: Color {
        switch self {
        case .spring:
            return Color(red: 0.76, green: 0.87, blue: 0.67)
        case .summer:
            return Color(red: 0.59, green: 0.77, blue: 0.47)
        case .autumn:
            return Color(red: 0.86, green: 0.73, blue: 0.52)
        case .winter:
            return Color(red: 0.91, green: 0.95, blue: 0.97)
        case .moonlight:
            return Color(red: 0.19, green: 0.29, blue: 0.28)
        }
    }

    var ink: Color {
        self == .moonlight
            ? .white
            : Color(red: 0.13, green: 0.20, blue: 0.16)
    }
}

// MARK: - Illustrated garden scene

private struct IllustratedGarden: View {
    let entries: [JournalEntry]
    let theme: GardenSeason
    let wateringMode: Bool
    let wateredEntryIDs: Set<UUID>
    let onSelect: (JournalEntry) -> Void

    @Environment(\.accessibilityReduceMotion)
    private var systemReduceMotion

    @Environment(\.scenePhase)
    private var scenePhase

    @Environment(\.dynamicTypeSize)
    private var dynamicTypeSize

    @AppStorage("reduceMotion")
    private var appReduceMotion = false

    @State private var isVisible = false

    private var motionEnabled: Bool {
        isVisible &&
        scenePhase == .active &&
        !systemReduceMotion &&
        !appReduceMotion
    }

    private var columns: [GridItem] {
        [
            GridItem(
                .adaptive(
                    minimum: dynamicTypeSize.isAccessibilitySize
                        ? 170
                        : 92
                ),
                spacing: 8
            )
        ]
    }

    var body: some View {
        TimelineView(
            .animation(
                minimumInterval: 1.0 / 15.0,
                paused: !motionEnabled
            )
        ) { timeline in
            let time = motionEnabled
                ? timeline.date.timeIntervalSinceReferenceDate
                : 0

            VStack(spacing: 0) {
                skyHeader

                LazyVGrid(
                    columns: columns,
                    spacing: 22
                ) {
                    ForEach(entries) { entry in
                        plantButton(
                            entry,
                            time: time
                        )
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background {
                GardenLandscape(theme: theme)
            }
        }
        .clipShape(
            RoundedRectangle(cornerRadius: 28)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 28)
                .strokeBorder(
                    wateringMode
                        ? Color.cyan.opacity(0.65)
                        : Color.clear,
                    lineWidth: 2
                )
                .allowsHitTesting(false)
        }
        .onAppear {
            isVisible = true
        }
        .onDisappear {
            isVisible = false
        }
    }

    private var skyHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(
                    wateringMode
                        ? "A LITTLE MOMENT OF CARE"
                        : "THE MEMORY GARDEN"
                )
                .font(.caption2.weight(.bold))
                .tracking(1.5)

                Text(
                    wateringMode
                        ? "Choose a plant to water"
                        : (
                            theme == .moonlight
                                ? "Quiet moments under the stars"
                                : "Little moments, growing together"
                        )
                )
                .font(.caption)
            }

            Spacer(minLength: 8)

            Image(
                systemName: wateringMode
                    ? "drop.fill"
                    : (
                        theme == .moonlight
                            ? "moon.stars.fill"
                            : "sun.max.fill"
                    )
            )
            .font(.system(size: 34))
            .foregroundStyle(headerIconColor)
            .accessibilityHidden(true)
        }
        .foregroundStyle(theme.ink)
        .padding(20)
        .frame(minHeight: 100)
    }

    private var headerIconColor: Color {
        if wateringMode {
            return theme == .moonlight ? .cyan : .blue
        }

        return theme == .moonlight
            ? .white
            : Color(red: 1, green: 0.68, blue: 0.12)
    }

    private func plantButton(
        _ entry: JournalEntry,
        time: TimeInterval
    ) -> some View {
        let seed = gardenSeed(entry.id)
        let phase = Double(seed % 628) / 100

        let sway = motionEnabled
            ? sin(time * 1.2 + phase) * 2.5
            : 0

        // A plant blooms only when it has saved watering history.
        let isWatered = wateredEntryIDs.contains(entry.id)

        return Button {
            onSelect(entry)
        } label: {
            VStack(spacing: 4) {
                GardenPlant(
                    emotion: entry.emotion,
                    bloom: 1,
                    isWatered: isWatered
                )
                .frame(width: 90, height: 125)
                .rotationEffect(
                    .degrees(sway),
                    anchor: .bottom
                )
                .overlay(alignment: .topTrailing) {
                    if isWatered {
                        Image(systemName: "drop.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.blue)
                            .padding(7)
                            .background(
                                Color.white.opacity(0.95),
                                in: Circle()
                            )
                    }
                }
                .accessibilityHidden(true)

                Text(
                    entry.startDate.formatted(
                        .dateTime.month(.abbreviated).day()
                    )
                )
                .font(.caption2.weight(.semibold))
                .foregroundStyle(theme.ink)
                .multilineTextAlignment(.center)

                if wateringMode && !isWatered {
                    Text("Water to bloom")
                        .font(.caption2)
                        .foregroundStyle(theme.ink.opacity(0.8))
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(gardenTitle(for: entry)), "
            + "\(entry.emotion.gardenAppearance.name), "
            + entry.startDate.formatted(
                date: .abbreviated,
                time: .omitted
            )
        )
        .accessibilityValue(
            isWatered
                ? "Blooming flower. Has watering history."
                : "Sprout. Has not been watered."
        )
        .accessibilityHint(
            wateringMode
                ? "Opens watering and optional reflection"
                : "Shows a preview of this memory"
        )
    }
}

// MARK: - Landscape drawing

private struct GardenLandscape: View {
    let theme: GardenSeason

    var body: some View {
        Canvas { context, size in
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(theme.sky)
            )

            var ground = Path()

            ground.move(to: CGPoint(x: 0, y: 98))

            ground.addCurve(
                to: CGPoint(x: size.width, y: 98),
                control1: CGPoint(
                    x: size.width * 0.3,
                    y: 65
                ),
                control2: CGPoint(
                    x: size.width * 0.7,
                    y: 125
                )
            )

            ground.addLine(
                to: CGPoint(
                    x: size.width,
                    y: size.height
                )
            )

            ground.addLine(
                to: CGPoint(x: 0, y: size.height)
            )

            ground.closeSubpath()

            context.fill(
                ground,
                with: .color(theme.ground)
            )

            // Deterministic decorations.
            let count = Int(size.height / 9)

            for index in 0..<count {
                let x = CGFloat(
                    (index * 73 + 19) % 997
                ) / 997 * size.width

                let y = 112 + CGFloat(index) * 9

                guard y < size.height else {
                    continue
                }

                let dot = CGRect(
                    x: x,
                    y: y,
                    width: theme == .winter ? 5 : 3,
                    height: 3
                )

                let color: Color = theme == .moonlight
                    ? .yellow.opacity(0.45)
                    : .white.opacity(0.40)

                context.fill(
                    Path(ellipseIn: dot),
                    with: .color(color)
                )
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Shared plant drawing
//
// Internal rather than private so GardenWateringView can reuse it.
// isWatered == false: short sprout with two leaves.
// isWatered == true: full stem and mood-specific flower.

struct GardenPlant: View {
    let emotion: Emotion
    let bloom: Double
    let isWatered: Bool

    @AppStorage("useEmotionColors")
    private var useEmotionColors = true

    private var petalColor: Color {
        useEmotionColors
            ? emotion.gardenAppearance.color
            : JournalTheme.accent
    }

    private var stemColor: Color {
        Color(red: 0.24, green: 0.47, blue: 0.27)
    }

    private var leafColor: Color {
        Color(red: 0.32, green: 0.57, blue: 0.32)
    }

    var body: some View {
        Canvas { context, size in
            // Fixed drawing coordinates: 110 × 150.
            context.scaleBy(
                x: size.width / 110,
                y: size.height / 150
            )

            // Both states share the same ground position.
            context.fill(
                Path(
                    ellipseIn: CGRect(
                        x: 29,
                        y: 137,
                        width: 52,
                        height: 8
                    )
                ),
                with: .color(.black.opacity(0.10))
            )

            if isWatered {
                drawBloomedPlant(context: &context)
            } else {
                drawSprout(context: &context)
            }
        }
    }

    // MARK: - Sprout

    private func drawSprout(
        context: inout GraphicsContext
    ) {
        var stem = Path()

        stem.move(to: CGPoint(x: 55, y: 140))

        stem.addQuadCurve(
            to: CGPoint(x: 55, y: 98),
            control: CGPoint(x: 51, y: 118)
        )

        context.stroke(
            stem,
            with: .color(stemColor),
            style: StrokeStyle(
                lineWidth: 4,
                lineCap: .round
            )
        )

        // Two leaves meeting near the top of the short stem.
        var leftLeaf = Path()

        leftLeaf.move(to: CGPoint(x: 54, y: 108))

        leftLeaf.addQuadCurve(
            to: CGPoint(x: 25, y: 83),
            control: CGPoint(x: 29, y: 110)
        )

        leftLeaf.addQuadCurve(
            to: CGPoint(x: 54, y: 108),
            control: CGPoint(x: 52, y: 81)
        )

        leftLeaf.closeSubpath()

        context.fill(
            leftLeaf,
            with: .color(leafColor)
        )

        var rightLeaf = Path()

        rightLeaf.move(to: CGPoint(x: 55, y: 101))

        rightLeaf.addQuadCurve(
            to: CGPoint(x: 85, y: 77),
            control: CGPoint(x: 58, y: 76)
        )

        rightLeaf.addQuadCurve(
            to: CGPoint(x: 55, y: 101),
            control: CGPoint(x: 82, y: 104)
        )

        rightLeaf.closeSubpath()

        context.fill(
            rightLeaf,
            with: .color(
                Color(red: 0.42, green: 0.66, blue: 0.36)
            )
        )
    }

    // MARK: - Bloomed plant

    private func drawBloomedPlant(
        context: inout GraphicsContext
    ) {
        var stem = Path()

        stem.move(to: CGPoint(x: 55, y: 140))

        stem.addQuadCurve(
            to: CGPoint(x: 55, y: 48),
            control: CGPoint(x: 48, y: 100)
        )

        context.stroke(
            stem,
            with: .color(stemColor),
            style: StrokeStyle(
                lineWidth: 4,
                lineCap: .round
            )
        )

        drawLeaf(
            context: &context,
            x: 51,
            y: 111,
            angle: -40
        )

        drawLeaf(
            context: &context,
            x: 57,
            y: 91,
            angle: 40
        )

        var head = context

        head.translateBy(x: 55, y: 48)

        head.scaleBy(
            x: CGFloat(bloom),
            y: CGFloat(bloom)
        )

        drawFlower(context: &head)
    }

    // MARK: - Mood-specific flowers

    private func drawFlower(
        context: inout GraphicsContext
    ) {
        switch emotion {
        case .excited:
            // Layered dahlia.
            radial(
                context: &context,
                petals: 14,
                radius: 24,
                width: 14,
                height: 27,
                color: petalColor.opacity(0.70),
                center: .yellow
            )

            radial(
                context: &context,
                petals: 9,
                radius: 14,
                width: 12,
                height: 20,
                color: petalColor,
                center: .yellow
            )

        case .love:
            // Rose-like bloom.
            radial(
                context: &context,
                petals: 8,
                radius: 20,
                width: 16,
                height: 27,
                color: petalColor,
                center: .yellow
            )

        case .calm:
            // Lavender-like blossoms.
            for row in 0..<5 {
                let y = CGFloat(row) * 11 - 30
                let spread = CGFloat(5 + row * 2)

                for side in [-1.0, 1.0] {
                    context.fill(
                        Path(
                            ellipseIn: CGRect(
                                x: CGFloat(side) * spread - 7,
                                y: y,
                                width: 14,
                                height: 17
                            )
                        ),
                        with: .color(
                            petalColor.opacity(
                                0.70 + Double(row) * 0.06
                            )
                        )
                    )
                }
            }

        case .sad:
            drawBluebell(context: &context)

        case .angry:
            drawTulip(context: &context)

        case .anxious:
            // Cluster of small blossoms.
            let centers: [CGPoint] = [
                CGPoint(x: -18, y: -8),
                CGPoint(x: 17, y: -10),
                CGPoint(x: 0, y: -27),
                CGPoint(x: 0, y: 13)
            ]

            for center in centers {
                var cluster = context

                cluster.translateBy(
                    x: center.x,
                    y: center.y
                )

                radial(
                    context: &cluster,
                    petals: 5,
                    radius: 8,
                    width: 10,
                    height: 13,
                    color: petalColor,
                    center: .white,
                    centerSize: 7
                )
            }
        }
    }

    private func drawBluebell(
        context: inout GraphicsContext
    ) {
        var bell = Path()

        bell.move(to: CGPoint(x: 0, y: -26))

        bell.addCurve(
            to: CGPoint(x: -28, y: 22),
            control1: CGPoint(x: -23, y: -25),
            control2: CGPoint(x: -14, y: 9)
        )

        bell.addQuadCurve(
            to: CGPoint(x: 28, y: 22),
            control: CGPoint(x: 0, y: 8)
        )

        bell.addCurve(
            to: CGPoint(x: 0, y: -26),
            control1: CGPoint(x: 14, y: 9),
            control2: CGPoint(x: 23, y: -25)
        )

        bell.closeSubpath()

        context.fill(
            bell,
            with: .color(petalColor)
        )

        context.fill(
            Path(
                ellipseIn: CGRect(
                    x: -4,
                    y: 16,
                    width: 8,
                    height: 14
                )
            ),
            with: .color(.yellow)
        )
    }

    private func drawTulip(
        context: inout GraphicsContext
    ) {
        var tulip = Path()

        tulip.move(to: CGPoint(x: -28, y: -25))
        tulip.addLine(to: CGPoint(x: -11, y: -12))
        tulip.addLine(to: CGPoint(x: 0, y: -34))
        tulip.addLine(to: CGPoint(x: 11, y: -12))
        tulip.addLine(to: CGPoint(x: 28, y: -25))

        tulip.addCurve(
            to: CGPoint(x: -28, y: -25),
            control1: CGPoint(x: 32, y: 42),
            control2: CGPoint(x: -32, y: 42)
        )

        tulip.closeSubpath()

        context.fill(
            tulip,
            with: .color(petalColor)
        )
    }

    private func drawLeaf(
        context: inout GraphicsContext,
        x: CGFloat,
        y: CGFloat,
        angle: Double
    ) {
        var leaf = context

        leaf.translateBy(x: x, y: y)
        leaf.rotate(by: .degrees(angle))

        leaf.fill(
            Path(
                ellipseIn: CGRect(
                    x: -9,
                    y: -27,
                    width: 18,
                    height: 32
                )
            ),
            with: .color(leafColor)
        )
    }

    private func radial(
        context: inout GraphicsContext,
        petals: Int,
        radius: CGFloat,
        width: CGFloat,
        height: CGFloat,
        color: Color,
        center: Color,
        centerSize: CGFloat = 23
    ) {
        for index in 0..<petals {
            var petal = context

            petal.rotate(
                by: .degrees(
                    Double(index) * 360 / Double(petals)
                )
            )

            petal.fill(
                Path(
                    ellipseIn: CGRect(
                        x: -width / 2,
                        y: -radius - height / 2,
                        width: width,
                        height: height
                    )
                ),
                with: .color(color)
            )
        }

        context.fill(
            Path(
                ellipseIn: CGRect(
                    x: -centerSize / 2,
                    y: -centerSize / 2,
                    width: centerSize,
                    height: centerSize
                )
            ),
            with: .color(center)
        )
    }
}

// MARK: - Memory preview

private struct GardenMemorySheet: View {
    let entryID: UUID

    @EnvironmentObject var store: JournalStore
    @EnvironmentObject private var careStore: GardenCareStore

    @Environment(\.dismiss)
    private var dismiss

    @State private var showFullEntry = false

    private var entry: JournalEntry? {
        store.entries.first {
            $0.id == entryID
        }
    }

    private var isWatered: Bool {
        careStore.waterings.contains {
            $0.entryID == entryID
        }
    }

    var body: some View {
        Group {
            if let entry {
                if showFullEntry {
                    EntryDetailView(entry: entry)
                        .environmentObject(store)
                } else {
                    preview(entry)
                }
            } else {
                NavigationStack {
                    ContentUnavailableView(
                        "Memory unavailable",
                        systemImage: "leaf",
                        description: Text(
                            "This entry may have been removed."
                        )
                    )
                    .toolbar {
                        ToolbarItem(
                            placement: .confirmationAction
                        ) {
                            Button("Done") {
                                dismiss()
                            }
                        }
                    }
                }
            }
        }
    }

    private func preview(
        _ entry: JournalEntry
    ) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(spacing: 8) {
                        GardenPlant(
                            emotion: entry.emotion,
                            bloom: 1,
                            isWatered: isWatered
                        )
                        .frame(width: 120, height: 160)
                        .accessibilityHidden(true)

                        Text(
                            isWatered
                                ? "A memory in bloom"
                                : "A little sprout, ready to bloom"
                        )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)

                    Text(gardenTitle(for: entry))
                        .font(
                            .system(
                                .title2,
                                design: .rounded,
                                weight: .bold
                            )
                        )

                    Label(
                        "\(entry.emotion.rawValue) "
                        + entry.emotion.gardenAppearance.name,
                        systemImage: "heart"
                    )
                    .foregroundStyle(.secondary)

                    Text(
                        entry.startDate.formatted(
                            date: .long,
                            time: .omitted
                        )
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                    if !entry.text.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ).isEmpty {
                        Text(entry.text)
                            .lineLimit(6)
                    }

                    let tags = gardenTags(for: entry)

                    if !tags.isEmpty {
                        Text(
                            tags.map { "#\($0)" }
                                .joined(separator: "  ")
                        )
                        .font(.subheadline)
                        .foregroundStyle(JournalTheme.accent)
                    }

                    Button {
                        showFullEntry = true
                    } label: {
                        Label(
                            "Open full memory",
                            systemImage: "book"
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.glassProminent)
                }
                .padding(24)
            }
            .navigationTitle("A little moment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(
                    placement: .confirmationAction
                ) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .tint(JournalTheme.accent)
    }
}

// MARK: - Shared helpers within this file

private func gardenTags(
    for entry: JournalEntry
) -> [String] {
    entry.tags
        .map {
            $0.trimmingCharacters(
                in: .whitespacesAndNewlines
            )
        }
        .filter { !$0.isEmpty }
}

private func gardenTitle(
    for entry: JournalEntry
) -> String {
    if let title = entry.title?
        .trimmingCharacters(in: .whitespacesAndNewlines),
       !title.isEmpty {
        return title
    }

    let text = entry.text.trimmingCharacters(
        in: .whitespacesAndNewlines
    )

    return text.isEmpty
        ? "A little moment"
        : String(text.prefix(80))
}

// Stable across launches, unlike Swift's hashValue.
private func gardenSeed(_ id: UUID) -> UInt64 {
    id.uuidString.utf8.reduce(UInt64(5381)) {
        ($0 &* 33) &+ UInt64($1)
    }
}

// Garden-specific names and colors.
// Your existing Emotion model does not need to change.
private extension Emotion {
    var gardenAppearance: (name: String, color: Color) {
        switch self {
        case .excited:
            return ("Excited", .pink)

        case .calm:
            return ("Calm", .purple)

        case .love:
            return (
                "Love",
                Color(red: 0.95, green: 0.45, blue: 0.6)
            )

        case .sad:
            return ("Sad", .blue)

        case .angry:
            return ("Angry", .red)

        case .anxious:
            return ("Anxious", .orange)
        }
    }
}
