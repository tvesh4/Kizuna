//
//  ExportFormat.swift
//  ELEC3644
//
//  Created by Tvesha Kumar on 1/11/2026.
//


import SwiftUI
import UIKit

// MARK: - Export format

enum ExportFormat: String, CaseIterable, Identifiable {
    case text = "Text"
    case markdown = "Markdown"
    case pdf = "PDF"

    var id: String { rawValue }

    var fileExtension: String {
        switch self {
        case .text: return "txt"
        case .markdown: return "md"
        case .pdf: return "pdf"
        }
    }

    var mimeType: String {
        switch self {
        case .text: return "text/plain"
        case .markdown: return "text/markdown"
        case .pdf: return "application/pdf"
        }
    }

    var systemImage: String {
        switch self {
        case .text: return "doc.text"
        case .markdown: return "doc.richtext"
        case .pdf: return "doc.fill"
        }
    }
}

// MARK: - Export options

struct ExportOptions {
    var includeText = true
    var includePhotos = true
    var includeLocation = false
    var includeMood = true
    var includeTags = true
    var format: ExportFormat = .markdown
}

// MARK: - Main view

struct ExportPreviewView: View {
    @EnvironmentObject var store: JournalStore
    @Environment(\.dismiss) private var dismiss

    /// Entries the user has chosen (passed in from a caller, or picked here)
    @State private var selectedEntryIDs: Set<UUID>
    @State private var options = ExportOptions()
    @State private var showEntryPicker = false
    @State private var exportURL: URL?
    @State private var showShare = false

    init(entries: [JournalEntry]) {
        // Preselect all entries passed in
        _selectedEntryIDs = State(initialValue: Set(entries.map { $0.id }))
    }

    // MARK: Derived

    private var selectedEntries: [JournalEntry] {
        store.entries
            .filter { selectedEntryIDs.contains($0.id) }
            .sorted { $0.startDate > $1.startDate }
    }

    private var previewText: String {
        ExportBuilder.text(for: selectedEntries, options: options)
    }

    // MARK: Body

    var body: some View {
        NavigationStack {
            Form {
                // MARK: Entries
                Section {
                    Button {
                        showEntryPicker = true
                    } label: {
                        HStack {
                            Label("Entries", systemImage: "list.bullet.rectangle")
                            Spacer()
                            Text("\(selectedEntries.count) selected")
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)
                }

                // MARK: Content
                Section("Include") {
                    Toggle("Text", isOn: $options.includeText)
                    Toggle("Photos", isOn: $options.includePhotos)
                    Toggle("Mood", isOn: $options.includeMood)
                    Toggle("Tags", isOn: $options.includeTags)
                    Toggle("Location", isOn: $options.includeLocation)
                }

                // MARK: Format
                Section("Format") {
                    Picker("Format", selection: $options.format) {
                        ForEach(ExportFormat.allCases) { f in
                            Label(f.rawValue, systemImage: f.systemImage)
                                .tag(f)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // MARK: Preview
                Section("Preview") {
                    ScrollView {
                        Text(previewText.isEmpty
                             ? "Nothing selected — choose entries above."
                             : previewText)
                            .font(.system(.footnote, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .padding(.vertical, 4)
                    }
                    .frame(minHeight: 220)
                }
            }
            .navigationTitle("Export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        buildAndShare()
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                    .disabled(selectedEntries.isEmpty)
                }
            }
            .sheet(isPresented: $showEntryPicker) {
                EntryMultiPickerView(selectedIDs: $selectedEntryIDs)
                    .environmentObject(store)
            }
            .sheet(isPresented: $showShare) {
                if let exportURL {
                    ShareSheet(items: [exportURL])
                }
            }
        }
    }

    // MARK: Export

    private func buildAndShare() {
        let entries = selectedEntries

        switch options.format {
        case .text, .markdown:
            let text = ExportBuilder.text(for: entries, options: options)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("Kizuna-Export.\(options.format.fileExtension)")
            try? text.write(to: url, atomically: true, encoding: .utf8)
            exportURL = url

        case .pdf:
            let data = ExportBuilder.pdfData(for: entries, options: options)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("Kizuna-Export.pdf")
            try? data.write(to: url)
            exportURL = url
        }

        showShare = true
    }
}

// MARK: - Share sheet wrapper

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

// MARK: - Multi-entry picker

struct EntryMultiPickerView: View {
    @EnvironmentObject var store: JournalStore
    @Environment(\.dismiss) private var dismiss

    @Binding var selectedIDs: Set<UUID>

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.entries) { entry in
                    Button {
                        if selectedIDs.contains(entry.id) {
                            selectedIDs.remove(entry.id)
                        } else {
                            selectedIDs.insert(entry.id)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: selectedIDs.contains(entry.id)
                                  ? "checkmark.circle.fill"
                                  : "circle")
                                .foregroundStyle(.purple)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.dateRangeText)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text(entry.text.isEmpty
                                     ? entry.emotion.name
                                     : entry.text)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle("Choose Entries")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(selectedIDs.count == store.entries.count ? "Clear" : "All") {
                        if selectedIDs.count == store.entries.count {
                            selectedIDs.removeAll()
                        } else {
                            selectedIDs = Set(store.entries.map { $0.id })
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Builder

enum ExportBuilder {

    static func text(for entries: [JournalEntry], options: ExportOptions) -> String {
        entries.enumerated().map { idx, entry in
            var block: [String] = []

            // Heading
            switch options.format {
            case .markdown:
                block.append("## \(entry.dateRangeText)")
            default:
                block.append(entry.dateRangeText)
            }

            // Mood / tags
            if options.includeMood {
                block.append("Mood: \(entry.emotion.rawValue) \(entry.emotion.name)")
            }
            if options.includeTags {
                let tags = [entry.tag1, entry.tag2]
                    .filter { !$0.isEmpty && $0 != "tag1" && $0 != "tag2" }
                if !tags.isEmpty {
                    block.append("Tags: " + tags.joined(separator: ", "))
                }
            }

            // Text
            if options.includeText, !entry.text.isEmpty {
                block.append(entry.text)
            }

            // Location
            if options.includeLocation, let name = entry.locationName {
                block.append("📍 \(name)")
            }

            // Photos
            if options.includePhotos,
               let data = entry.photoData,
               let ui = UIImage(data: data) {
                if options.format == .markdown {
                    block.append("[Photo attached — \(ui.size.width)×\(ui.size.height)]")
                } else {
                    block.append("[Photo attached]")
                }
            }

            return block.joined(separator: "\n")
        }
        .joined(separator: options.format == .markdown ? "\n\n---\n\n" : "\n\n")
    }

    static func pdfData(for entries: [JournalEntry], options: ExportOptions) -> Data {
        let pageWidth: CGFloat = 612     // US Letter
        let pageHeight: CGFloat = 792
        let margin: CGFloat = 40
        let contentWidth = pageWidth - margin * 2

        let renderer = UIGraphicsPDFRenderer(
            bounds: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        )

        return renderer.pdfData { ctx in
            ctx.beginPage()
            var cursorY: CGFloat = margin

            func newPageIfNeeded(_ needed: CGFloat) {
                if cursorY + needed > pageHeight - margin {
                    ctx.beginPage()
                    cursorY = margin
                }
            }

            // Title
            let title = "Kizuna Journal Export"
            title.draw(
                at: CGPoint(x: margin, y: cursorY),
                withAttributes: [
                    .font: UIFont.boldSystemFont(ofSize: 22),
                    .foregroundColor: UIColor.label
                ]
            )
            cursorY += 36

            for entry in entries {
                // Date header
                newPageIfNeeded(30)
                entry.dateRangeText.draw(
                    at: CGPoint(x: margin, y: cursorY),
                    withAttributes: [
                        .font: UIFont.boldSystemFont(ofSize: 14),
                        .foregroundColor: UIColor.label
                    ]
                )
                cursorY += 20

                // Mood / tags line
                var metaParts: [String] = []
                if options.includeMood {
                    metaParts.append("\(entry.emotion.rawValue) \(entry.emotion.name)")
                }
                if options.includeTags {
                    let tags = [entry.tag1, entry.tag2]
                        .filter { !$0.isEmpty && $0 != "tag1" && $0 != "tag2" }
                    if !tags.isEmpty { metaParts.append(tags.joined(separator: ", ")) }
                }
                if !metaParts.isEmpty {
                    metaParts.joined(separator: "  •  ").draw(
                        at: CGPoint(x: margin, y: cursorY),
                        withAttributes: [
                            .font: UIFont.systemFont(ofSize: 11),
                            .foregroundColor: UIColor.secondaryLabel
                        ]
                    )
                    cursorY += 18
                }

                // Body text
                if options.includeText, !entry.text.isEmpty {
                    _ = CGRect(
                        x: margin, y: cursorY,
                        width: contentWidth, height: pageHeight
                    )
                    let bounding = (entry.text as NSString).boundingRect(
                        with: CGSize(width: contentWidth, height: .greatestFiniteMagnitude),
                        options: .usesLineFragmentOrigin,
                        attributes: [.font: UIFont.systemFont(ofSize: 12)],
                        context: nil
                    )
                    newPageIfNeeded(bounding.height)
                    (entry.text as NSString).draw(
                        with: CGRect(
                            x: margin, y: cursorY,
                            width: contentWidth, height: bounding.height
                        ),
                        options: .usesLineFragmentOrigin,
                        attributes: [
                            .font: UIFont.systemFont(ofSize: 12),
                            .foregroundColor: UIColor.label
                        ],
                        context: nil
                    )
                    cursorY += bounding.height + 10
                }

                // Location
                if options.includeLocation, let name = entry.locationName {
                    newPageIfNeeded(18)
                    "📍 \(name)".draw(
                        at: CGPoint(x: margin, y: cursorY),
                        withAttributes: [
                            .font: UIFont.systemFont(ofSize: 11),
                            .foregroundColor: UIColor.systemPurple
                        ]
                    )
                    cursorY += 18
                }

                // Photo
                if options.includePhotos,
                   let data = entry.photoData,
                   let ui = UIImage(data: data) {
                    let maxW = contentWidth
                    let scale = min(1, maxW / ui.size.width)
                    let drawSize = CGSize(
                        width: ui.size.width * scale,
                        height: min(220, ui.size.height * scale)
                    )
                    newPageIfNeeded(drawSize.height + 12)
                    ui.draw(in: CGRect(
                        x: margin, y: cursorY,
                        width: drawSize.width, height: drawSize.height
                    ))
                    cursorY += drawSize.height + 12
                }

                // Divider
                cursorY += 12
                let line = UIBezierPath()
                line.move(to: CGPoint(x: margin, y: cursorY))
                line.addLine(to: CGPoint(x: pageWidth - margin, y: cursorY))
                UIColor.systemGray4.setStroke()
                line.lineWidth = 0.5
                line.stroke()
                cursorY += 20
            }
        }
    }
}
