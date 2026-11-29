import SwiftUI

enum JournalTheme {
    static let accent = Color(
        red: 0.18, green: 0.47, blue: 0.57
    )

    static let sky = Color(
        red: 0.80, green: 0.89, blue: 0.98
    )

    static let mint = Color(
        red: 0.81, green: 0.94, blue: 0.89
    )

    static let lilac = Color(
        red: 0.89, green: 0.87, blue: 0.97
    )

    static func sorted(
        _ entries: [JournalEntry],
        newestFirst: Bool = true
    ) -> [JournalEntry] {
        entries.sorted { first, second in
            if first.startDate != second.startDate {
                return newestFirst
                    ? first.startDate > second.startDate
                    : first.startDate < second.startDate
            }

            if first.createdAt != second.createdAt {
                return newestFirst
                    ? first.createdAt > second.createdAt
                    : first.createdAt < second.createdAt
            }

            return first.id.uuidString < second.id.uuidString
        }
    }
}

struct JournalBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.journalHighContrast) private var highContrast
    @Environment(\.colorSchemeContrast) private var systemContrast

    var body: some View {
        Group {
            if highContrast || systemContrast == .increased {
                Color(.systemBackground)
            } else {
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [
                            Color(red: 0.08, green: 0.15, blue: 0.20),
                            Color(red: 0.09, green: 0.18, blue: 0.17),
                            Color(red: 0.15, green: 0.14, blue: 0.21)
                        ]
                        : [
                            JournalTheme.sky,
                            JournalTheme.mint,
                            JournalTheme.lilac
                        ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .ignoresSafeArea()
    }
}

struct JournalFeatureGradient: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.journalHighContrast) private var highContrast
    @Environment(\.colorSchemeContrast) private var systemContrast

    var body: some View {
        LinearGradient(
            colors: highContrast || systemContrast == .increased
                ? [
                    Color(.systemGray5),
                    Color(.systemBackground),
                    Color(.systemGray5)
                ]
                : colorScheme == .dark
                ? [
                    JournalTheme.accent.opacity(0.4),
                    Color.teal.opacity(0.2),
                    Color.indigo.opacity(0.25)
                ]
                : [
                    JournalTheme.sky,
                    JournalTheme.mint,
                    JournalTheme.lilac
                ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

private struct JournalSurface: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.journalHighContrast) private var highContrast
    @Environment(\.colorSchemeContrast) private var systemContrast
    let radius: CGFloat
    let tint: [Color]

    func body(content: Content) -> some View {
        let useHighContrast = highContrast || systemContrast == .increased
        content
            .background {
                RoundedRectangle(
                    cornerRadius: radius,
                    style: .continuous
                )
                .fill(
                    Color(.secondarySystemGroupedBackground)
                        .opacity(colorScheme == .dark ? 0.94 : 0.86)
                )
                .overlay {
                    if !tint.isEmpty {
                        RoundedRectangle(
                            cornerRadius: radius,
                            style: .continuous
                        )
                        .fill(
                            LinearGradient(
                                colors: tint,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    }
                }
            }
            .overlay {
                RoundedRectangle(
                    cornerRadius: radius,
                    style: .continuous
                )
                .stroke(
                    Color.primary.opacity(
                        useHighContrast ? 0.48 : 0.055
                    ),
                    lineWidth: useHighContrast ? 2 : 1
                )
            }
            .shadow(
                color: .black.opacity(0.035),
                radius: 10,
                x: 0,
                y: 4
            )
    }
}

extension View {
    func journalSurface(
        radius: CGFloat = 24,
        tint: [Color] = []
    ) -> some View {
        modifier(JournalSurface(radius: radius, tint: tint))
    }
}

struct JournalPageHeader: View {
    let eyebrow: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(eyebrow.uppercased())
                .font(.caption2.weight(.bold))
                .tracking(2)
                .foregroundStyle(JournalTheme.accent)

            Text(title)
                .font(
                    .system(
                        .largeTitle,
                        design: .rounded,
                        weight: .bold
                    )
                )
                .foregroundStyle(.primary)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct JournalEmptyState: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(JournalTheme.accent)
                .frame(minWidth: 64, minHeight: 64)
                .background {
                    Circle()
                        .fill(JournalTheme.accent.opacity(0.08))
                }

            Text(title)
                .font(
                    .system(
                        .headline,
                        design: .rounded,
                        weight: .semibold
                    )
                )
                .multilineTextAlignment(.center)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(26)
        .frame(maxWidth: .infinity)
        .journalSurface()
    }
}

struct JournalSettingsButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "gearshape")
                .font(.title3.weight(.medium))
                .foregroundStyle(JournalTheme.accent)
                .frame(minWidth: 48, minHeight: 48)
                .journalSurface(radius: 17)
        }
        .accessibilityLabel("Open settings")
    }
}

struct LargerTextModifier: ViewModifier {
    let enabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.dynamicTypeSize(.xxxLarge ... .accessibility5)
        } else {
            content
        }
    }
}

private struct JournalReduceMotionKey: EnvironmentKey {
    static let defaultValue = false
}

private struct JournalHighContrastKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var journalReduceMotion: Bool {
        get { self[JournalReduceMotionKey.self] }
        set { self[JournalReduceMotionKey.self] = newValue }
    }

    var journalHighContrast: Bool {
        get { self[JournalHighContrastKey.self] }
        set { self[JournalHighContrastKey.self] = newValue }
    }
}
