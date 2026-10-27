//
//  JournalAppApp.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

@main
struct JournalAppApp: App {
    @StateObject private var store = JournalStore()
    @AppStorage("darkMode") private var darkMode: Bool = false

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(darkMode ? .dark : .light)
        }
    }
}
