import SwiftUI

struct TabBarView: View {
    @Binding var tab: AppTab
    var onAdd: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            barContent
        }
    }

    private var barContent: some View {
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
            .glassEffect(.regular.interactive(), in: Capsule())

            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.title.weight(.medium))
                    .foregroundStyle(.primary)
                    .frame(width: 62, height: 62)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: Circle())
            .accessibilityLabel("Add journal entry")
        }
        .padding(.horizontal, 16)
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
                .font(
                    dynamicTypeSize.isAccessibilitySize
                        ? .title3
                        : .body.weight(.medium)
                )

                if !dynamicTypeSize.isAccessibilitySize {
                    Text(title)
                        .font(.caption2.weight(isSelected ? .semibold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .foregroundStyle(
                isSelected
                    ? JournalTheme.accent
                    : Color.secondary
            )
            .frame(maxWidth: .infinity, minHeight: 48)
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
