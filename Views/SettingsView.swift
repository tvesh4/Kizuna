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

    
    @AppStorage("homePage") private var homePage = "home"
    @AppStorage("darkMode") private var darkMode = false
    @AppStorage("useEmotionColors") private var useEmotionColors = true

    //  Accessibility
    @AppStorage("reduceMotion") private var reduceMotion = false
    @AppStorage("largerText") private var largerText = false
    @AppStorage("highContrast") private var highContrast = false

    //  Storage
    @AppStorage("autoBackup") private var autoBackup = true
    @AppStorage("photoQuality") private var photoQuality = "High"

    // privacy
    @AppStorage("aiSuggestions") private var aiSuggestions = false

    // mood suggestions
    @AppStorage("moodSuggestionEnabled") private var moodSuggestionEnabled = true
    @AppStorage("moodAutoApply") private var moodAutoApply = false

    // Sync
    @AppStorage("iCloudSync") private var iCloudSync = false
    @AppStorage("wifiOnlySync") private var wifiOnlySync = true

    // Alerts
    @State private var showDeleteAllConfirm = false

    var body: some View {
        NavigationStack {
            Form {

                Section {
                    Picker("Home Page", selection: $homePage) {
                        Text("Today").tag("home")
                        Text("Calendar").tag("calendar")
                        Text("Timeline").tag("timeline")
                        Text("Memories").tag("memories")
                    }
                } header: {
                    Label("Preferences", systemImage: "slider.horizontal.3")
                } footer: {
                    Text("The page shown when you open Kizuna.")
                }

                //  Appearance
                Section {
                    Toggle("Dark Mode", isOn: $darkMode)
                    Toggle("Emotion-based Colors", isOn: $useEmotionColors)
                } header: {
                    Label("Appearance", systemImage: "paintbrush")
                }

                // Mood Suggestion
                Section {
                    Text("Kizuna can read your entry on this device and suggest how it might feel. "
                         + "Nothing leaves your phone, and a mood you choose yourself is never changed.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Toggle("Possible Mood Suggestion", isOn: $moodSuggestionEnabled)
                    Toggle("Auto Apply", isOn: $moodAutoApply)
                        .disabled(!moodSuggestionEnabled)
                } header: {
                    Label("Mood Suggestion", systemImage: "face.smiling")
                } footer: {
                    Text("Possible Mood Suggestion shows up to two moods under your writing for you to tap. "
                         + "Auto Apply fills the primary and secondary mood for you instead, so the suggestion block is not shown. "
                         + "Auto Apply needs Possible Mood Suggestion to be on.")
                        .font(.caption2)
                }
                .onChange(of: moodSuggestionEnabled) { _, enabled in
                    if !enabled {
                        moodAutoApply = false
                    }
                }

                // MAccessibility
                Section {
                    Toggle("Reduce Motion", isOn: $reduceMotion)
                    Toggle("Larger Text", isOn: $largerText)
                    Toggle("High Contrast", isOn: $highContrast)
                } header: {
                    Label("Accessibility", systemImage: "accessibility")
                } footer: {
                    Text("Larger Text raises the app's minimum text size. "
                         + "Reduce Motion and High Contrast adjust accessibility rendering.")
                        .font(.caption2)
                }

                // Storage
                Section {
                    LabeledContent("Entries", value: "\(store.entries.count)")

                    LabeledContent("Media Storage", value: formattedMediaStorage)

                    Picker("Photo Quality", selection: $photoQuality) {
                        Text("Low").tag("Low")
                        Text("Medium").tag("Medium")
                        Text("High").tag("High")
                    }

                    Toggle("Auto-backup", isOn: $autoBackup)

                    Text("Clear Cache (Preview)")
                        .foregroundStyle(.secondary)

                    if let persistenceError = store.persistenceError {
                        Text("Couldn't save journal data: \(persistenceError)")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Label("Storage", systemImage: "internaldrive")
                } footer: {
                    Text("Entry count and media size reflect saved entries and attached photos, drawings, and voice memos. "
                         + "Photo quality and auto-backup are previews and don't change stored data.")
                        .font(.caption2)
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
                    LabeledContent("Processing", value: "On this device")

                    Button {
                        // would open privacy policy in real app
                    } label: {
                        Label("Privacy Policy", systemImage: "lock.shield")
                    }
                } header: {
                    Label("Privacy & AI", systemImage: "sparkles")
                } footer: {
                    Text("Suggestions use Apple's Foundation Models on-device only. "
                         + "They require iOS 26, a compatible device, and Apple Intelligence. "
                         + "Journal text is not sent to a server.")
                        .font(.caption2)
                }

                // Sync
                Section {
                    Toggle("iCloud Sync", isOn: $iCloudSync)
                    Toggle("Wi-Fi Only", isOn: $wifiOnlySync)
                        .disabled(!iCloudSync)

                    LabeledContent("Status", value: store.syncStatus)
                    LabeledContent(
                        "Last Sync",
                        value: store.lastSyncDate?.formatted(date: .abbreviated, time: .shortened) ?? "Never"
                    )

                    if let syncError = store.syncError {
                        Text(syncError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    Button("Sync Now") {
                        store.syncNow()
                    }
                    .disabled(!iCloudSync || store.syncStatus == "Syncing")
                } header: {
                    Label("Sync", systemImage: "icloud")
                } footer: {
                    Text("Entries and attached media sync through your private CloudKit database. "
                         + "Enable the iCloud capability and CloudKit container in the app target.")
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
            .preferredColorScheme(darkMode ? .dark : .light)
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
        }
    }

    private var formattedMediaStorage: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: store.mediaStorageBytes)
    }
}

#Preview("iPhone 17 Pro", traits: .fixedLayout(width: 402, height: 874)) {
    SettingsView()
        .environmentObject(JournalStore())
}
