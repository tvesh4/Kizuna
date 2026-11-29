//
//  ContentView.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

enum AppTab { case home, calendar, list, search, add }

private struct OpenSettingsKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var openSettings: () -> Void {
        get { self[OpenSettingsKey.self] }
        set { self[OpenSettingsKey.self] = newValue }
    }
}

private struct TabTopBar: ViewModifier {
    @Environment(\.openSettings) private var openSettings

    func body(content: Content) -> some View {
        content.safeAreaBar(edge: .top, spacing: 0) {
            HStack {
                Spacer()

                Button(action: openSettings) {
                    Image(systemName: "gearshape")
                        .font(.title3.weight(.medium))
                        .frame(width: 48, height: 48)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Circle())
                .accessibilityLabel("Open settings")
            }
            .padding(.horizontal, 20)
        }
    }
}

extension View {
    // Apply to the root scroll view inside a NavigationStack so pushed
    // subpages don't inherit the bar.
    func tabTopBar() -> some View {
        modifier(TabTopBar())
    }
}

struct ContentView: View {
    @EnvironmentObject var store: JournalStore
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage("homePage") private var homePage = "home"
    @State private var tab: AppTab = .home
    @State private var appliedHomePage = false
    @State private var showAdd = false
    @State private var showSettings = false

    // The add tab only triggers the editor; it never becomes the selected tab.
    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { tab },
            set: { newTab in
                if newTab == .add {
                    showAdd = true
                } else {
                    tab = newTab
                }
            }
        )
    }

    var body: some View {
        TabView(selection: tabSelection) {
            Tab("Today", systemImage: "house.fill", value: AppTab.home) {
                HomeView()
            }

            Tab("Calendar", systemImage: "calendar", value: AppTab.calendar) {
                CalendarView()
            }

            Tab("Timeline", systemImage: "book.closed.fill", value: AppTab.list) {
                SearchView()
            }

            Tab("Memories", systemImage: "brain", value: AppTab.search) {
                MemoriesView()
            }

            Tab("New entry", systemImage: "plus", value: AppTab.add, role: .search) {
                Color.clear
            }
        }
        .tint(JournalTheme.accent)
        .onAppear {
            guard !appliedHomePage else { return }
            appliedHomePage = true
            switch homePage {
            case "calendar": tab = .calendar
            case "timeline": tab = .list
            case "memories": tab = .search
            default: tab = .home
            }
        }
        .environment(\.openSettings, { showSettings = true })
        .scrollEdgeEffectStyle(.soft, for: .all)
        .transaction { transaction in
            if systemReduceMotion {
                transaction.animation = nil
            }

        }
        .environment(\.openURL, OpenURLAction { url in
            guard JournalLinks.isHTTPURL(url) else { return .discarded }
            return .systemAction
        })
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showAdd) {
            AddEntryView()
        }
    }
}

#Preview("iPhone 17 Pro", traits: .fixedLayout(width: 402, height: 874)) {
    ContentView()
        .environmentObject(JournalStore())
}
