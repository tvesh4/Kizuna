import SwiftUI

struct TabBarView: View {
    @Binding var tab: AppTab
    var onAdd: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 2) {
                tabButton(
                    .home,
                    title: "Home",
                    icon: "house",
                    selectedIcon: "house.fill"
                )

                tabButton(
                    .calendar,
                    title: "Calendar",
                    icon: "calendar",
                    selectedIcon: "calendar"
                )

                tabButton(
                    .list,
                    title: "Timeline",
                    icon: "book.closed",
                    selectedIcon: "book.closed.fill"
                )

                tabButton(
                    .search,
                    title: "Search",
                    icon: "magnifyingglass",
                    selectedIcon: "magnifyingglass"
                )
            }
            .padding(7)
            .background(.regularMaterial, in: Capsule())
            .overlay {
                Capsule()
                    .stroke(
                        JournalTheme.accent.opacity(0.12),
                        lineWidth: 1
                    )
            }
            .shadow(
                color: .black.opacity(0.08),
                radius: 12,
                x: 0,
                y: 5
            )

            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 56, height: 56)
                    .background {
                        JournalFeatureGradient()
                    }
                    .clipShape(Circle())
                    .overlay {
                        Circle()
                            .stroke(
                                JournalTheme.accent.opacity(0.18),
                                lineWidth: 1
                            )
                    }
                    .shadow(
                        color: .black.opacity(0.08),
                        radius: 10,
                        x: 0,
                        y: 4
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add journal entry")
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .frame(maxWidth: 540)
    }

    private func tabButton(
        _ target: AppTab,
        title: String,
        icon: String,
        selectedIcon: String
    ) -> some View {
        let isSelected = tab == target

        return Button {
            tab = target
        } label: {
            VStack(spacing: 4) {
                Image(
                    systemName: isSelected ? selectedIcon : icon
                )
                .font(.system(size: 18, weight: .medium))

                Text(title)
                    .font(
                        .system(
                            size: 9,
                            weight: isSelected ? .semibold : .medium,
                            design: .rounded
                        )
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(
                isSelected
                    ? JournalTheme.accent
                    : Color.secondary
            )
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background {
                if isSelected {
                    Capsule()
                        .fill(JournalTheme.accent.opacity(0.10))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isSelected ? "Selected" : "")
    }
}
