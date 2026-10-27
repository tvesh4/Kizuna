//
//  SettingsView.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("darkMode") private var darkMode: Bool = false
    @AppStorage("useEmotionColors") private var useEmotionColors: Bool = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Toggle("Dark Mode", isOn: $darkMode)
                    Toggle("Emotion-based colors", isOn: $useEmotionColors)
                        .help("Background changes with your mood")
                }
                Section("About") {
                    LabeledContent("Version", value: "1.0.0")
                    LabeledContent("Prototype", value: "Low-fidelity")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
