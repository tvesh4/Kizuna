import ARKit
import CoreImage
import SceneKit
import SwiftUI
import UIKit

struct ARMemoryPlacementView: View {
    let title: String
    let text: String
    let photoData: Data?
    let worldMapData: Data?
    let anchorIdentifier: UUID?
    let onPhotoCapture: (Data) -> Void
    let onSavePin: (Data, UUID) -> Void

    @Environment(\.dismiss) private var dismiss
    @StateObject private var sessionController: ARMemorySessionController

    init(
        title: String,
        text: String,
        photoData: Data?,
        worldMapData: Data?,
        anchorIdentifier: UUID?,
        onPhotoCapture: @escaping (Data) -> Void,
        onSavePin: @escaping (Data, UUID) -> Void
    ) {
        self.title = title
        self.text = text
        self.photoData = photoData
        self.worldMapData = worldMapData
        self.anchorIdentifier = anchorIdentifier
        self.onPhotoCapture = onPhotoCapture
        self.onSavePin = onSavePin
        _sessionController = StateObject(
            wrappedValue: ARMemorySessionController(
                title: title,
                text: text,
                photoData: photoData,
                worldMapData: worldMapData,
                anchorIdentifier: anchorIdentifier
            )
        )
    }

    var body: some View {
        ZStack {
            if sessionController.isSupported {
                ARMemorySceneView(sessionController: sessionController)
                    .ignoresSafeArea()
            } else {
                Color.black.ignoresSafeArea()
            }

            VStack(spacing: 0) {
                header
                Spacer()
                statusPanel
                controls
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 28)
        }
        .background(.black)
        .preferredColorScheme(.dark)
        .onChange(of: photoData) { _, newPhotoData in
            sessionController.updateCard(
                title: title,
                text: text,
                photoData: newPhotoData
            )
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 46, height: 46)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close AR memory")

            VStack(alignment: .leading, spacing: 3) {
                Text("Room memory")
                    .font(.headline)
                Text(title.isEmpty ? "A little memory" : title)
                    .font(.caption)
                    .lineLimit(1)
                    .foregroundStyle(.white.opacity(0.8))
            }

            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
    }

    private var statusPanel: some View {
        Text(sessionController.status)
            .font(.system(.subheadline, design: .rounded, weight: .medium))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
            .padding(.bottom, 14)
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button {
                guard let data = sessionController.capturePhoto() else {
                    sessionController.showStatus("The camera frame isn’t ready yet.")
                    return
                }
                onPhotoCapture(data)
                sessionController.showStatus("Photo added to this memory.")
            } label: {
                Label("Take Photo", systemImage: "camera")
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!sessionController.isSupported)

            Button(action: savePin) {
                Label(
                    sessionController.isSavingPin ? "Saving…" : "Save Pin",
                    systemImage: "mappin.and.ellipse"
                )
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
                .background(
                    sessionController.placedAnchorIdentifier == nil
                        ? Color.white.opacity(0.18)
                        : JournalTheme.accent,
                    in: Capsule()
                )
            }
            .buttonStyle(.plain)
            .disabled(
                sessionController.placedAnchorIdentifier == nil
                    || sessionController.isSavingPin
            )
        }
        .font(.system(.subheadline, design: .rounded, weight: .semibold))
        .foregroundStyle(.white)
    }

    private func savePin() {
        sessionController.savePin { result in
            switch result {
            case .success(let savedPin):
                onSavePin(savedPin.worldMapData, savedPin.anchorIdentifier)
                dismiss()
            case .failure(let error):
                sessionController.showStatus(error.localizedDescription)
            }
        }
    }
}

private struct ARMemorySceneView: UIViewRepresentable {
    @ObservedObject var sessionController: ARMemorySessionController

    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView(frame: .zero)
        view.scene = SCNScene()
        view.delegate = sessionController
        view.session.delegate = sessionController
        view.session.delegateQueue = .main
        view.automaticallyUpdatesLighting = true
        sessionController.attach(to: view)

        let tap = UITapGestureRecognizer(
            target: sessionController,
            action: #selector(ARMemorySessionController.placeMemory(_:))
        )
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ view: ARSCNView, context: Context) {}

    static func dismantleUIView(_ view: ARSCNView, coordinator: ()) {
        view.session.pause()
        view.delegate = nil
        view.session.delegate = nil
    }
}

private final class ARMemorySessionController: NSObject,
    ObservableObject,
    ARSCNViewDelegate,
    ARSessionDelegate {

    struct SavedPin {
        let worldMapData: Data
        let anchorIdentifier: UUID
    }

    @Published private(set) var status: String
    @Published private(set) var placedAnchorIdentifier: UUID?
    @Published private(set) var isSavingPin = false

    let isSupported = ARWorldTrackingConfiguration.isSupported
    private(set) var title: String
    private(set) var text: String
    private(set) var photoData: Data?

    private let worldMapData: Data?
    private let initialAnchorIdentifier: UUID?
    private let imageContext = CIContext()
    private weak var sceneView: ARSCNView?
    private weak var memoryCardNode: SCNNode?
    private var cardImage: UIImage?
    private var explicitStatus = false
    private var isRestoringWorldMap = false

    init(
        title: String,
        text: String,
        photoData: Data?,
        worldMapData: Data?,
        anchorIdentifier: UUID?
    ) {
        self.title = title
        self.text = text
        self.photoData = photoData
        self.worldMapData = worldMapData
        initialAnchorIdentifier = anchorIdentifier
        placedAnchorIdentifier = anchorIdentifier
        if ARWorldTrackingConfiguration.isSupported {
            status = worldMapData == nil
                ? "Move your iPhone to scan the room, then tap a surface to place your memory."
                : "Look around slowly to find the saved pin in this room."
        } else {
            status = "AR room placement needs a supported iPhone camera. It can’t run in Simulator."
        }
        super.init()
        cardImage = makeCardImage()
    }

    func attach(to sceneView: ARSCNView) {
        self.sceneView = sceneView
        guard isSupported else {
            showStatus("AR room placement needs a supported iPhone camera. It can’t run in Simulator.")
            return
        }

        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal, .vertical]

        if let worldMapData {
            do {
                guard let worldMap = try NSKeyedUnarchiver.unarchivedObject(
                    ofClass: ARWorldMap.self,
                    from: worldMapData
                ) else {
                    throw ARMemorySessionError.invalidSavedMap
                }
                guard let initialAnchorIdentifier,
                      worldMap.anchors.contains(where: {
                          $0.identifier == initialAnchorIdentifier
                      }) else {
                    throw ARMemorySessionError.missingSavedPin
                }
                configuration.initialWorldMap = worldMap
                isRestoringWorldMap = true
            } catch {
                placedAnchorIdentifier = nil
                explicitStatus = true
                showStatus(
                    "The saved room map couldn’t be restored. Tap a surface to place a new pin."
                )
            }
        }

        sceneView.session.run(
            configuration,
            options: [.resetTracking, .removeExistingAnchors]
        )
    }

    func updateCard(title: String, text: String, photoData: Data?) {
        guard self.title != title
            || self.text != text
            || self.photoData != photoData else {
            return
        }
        self.title = title
        self.text = text
        self.photoData = photoData
        cardImage = makeCardImage()
        memoryCardNode?.geometry?.firstMaterial?.diffuse.contents = cardImage
    }

    func capturePhoto() -> Data? {
        guard let pixelBuffer = sceneView?.session.currentFrame?.capturedImage else {
            return nil
        }
        let image = CIImage(cvPixelBuffer: pixelBuffer).oriented(.right)
        guard let cgImage = imageContext.createCGImage(image, from: image.extent) else {
            return nil
        }
        return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.85)
    }

    func savePin(
        completion: @escaping (Result<SavedPin, Error>) -> Void
    ) {
        guard let sceneView,
              let anchorIdentifier = placedAnchorIdentifier else {
            completion(.failure(ARMemorySessionError.noPinToSave))
            return
        }

        isSavingPin = true
        sceneView.session.getCurrentWorldMap { [weak self] worldMap, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isSavingPin = false

                guard let worldMap else {
                    let saveError = error ?? ARMemorySessionError.mapUnavailable
                    self.showStatus(saveError.localizedDescription)
                    completion(.failure(saveError))
                    return
                }
                guard worldMap.anchors.contains(where: {
                    $0.identifier == anchorIdentifier
                }) else {
                    self.showStatus(
                        ARMemorySessionError.pinNotInSavedMap.localizedDescription
                    )
                    completion(.failure(ARMemorySessionError.pinNotInSavedMap))
                    return
                }

                do {
                    let data = try NSKeyedArchiver.archivedData(
                        withRootObject: worldMap,
                        requiringSecureCoding: true
                    )
                    self.showStatus("Pin saved to this room.")
                    completion(
                        .success(
                            SavedPin(
                                worldMapData: data,
                                anchorIdentifier: anchorIdentifier
                            )
                        )
                    )
                } catch {
                    self.showStatus(error.localizedDescription)
                    completion(.failure(error))
                }
            }
        }
    }

    func showStatus(_ message: String) {
        explicitStatus = true
        guard status != message else { return }
        status = message
    }

    @objc func placeMemory(_ gesture: UITapGestureRecognizer) {
        guard let sceneView,
              sceneView.session.currentFrame != nil else {
            showStatus("The room is still loading. Try again in a moment.")
            return
        }

        let point = gesture.location(in: sceneView)
        let planeQuery = sceneView.raycastQuery(
            from: point,
            allowing: .existingPlaneInfinite,
            alignment: .any
        )
        let estimatedQuery = sceneView.raycastQuery(
            from: point,
            allowing: .estimatedPlane,
            alignment: .any
        )
        let hit = planeQuery.flatMap {
            sceneView.session.raycast($0).first
        } ?? estimatedQuery.flatMap {
            sceneView.session.raycast($0).first
        }

        guard let hit else {
            showStatus("No surface found there. Move the camera to scan, then tap again.")
            return
        }

        if let placedAnchorIdentifier,
           let previousAnchor = sceneView.session.currentFrame?.anchors.first(where: {
               $0.identifier == placedAnchorIdentifier
           }) {
            sceneView.session.remove(anchor: previousAnchor)
        }

        let anchor = ARAnchor(transform: hit.worldTransform)
        placedAnchorIdentifier = anchor.identifier
        explicitStatus = true
        status = "Memory placed. Save the pin to remember this room."
        sceneView.session.add(anchor: anchor)
    }

    func renderer(
        _ renderer: SCNSceneRenderer,
        nodeFor anchor: ARAnchor
    ) -> SCNNode? {
        guard anchor.identifier == placedAnchorIdentifier else {
            return nil
        }

        let plane = SCNPlane(width: 0.38, height: 0.50)
        let material = SCNMaterial()
        material.diffuse.contents = cardImage
        material.lightingModel = .constant
        material.isDoubleSided = true
        plane.materials = [material]

        let node = SCNNode(geometry: plane)
        node.constraints = [SCNBillboardConstraint()]
        memoryCardNode = node
        if isRestoringWorldMap {
            DispatchQueue.main.async {
                self.showStatus("Saved memory found. You can move its pin or take a photo.")
            }
        }
        return node
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard !explicitStatus, placedAnchorIdentifier == nil else { return }
        let message: String
        switch frame.camera.trackingState {
        case .normal:
            message = "Room tracked. Tap a surface to place your memory."
        case .limited(.initializing):
            message = "Move your iPhone slowly to scan the room."
        case .limited(.relocalizing):
            message = "Looking for the saved room. Scan the area slowly."
        case .limited(.excessiveMotion):
            message = "Move more slowly while the room is being scanned."
        case .limited:
            message = "Room tracking is limited. Move the camera to scan more."
        case .notAvailable:
            message = "Room tracking is unavailable. Try moving to a brighter area."
        }
        if status != message {
            status = message
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.showStatus("AR couldn’t start: \(error.localizedDescription)")
        }
    }

    func sessionWasInterrupted(_ session: ARSession) {
        DispatchQueue.main.async {
            self.showStatus("AR was interrupted. Return to the app to continue.")
        }
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        DispatchQueue.main.async {
            self.explicitStatus = false
            self.status = "Room tracking resumed. Tap a surface to place your memory."
        }
    }

    private func makeCardImage() -> UIImage {
        let size = CGSize(width: 720, height: 920)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))

            let margin: CGFloat = 40
            var textTop = margin
            if let photoData, let photo = UIImage(data: photoData) {
                let bounds = CGRect(
                    x: margin,
                    y: margin,
                    width: size.width - margin * 2,
                    height: 430
                )
                let scale = min(
                    bounds.width / photo.size.width,
                    bounds.height / photo.size.height
                )
                let photoSize = CGSize(
                    width: photo.size.width * scale,
                    height: photo.size.height * scale
                )
                photo.draw(
                    in: CGRect(
                        x: bounds.midX - photoSize.width / 2,
                        y: bounds.midY - photoSize.height / 2,
                        width: photoSize.width,
                        height: photoSize.height
                    )
                )
                textTop = bounds.maxY + 28
            }

            let heading = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let headingAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 44, weight: .bold),
                .foregroundColor: UIColor(red: 0.20, green: 0.31, blue: 0.28, alpha: 1)
            ]
            (heading.isEmpty ? "A little memory" : heading).draw(
                in: CGRect(
                    x: margin,
                    y: textTop,
                    width: size.width - margin * 2,
                    height: 120
                ),
                withAttributes: headingAttributes
            )

            let paragraph = NSMutableParagraphStyle()
            paragraph.lineBreakMode = .byTruncatingTail
            let bodyAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 30),
                .foregroundColor: UIColor.darkGray,
                .paragraphStyle: paragraph
            ]
            text.trimmingCharacters(in: .whitespacesAndNewlines).draw(
                in: CGRect(
                    x: margin,
                    y: textTop + 130,
                    width: size.width - margin * 2,
                    height: size.height - textTop - 170
                ),
                withAttributes: bodyAttributes
            )
        }
    }
}

private enum ARMemorySessionError: LocalizedError {
    case invalidSavedMap
    case missingSavedPin
    case noPinToSave
    case mapUnavailable
    case pinNotInSavedMap

    var errorDescription: String? {
        switch self {
        case .invalidSavedMap:
            return "The saved room map is invalid. Place the memory again."
        case .missingSavedPin:
            return "The saved pin is missing from this room map. Place the memory again."
        case .noPinToSave:
            return "Tap a surface to place the memory before saving."
        case .mapUnavailable:
            return "AR couldn’t save the room yet. Scan the room and try again."
        case .pinNotInSavedMap:
            return "The pin isn’t in the room map yet. Wait a moment and try again."
        }
    }
}
