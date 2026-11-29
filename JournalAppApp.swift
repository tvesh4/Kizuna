//
//  JournalAppApp.swift
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

@main
struct JournalAppApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// Everything the app's `WindowGroup` shows, with all app-level
/// environment applied. Used by the app *and* by `#Preview` so the
/// canvas and the running app stay in sync.
struct RootView: View {
    @StateObject private var store = JournalStore()
    @AppStorage("darkMode") private var darkMode: Bool = false
    @AppStorage("reduceMotion") private var reduceMotion = false
    @AppStorage("largerText") private var largerText = false
    @AppStorage("highContrast") private var highContrast = false
    @AppStorage("iCloudSync") private var iCloudSync = false
    @AppStorage("wifiOnlySync") private var wifiOnlySync = true
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ContentView()
            .environmentObject(store)
            .preferredColorScheme(darkMode ? .dark : .light)
            .environment(\.journalReduceMotion, reduceMotion)
            .environment(\.journalHighContrast, highContrast)
            .modifier(LargerTextModifier(enabled: largerText))
            .transaction { transaction in
                if reduceMotion {
                    transaction.animation = nil
                }
            }
            .task {
                store.configureCloudSync(
                    enabled: iCloudSync,
                    wifiOnly: wifiOnlySync
                )
            }
            .onChange(of: iCloudSync) { _, enabled in
                store.configureCloudSync(
                    enabled: enabled,
                    wifiOnly: wifiOnlySync
                )
            }
            .onChange(of: wifiOnlySync) { _, wifiOnly in
                store.configureCloudSync(
                    enabled: iCloudSync,
                    wifiOnly: wifiOnly
                )
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    store.configureCloudSync(
                        enabled: iCloudSync,
                        wifiOnly: wifiOnlySync
                    )
                }
            }
    }
}

// MARK: - Previews

#Preview(
    "Whole app · iPhone 17 Pro",
    traits: .fixedLayout(width: 402, height: 874)
) {
    RootView()
}

#Preview(
    "Whole app · Dark · AX3",
    traits: .fixedLayout(width: 402, height: 874)
) {
    ContentView()
        .environmentObject(JournalStore())
        .environment(\.journalHighContrast, true)
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, .accessibility3)
}
