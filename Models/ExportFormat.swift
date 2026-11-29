//
//  ExportFormat.swift
//

import SwiftUI
import UIKit
import PencilKit
import CoreText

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
    var includeDrawings = true
    var includeLocation = false
    var includeMood = true
    var includeTags = true
    var format: ExportFormat = .markdown
}

// MARK: - Share payload

private struct JournalExportPayload: Identifiable {
    let id = UUID()
    let urls: [URL]
}

// MARK: - Export errors

private enum JournalExportError: LocalizedError {
    case invalidPhoto
    case invalidDrawing
    case imageEncodingFailed
    case pdfTextLayoutFailed

    var errorDescription: String? {
        switch self {
        case .invalidPhoto:
            return "One of the attached photos couldn't be opened."

        case .invalidDrawing:
            return "One of the attached drawings couldn't be opened."

        case .imageEncodingFailed:
            return "An attachment couldn't be converted to an image."

        case .pdfTextLayoutFailed:
            return "Some journal text couldn't be laid out in the PDF."
        }
    }
}

// MARK: - Main export view

struct ExportPreviewView: View {
    @EnvironmentObject var store: JournalStore
    @Environment(\.dismiss) private var dismiss

    @State private var selectedEntryIDs: Set<UUID>
    @State private var options = ExportOptions()
    @State private var showEntryPicker = false

    @State private var exportPayload: JournalExportPayload?
    @State private var exportError: String?

    init(entries: [JournalEntry]) {
        _selectedEntryIDs = State(
            initialValue: Set(entries.map(\.id))
        )
    }

    private var selectedEntries: [JournalEntry] {
        store.entries
            .filter { selectedEntryIDs.contains($0.id) }
            .sorted { $0.startDate > $1.startDate }
    }

    private var previewText: String {
        ExportBuilder.text(
            for: selectedEntries,
            options: options
        )
    }

    private var exportErrorAlert: Binding<Bool> {
        Binding(
            get: { exportError != nil },
            set: { isPresented in
                if !isPresented {
                    exportError = nil
                }
            }
        )
    }

    var body: some View {
        // SettingsView already supplies the NavigationStack.
        Form {
            // MARK: Entries

            Section {
                Button {
                    showEntryPicker = true
                } label: {
                    HStack {
                        Label(
                            "Entries",
                            systemImage: "list.bullet.rectangle"
                        )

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

            Section {
                Toggle("Text", isOn: $options.includeText)
                Toggle("Photos", isOn: $options.includePhotos)
                Toggle("Drawings", isOn: $options.includeDrawings)
                Toggle("Mood", isOn: $options.includeMood)
                Toggle("Tags", isOn: $options.includeTags)
                Toggle("Location", isOn: $options.includeLocation)
            } header: {
                Text("Include")
            } footer: {
                Text("Drawings are exported as images. Voice memos aren't included.")
            }

            // MARK: Format

            Section {
                Picker("Format", selection: $options.format) {
                    ForEach(ExportFormat.allCases) { format in
                        Text(format.rawValue)
                            .tag(format)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Format")
            } footer: {
                if options.format == .pdf {
                    Text("Photos and drawings are embedded in one PDF.")
                } else {
                    Text(
                        "The journal and its image attachments are shared "
                        + "as separate files. Save all files into the same "
                        + "folder. Markdown references those image filenames."
                    )
                }
            }

            // MARK: Preview

            Section {
                ScrollView {
                    Text(
                        previewText.isEmpty
                            ? "Nothing selected — choose entries above."
                            : previewText
                    )
                    .font(
                        .system(
                            .footnote,
                            design: .monospaced
                        )
                    )
                    .frame(
                        maxWidth: .infinity,
                        alignment: .leading
                    )
                    .textSelection(.enabled)
                    .padding(.vertical, 4)
                }
                .frame(minHeight: 220)
            } header: {
                Text("Text Preview")
            } footer: {
                if options.format == .pdf {
                    Text("Images appear in the exported PDF, not this text preview.")
                }
            }
        }
        .navigationTitle("Export")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    buildAndShare()
                } label: {
                    Label(
                        "Export",
                        systemImage: "square.and.arrow.up"
                    )
                }
                .disabled(selectedEntries.isEmpty)
            }
        }
        .sheet(isPresented: $showEntryPicker) {
            EntryMultiPickerView(
                selectedIDs: $selectedEntryIDs
            )
            .environmentObject(store)
        }
        .sheet(item: $exportPayload) { payload in
            ShareSheet(items: payload.urls.map { $0 as Any })
        }
        .alert(
            "Couldn't export journal",
            isPresented: exportErrorAlert
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(exportError ?? "Try again.")
        }
    }

    private func buildAndShare() {
        let entries = selectedEntries
        guard !entries.isEmpty else { return }

        do {
            let urls = try ExportBuilder.makeFiles(
                for: entries,
                options: options
            )

            // Present only when the files are ready.
            exportPayload = JournalExportPayload(urls: urls)
        } catch {
            exportError = error.localizedDescription
        }
    }
}

// MARK: - Share sheet

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(
        context: Context
    ) -> UIActivityViewController {
        UIActivityViewController(
            activityItems: items,
            applicationActivities: nil
        )
    }

    func updateUIViewController(
        _ controller: UIActivityViewController,
        context: Context
    ) {}
}

// MARK: - Entry picker

struct EntryMultiPickerView: View {
    @EnvironmentObject var store: JournalStore
    @Environment(\.dismiss) private var dismiss

    @Binding var selectedIDs: Set<UUID>

    private var allIDs: Set<UUID> {
        Set(store.entries.map(\.id))
    }

    private var allSelected: Bool {
        !allIDs.isEmpty && allIDs.isSubset(of: selectedIDs)
    }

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
                            Image(
                                systemName: selectedIDs.contains(entry.id)
                                    ? "checkmark.circle.fill"
                                    : "circle"
                            )
                            .foregroundStyle(.purple)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.dateRangeText)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)

                                Text(
                                    entry.text.isEmpty
                                        ? entry.emotion.name
                                        : entry.text
                                )
                                .foregroundStyle(.primary)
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
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .topBarLeading) {
                    Button(allSelected ? "Clear" : "All") {
                        if allSelected {
                            selectedIDs.removeAll()
                        } else {
                            selectedIDs = allIDs
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Export builder

enum ExportBuilder {

    // MARK: Build files

    static func makeFiles(
        for entries: [JournalEntry],
        options: ExportOptions
    ) throws -> [URL] {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "Kizuna-Export-\(UUID().uuidString)",
                isDirectory: true
            )

        try FileManager.default.createDirectory(
            at: folder,
            withIntermediateDirectories: true,
            attributes: nil
        )

        do {
            let journalURL = folder.appendingPathComponent(
                "Kizuna-Journal.\(options.format.fileExtension)"
            )

            if options.format == .pdf {
                let data = try pdfData(
                    for: entries,
                    options: options
                )

                try data.write(
                    to: journalURL,
                    options: .atomic
                )

                return [journalURL]
            }

            // Text / Markdown document
            try text(for: entries, options: options)
                .write(
                    to: journalURL,
                    atomically: true,
                    encoding: .utf8
                )

            var urls = [journalURL]

            // Actual image files referenced by the document
            for (index, entry) in entries.enumerated() {
                if options.includePhotos,
                   let data = entry.photoData {
                    guard let image = UIImage(data: data) else {
                        throw JournalExportError.invalidPhoto
                    }

                    let url = folder.appendingPathComponent(
                        photoFilename(index: index)
                    )

                    try writePNG(image, to: url)
                    urls.append(url)
                }

                if options.includeDrawings,
                   let data = entry.drawingData,
                   let image = try drawingImage(from: data) {
                    let url = folder.appendingPathComponent(
                        drawingFilename(index: index)
                    )

                    try writePNG(image, to: url)
                    urls.append(url)
                }
            }

            return urls
        } catch {
            // Remove incomplete exports.
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    // MARK: Text / Markdown

    static func text(
        for entries: [JournalEntry],
        options: ExportOptions
    ) -> String {
        guard !entries.isEmpty else { return "" }

        let isMarkdown = options.format == .markdown

        let heading = isMarkdown
            ? "# Kizuna Journal Export"
            : "Kizuna Journal Export"

        let blocks = entries.enumerated().map { index, entry in
            var block: [String] = []

            block.append(
                isMarkdown
                    ? "## \(entry.dateRangeText)"
                    : entry.dateRangeText
            )

            if let title = entry.title, !title.isEmpty {
                block.append(
                    isMarkdown
                        ? "### \(title)"
                        : "Title: \(title)"
                )
            }

            if options.includeMood {
                block.append(
                    "Mood: \(entry.emotion.rawValue) \(entry.emotion.name)"
                )
            }

            if options.includeTags {
                let tags = tags(for: entry)

                if !tags.isEmpty {
                    block.append(
                        "Tags: " + tags.joined(separator: ", ")
                    )
                }
            }

            if options.includeText, !entry.text.isEmpty {
                block.append(
                    isMarkdown
                        ? JournalLinks.markdownLinks(in: entry.text)
                        : entry.text
                )
            }

            if options.includeLocation,
               let name = entry.locationName,
               !name.isEmpty {
                block.append("Location: \(name)")
            }

            if options.includePhotos, entry.photoData != nil {
                let filename = photoFilename(index: index)

                switch options.format {
                case .markdown:
                    block.append("![Journal photo](\(filename))")
                case .text:
                    block.append("Photo file: \(filename)")
                case .pdf:
                    block.append("[Photo included in PDF]")
                }
            }

            if options.includeDrawings,
               let data = entry.drawingData,
               let drawing = try? PKDrawing(data: data),
               !drawing.strokes.isEmpty {
                let filename = drawingFilename(index: index)

                switch options.format {
                case .markdown:
                    block.append("![Journal drawing](\(filename))")
                case .text:
                    block.append("Drawing file: \(filename)")
                case .pdf:
                    block.append("[Drawing included in PDF]")
                }
            }

            return block.joined(separator: "\n\n")
        }

        let separator = isMarkdown
            ? "\n\n---\n\n"
            : "\n\n------------------------------\n\n"

        return heading
            + "\n\n"
            + blocks.joined(separator: separator)
    }

    // MARK: PDF

    static func pdfData(
        for entries: [JournalEntry],
        options: ExportOptions
    ) throws -> Data {
        // Decode images before entering the renderer.
        let media: [[UIImage]] = try entries.map { entry in
            var images: [UIImage] = []

            if options.includePhotos,
               let data = entry.photoData {
                guard let image = UIImage(data: data) else {
                    throw JournalExportError.invalidPhoto
                }

                images.append(image)
            }

            if options.includeDrawings,
               let data = entry.drawingData,
               let image = try drawingImage(from: data) {
                images.append(image)
            }

            return images
        }

        let pageWidth: CGFloat = 612
        let pageHeight: CGFloat = 792
        let margin: CGFloat = 40

        let contentWidth = pageWidth - margin * 2
        let contentHeight = pageHeight - margin * 2
        let bottom = pageHeight - margin

        let bounds = CGRect(
            x: 0,
            y: 0,
            width: pageWidth,
            height: pageHeight
        )

        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextTitle as String: "Kizuna Journal Export",
            kCGPDFContextCreator as String: "Kizuna"
        ]

        let renderer = UIGraphicsPDFRenderer(
            bounds: bounds,
            format: format
        )

        var textLayoutFailed = false

        let data = renderer.pdfData { context in
            var cursorY = margin

            func beginPage() {
                context.beginPage()

                // Fixed white background, even in Dark Mode.
                context.cgContext.setFillColor(
                    UIColor.white.cgColor
                )
                context.cgContext.fill(bounds)

                cursorY = margin
            }

            func ensureSpace(_ height: CGFloat) {
                if cursorY + height > bottom {
                    beginPage()
                }
            }

            // Core Text draws as much text as fits, then continues
            // the remaining characters on the next page.
            func drawText(
                _ string: String,
                font: UIFont,
                color: UIColor = .black,
                spacingAfter: CGFloat = 10
            ) {
                guard !string.isEmpty else { return }

                let paragraph = NSMutableParagraphStyle()
                paragraph.lineSpacing = 3
                paragraph.lineBreakMode = .byWordWrapping

                let attributed = NSAttributedString(
                    string: string,
                    attributes: [
                        .font: font,
                        .foregroundColor: color,
                        .paragraphStyle: paragraph
                    ]
                )

                let framesetter = CTFramesetterCreateWithAttributedString(
                    attributed as CFAttributedString
                )

                var location = 0

                while location < attributed.length {
                    ensureSpace(font.lineHeight + 8)

                    let availableHeight = bottom - cursorY

                    let path = CGPath(
                        rect: CGRect(
                            x: 0,
                            y: 0,
                            width: contentWidth,
                            height: availableHeight
                        ),
                        transform: nil
                    )

                    let frame = CTFramesetterCreateFrame(
                        framesetter,
                        CFRange(
                            location: location,
                            length: attributed.length - location
                        ),
                        path,
                        nil
                    )

                    let visible = CTFrameGetVisibleStringRange(frame)

                    guard visible.length > 0 else {
                        // Avoid an infinite loop if a glyph can't fit.
                        if cursorY > margin {
                            beginPage()
                            continue
                        }

                        textLayoutFailed = true
                        return
                    }

                    let graphics = context.cgContext
                    graphics.saveGState()
                    graphics.textMatrix = .identity

                    graphics.translateBy(
                        x: margin,
                        y: cursorY + availableHeight
                    )
                    graphics.scaleBy(x: 1, y: -1)

                    CTFrameDraw(frame, graphics)
                    graphics.restoreGState()

                    // Find the bottom of the final drawn line.
                    let lines = CTFrameGetLines(frame) as! [CTLine]
                    var origins = Array(
                        repeating: CGPoint.zero,
                        count: lines.count
                    )

                    if !lines.isEmpty {
                        origins.withUnsafeMutableBufferPointer { buffer in
                            CTFrameGetLineOrigins(
                                frame,
                                CFRange(location: 0, length: 0),
                                buffer.baseAddress!
                            )
                        }

                        var descent: CGFloat = 0

                        _ = CTLineGetTypographicBounds(
                            lines[lines.count - 1],
                            nil,
                            &descent,
                            nil
                        )

                        let lastOrigin = origins[origins.count - 1]
                        let usedHeight = availableHeight
                            - lastOrigin.y
                            + descent

                        cursorY += ceil(usedHeight) + spacingAfter
                    }

                    location += visible.length

                    if location < attributed.length {
                        beginPage()
                    }
                }
            }

            func drawImage(_ image: UIImage) {
                guard image.size.width > 0,
                      image.size.height > 0 else {
                    return
                }

                // Fit within one page without stretching.
                let maximumHeight = contentHeight - 20

                let scale = min(
                    1,
                    min(
                        contentWidth / image.size.width,
                        maximumHeight / image.size.height
                    )
                )

                let size = CGSize(
                    width: image.size.width * scale,
                    height: image.size.height * scale
                )

                ensureSpace(size.height + 12)

                image.draw(
                    in: CGRect(
                        x: margin,
                        y: cursorY,
                        width: size.width,
                        height: size.height
                    )
                )

                cursorY += size.height + 12
            }

            beginPage()

            drawText(
                "Kizuna Journal Export",
                font: .boldSystemFont(ofSize: 22),
                spacingAfter: 18
            )

            for (index, entry) in entries.enumerated() {
                ensureSpace(65)

                drawText(
                    entry.dateRangeText,
                    font: .boldSystemFont(ofSize: 13),
                    color: .darkGray,
                    spacingAfter: 8
                )

                if let title = entry.title, !title.isEmpty {
                    drawText(
                        title,
                        font: .boldSystemFont(ofSize: 18)
                    )
                }

                var metadata: [String] = []

                if options.includeMood {
                    metadata.append(
                        "Mood: \(entry.emotion.rawValue) \(entry.emotion.name)"
                    )
                }

                if options.includeTags {
                    let entryTags = tags(for: entry)

                    if !entryTags.isEmpty {
                        metadata.append(
                            "Tags: " + entryTags.joined(separator: ", ")
                        )
                    }
                }

                if !metadata.isEmpty {
                    drawText(
                        metadata.joined(separator: "\n"),
                        font: .systemFont(ofSize: 11),
                        color: .darkGray
                    )
                }

                if options.includeText, !entry.text.isEmpty {
                    drawText(
                        entry.text,
                        font: .systemFont(ofSize: 12),
                        spacingAfter: 14
                    )
                }

                if options.includeLocation,
                   let name = entry.locationName,
                   !name.isEmpty {
                    drawText(
                        "Location: \(name)",
                        font: .systemFont(ofSize: 11),
                        color: .darkGray
                    )
                }

                for image in media[index] {
                    drawImage(image)
                }

                if index < entries.count - 1 {
                    ensureSpace(24)
                    cursorY += 8

                    let graphics = context.cgContext
                    graphics.saveGState()
                    graphics.setStrokeColor(
                        UIColor.lightGray.cgColor
                    )
                    graphics.setLineWidth(0.5)
                    graphics.move(
                        to: CGPoint(x: margin, y: cursorY)
                    )
                    graphics.addLine(
                        to: CGPoint(
                            x: pageWidth - margin,
                            y: cursorY
                        )
                    )
                    graphics.strokePath()
                    graphics.restoreGState()

                    cursorY += 16
                }
            }
        }

        if textLayoutFailed {
            throw JournalExportError.pdfTextLayoutFailed
        }

        return data
    }

    // MARK: Helpers

    private static func tags(
        for entry: JournalEntry
    ) -> [String] {
        entry.tags.filter { !$0.isEmpty }
    }

    private static func photoFilename(index: Int) -> String {
        "entry-\(index + 1)-photo.png"
    }

    private static func drawingFilename(index: Int) -> String {
        "entry-\(index + 1)-drawing.png"
    }

    private static func writePNG(
        _ image: UIImage,
        to url: URL
    ) throws {
        guard let data = image.pngData() else {
            throw JournalExportError.imageEncodingFailed
        }

        try data.write(to: url, options: .atomic)
    }

    private static func drawingImage(
        from data: Data
    ) throws -> UIImage? {
        let drawing: PKDrawing

        do {
            drawing = try PKDrawing(data: data)
        } catch {
            throw JournalExportError.invalidDrawing
        }

        guard !drawing.strokes.isEmpty else {
            return nil
        }

        let bounds = drawing.bounds.insetBy(dx: -8, dy: -8)

        guard !bounds.isNull,
              !bounds.isInfinite,
              bounds.width > 0,
              bounds.height > 0 else {
            throw JournalExportError.invalidDrawing
        }

        // Limit the rendered image's longest side to 2400 pixels.
        let longestSide = max(bounds.width, bounds.height)
        let scale = min(2, 2400 / longestSide)

        // Render consistently on a white background.
        let traits = UITraitCollection(userInterfaceStyle: .light)
        var result: UIImage?

        traits.performAsCurrent {
            let drawingImage = drawing.image(
                from: bounds,
                scale: scale
            )

            let rendererFormat = UIGraphicsImageRendererFormat()
            rendererFormat.scale = scale
            rendererFormat.opaque = true

            let renderer = UIGraphicsImageRenderer(
                size: bounds.size,
                format: rendererFormat
            )

            result = renderer.image { context in
                let rect = CGRect(
                    origin: .zero,
                    size: bounds.size
                )

                context.cgContext.setFillColor(
                    UIColor.white.cgColor
                )
                context.cgContext.fill(rect)

                drawingImage.draw(in: rect)
            }
        }

        guard let result else {
            throw JournalExportError.imageEncodingFailed
        }

        return result
    }
}

// MARK: - Preview

#Preview(
    "iPhone 17 Pro",
    traits: .fixedLayout(width: 402, height: 874)
) {
    NavigationStack {
        ExportPreviewView(entries: [])
    }
    .environmentObject(JournalStore())
}
