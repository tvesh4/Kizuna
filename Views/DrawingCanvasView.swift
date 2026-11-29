import PencilKit
import SwiftUI

struct DrawingCanvasView: View {
    let onSave: (Data?) -> Void
    let onCancel: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var model = DrawingCanvasModel()
    @State private var drawing: PKDrawing
    @State private var loadError: String?
    @State private var showClearConfirmation = false

    init(
        initialDrawing: Data?,
        onSave: @escaping (Data?) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.onSave = onSave
        self.onCancel = onCancel
        if let initialDrawing {
            do {
                _drawing = State(initialValue: try PKDrawing(data: initialDrawing))
            } catch {
                _drawing = State(initialValue: PKDrawing())
                _loadError = State(
                    initialValue: "The attached drawing couldn't be opened."
                )
            }
        } else {
            _drawing = State(initialValue: PKDrawing())
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let loadError {
                    Text(loadError)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                }

                CanvasRepresentable(
                    drawing: $drawing,
                    model: model,
                    backgroundColor: UIColor(
                        colorScheme == .dark ? .black : .white
                    ),
                    inkColor: UIColor(
                        colorScheme == .dark ? .white : .black
                    )
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("Drawing canvas")
                .accessibilityHint("Draw with your finger or Apple Pencil")

                HStack(spacing: 12) {
                    Button {
                        model.undo()
                    } label: {
                        Label("Undo", systemImage: "arrow.uturn.backward")
                    }
                    .disabled(!model.canUndo)
                    .accessibilityLabel("Undo drawing")

                    Button {
                        model.redo()
                    } label: {
                        Label("Redo", systemImage: "arrow.uturn.forward")
                    }
                    .disabled(!model.canRedo)
                    .accessibilityLabel("Redo drawing")

                    Spacer(minLength: 8)

                    Button(role: .destructive) {
                        showClearConfirmation = true
                    } label: {
                        Label("Clear", systemImage: "trash")
                    }
                    .accessibilityLabel("Clear drawing")
                }
                .buttonStyle(.bordered)
                .padding()
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("Drawing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        onCancel()
                        dismiss()
                    }
                    .accessibilityLabel("Cancel drawing")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onSave(drawing.strokes.isEmpty ? nil : drawing.dataRepresentation())
                        dismiss()
                    }
                    .accessibilityLabel("Save drawing")
                }
            }
            .alert("Clear this drawing?", isPresented: $showClearConfirmation) {
                Button("Clear", role: .destructive) {
                    model.clear()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes the drawing when you tap Done.")
            }
        }
        .tint(JournalTheme.accent)
    }
}

@MainActor
private final class DrawingCanvasModel: ObservableObject {
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false

    weak var canvasView: PKCanvasView?

    func refreshUndoState() {
        canUndo = canvasView?.undoManager?.canUndo ?? false
        canRedo = canvasView?.undoManager?.canRedo ?? false
    }

    func undo() {
        canvasView?.undoManager?.undo()
        refreshUndoState()
    }

    func redo() {
        canvasView?.undoManager?.redo()
        refreshUndoState()
    }

    func clear() {
        canvasView?.drawing = PKDrawing()
        canvasView?.undoManager?.removeAllActions()
        refreshUndoState()
    }
}

private struct CanvasRepresentable: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    @ObservedObject var model: DrawingCanvasModel
    let backgroundColor: UIColor
    let inkColor: UIColor

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.delegate = context.coordinator
        canvas.drawing = drawing
        canvas.drawingPolicy = .anyInput
        canvas.isScrollEnabled = false
        canvas.backgroundColor = backgroundColor
        canvas.tool = PKInkingTool(.pen, color: inkColor, width: 4)
        canvas.becomeFirstResponder()

        model.canvasView = canvas
        let toolPicker = PKToolPicker()
        context.coordinator.toolPicker = toolPicker
        toolPicker.addObserver(canvas)
        toolPicker.setVisible(true, forFirstResponder: canvas)
        model.refreshUndoState()
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        context.coordinator.parent = self
        canvas.backgroundColor = backgroundColor
        if canvas.window != nil {
            canvas.becomeFirstResponder()
            context.coordinator.toolPicker?.setVisible(
                true,
                forFirstResponder: canvas
            )
        }
    }

    static func dismantleUIView(_ canvas: PKCanvasView, coordinator: Coordinator) {
        coordinator.toolPicker?.setVisible(false, forFirstResponder: canvas)
        coordinator.toolPicker?.removeObserver(canvas)
    }

    @MainActor
    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: CanvasRepresentable
        var toolPicker: PKToolPicker?

        init(_ parent: CanvasRepresentable) {
            self.parent = parent
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            parent.drawing = canvasView.drawing
            parent.model.refreshUndoState()
        }
    }
}

#Preview("iPhone 17 Pro", traits: .fixedLayout(width: 402, height: 874)) {
    DrawingCanvasView(
        initialDrawing: nil,
        onSave: { _ in },
        onCancel: {}
    )
}
