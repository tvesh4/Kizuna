//
//  SettingsView.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//



import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: JournalStore

    
    @AppStorage("darkMode") private var darkMode = false
    @AppStorage("useEmotionColors") private var useEmotionColors = true
    @AppStorage("accentColorName") private var accentColorName = "Purple"

    //  Accessibility
    @AppStorage("reduceMotion") private var reduceMotion = false
    @AppStorage("largerText") private var largerText = false
    @AppStorage("highContrast") private var highContrast = false

    //  Storage
    @AppStorage("autoBackup") private var autoBackup = true
    @AppStorage("photoQuality") private var photoQuality = "High"

    // privacy
    @AppStorage("aiSuggestions") private var aiSuggestions = false
    @AppStorage("onDeviceAI") private var onDeviceAI = true

    // Sync
    @AppStorage("iCloudSync") private var iCloudSync = false
    @AppStorage("wifiOnlySync") private var wifiOnlySync = true

    // Alerts
    @State private var showDeleteAllConfirm = false
    @State private var showClearCacheConfirm = false

    var body: some View {
        NavigationStack {
            Form {

                //  Appearance
                Section {
                    Toggle("Dark Mode", isOn: $darkMode)
                    Toggle("Emotion-based Colors", isOn: $useEmotionColors)

                    Picker("Accent Color", selection: $accentColorName) {
                        Text("Purple").tag("Purple")
                        Text("Blue").tag("Blue")
                        Text("Pink").tag("Pink")
                        Text("Green").tag("Green")
                    }
                } header: {
                    Label("Appearance", systemImage: "paintbrush")
                }

                // MAccessibility
                Section {
                    Toggle("Reduce Motion", isOn: $reduceMotion)
                    Toggle("Larger Text", isOn: $largerText)
                    Toggle("High Contrast", isOn: $highContrast)
                } header: {
                    Label("Accessibility", systemImage: "accessibility")
                } footer: {
                    Text("Accessibility toggles affect how the app is displayed. "
                         + "Currently these are UI previews.")
                        .font(.caption2)
                }

                // Storage
                Section {
                    LabeledContent("Entries", value: "\(store.entries.count)")

                    LabeledContent("Media Storage", value: estimatedMediaSize())

                    Picker("Photo Quality", selection: $photoQuality) {
                        Text("Low").tag("Low")
                        Text("Medium").tag("Medium")
                        Text("High").tag("High")
                    }

                    Toggle("Auto-backup", isOn: $autoBackup)

                    Button("Clear Cache", role: .destructive) {
                        showClearCacheConfirm = true
                    }
                } header: {
                    Label("Storage", systemImage: "internaldrive")
                }

                //  Data / Export
                Section {
                    NavigationLink {
                        ExportPreviewView(entries: store.entries)
                            .environmentObject(store)
                    } label: {
                        Label("Export Entries", systemImage: "square.and.arrow.up")
                    }

                    Button("Delete All Entries", role: .destructive) {
                        showDeleteAllConfirm = true
                    }
                } header: {
                    Label("Data", systemImage: "tray.full")
                }

                // Privacy & AI
                Section {
                    Toggle("AI Writing Suggestions", isOn: $aiSuggestions)
                    Toggle("On-device Only", isOn: $onDeviceAI)
                        .disabled(!aiSuggestions)

                    Button {
                        // would open privacy policy in real app
                    } label: {
                        Label("Privacy Policy", systemImage: "lock.shield")
                    }
                } header: {
                    Label("Privacy & AI", systemImage: "sparkles")
                } footer: {
                    Text("When AI suggestions are enabled, short prompts may be sent "
                         + "to Apple's on-device model. Nothing leaves your device "
                         + "when “On-device Only” is on.")
                        .font(.caption2)
                }

                // Sync
                Section {
                    Toggle("iCloud Sync", isOn: $iCloudSync)
                    Toggle("Wi-Fi Only", isOn: $wifiOnlySync)
                        .disabled(!iCloudSync)

                    LabeledContent("Last Sync",
                                   value: iCloudSync ? "Just now" : "Never")
                } header: {
                    Label("Sync", systemImage: "icloud")
                } footer: {
                    Text("iCloud Sync keeps your entries in step across your "
                         + "devices. Sync is a UI preview in this prototype.")
                        .font(.caption2)
                }

                //  About
                Section {
                    LabeledContent("Version", value: "1.0.0")
                    LabeledContent("Prototype", value: "Low-fidelity")
                    LabeledContent("Built with", value: "SwiftUI")
                } header: {
                    Label("About", systemImage: "info.circle")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Delete all entries?", isPresented: $showDeleteAllConfirm) {
                Button("Delete All", role: .destructive) {
                    for entry in store.entries {
                        store.delete(entry)
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Clear cache?", isPresented: $showClearCacheConfirm) {
                Button("Clear", role: .destructive) {
                    // no-op placeholder
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }



    /// Rough estimate of how much space entries take
    private func estimatedMediaSize() -> String {
        let bytes = store.entries.reduce(0) { acc, entry in
            acc + (entry.photoData?.count ?? 0)
        }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
}
