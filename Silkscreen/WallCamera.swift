import ARKit
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Keep the camera weak so closing AR always releases the session. The rendered snapshot
/// includes the live camera feed and the 3D print, while controls remain outside ARView.
@Observable @MainActor final class WallCapture {
    @ObservationIgnored weak var view: ARView?
    var placed = false
    var renderedFinish: WallFinish?

    func takePhoto(_ completion: @escaping @MainActor (UIImage?) -> Void) {
        guard let view, placed, view.session.currentFrame != nil else {
            completion(nil)
            return
        }
        view.snapshot(saveToHDR: false) { image in
            Task { @MainActor in completion(image) }
        }
    }
}

/// The anchor owns a single, level local coordinate system. Positive Z faces the viewer.
/// Reframing replaces only the artwork and side geometry, preserving the wall position.
struct WallCamera: UIViewRepresentable {
    let mounted: WallMount
    @Binding var height: CGFloat
    @Binding var instruction: String
    let capture: WallCapture
    let failed: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> ARView {
        let camera = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        let delegate = context.coordinator
        delegate.camera = camera
        capture.view = camera
        camera.session.delegate = delegate
        camera.addGestureRecognizer(
            UITapGestureRecognizer(target: delegate, action: #selector(Coordinator.tap(_:))))
        camera.addGestureRecognizer(
            UIPinchGestureRecognizer(target: delegate, action: #selector(Coordinator.pinch(_:))))
        camera.isAccessibilityElement = true
        camera.accessibilityLabel = "Wall in augmented reality"
        camera.accessibilityCustomActions = [
            UIAccessibilityCustomAction(
                name: "Hang in the center", target: delegate, selector: #selector(Coordinator.center))
        ]
        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.vertical]
        configuration.environmentTexturing = .automatic
        camera.session.run(configuration)
        return camera
    }

    func updateUIView(_ view: ARView, context: Context) {
        context.coordinator.update(self)
    }

    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) {
        coordinator.renderTask?.cancel()
        view.session.delegate = nil
        view.session.pause()
        view.scene.anchors.removeAll()
        coordinator.camera = nil
        coordinator.owner.capture.view = nil
    }

    @MainActor final class Coordinator: NSObject, ARSessionDelegate {
        weak var camera: ARView?
        var owner: WallCamera
        private var anchor: AnchorEntity?
        private let artwork = Entity()
        private var current: WallFinish?
        private var scaleStart: CGFloat = 0
        var renderTask: Task<Void, Never>?

        init(_ owner: WallCamera) {
            self.owner = owner
            super.init()
        }

        func update(_ value: WallCamera) {
            owner = value
            artwork.scale = SIMD3(repeating: Float(value.height / 100))
            let style = value.mounted.finish
            guard current != style else { return }
            current = style
            renderTask?.cancel()
            renderTask = Task { [weak self] in
                do {
                    let texture = try await TextureResource(
                        image: value.mounted.texture, options: .init(semantic: .color))
                    guard let self, !Task.isCancelled else { return }
                    var face = UnlitMaterial()
                    face.color = .init(tint: .white, texture: .init(texture))
                    let width = Float(style.width)
                    let height = Float(style.height)
                    let depth = Float(style.depth)
                    let side = SimpleMaterial(
                        color: UIColor(cgColor: style.frame.tone), roughness: 0.78, isMetallic: false)
                    let box = ModelEntity(mesh: .generateBox(size: [width, height, depth]), materials: [side])
                    box.position.z = depth / 2 + 0.001
                    let sheet = ModelEntity(mesh: .generatePlane(width: width, height: height), materials: [face])
                    sheet.position.z = depth + 0.0018
                    self.artwork.children.removeAll()
                    self.artwork.addChild(box)
                    self.artwork.addChild(sheet)
                    self.owner.capture.renderedFinish = style
                } catch {
                    guard !Task.isCancelled else { return }
                    self?.owner.failed(
                        "Couldn’t prepare the artwork for AR. You can still frame it on the studio wall.")
                }
            }
        }

        @objc func pinch(_ gesture: UIPinchGestureRecognizer) {
            if gesture.state == .began { scaleStart = owner.height }
            owner.height = min(90, max(20, (scaleStart * gesture.scale).rounded()))
        }

        @objc func tap(_ gesture: UITapGestureRecognizer) {
            place(at: gesture.location(in: camera))
        }

        @objc func center() -> Bool {
            guard let camera else { return false }
            place(at: CGPoint(x: camera.bounds.midX, y: camera.bounds.midY))
            return true
        }

        private func place(at point: CGPoint) {
            guard let camera else { return }
            guard
                let hit = camera.raycast(from: point, allowing: .existingPlaneGeometry, alignment: .vertical)
                    .first,
                let plane = hit.anchor as? ARPlaneAnchor
            else {
                owner.instruction = "No wall here yet. Scan a textured part of the wall, then tap again."
                UIAccessibility.post(notification: .announcement, argument: owner.instruction)
                return
            }
            let center = hit.worldTransform.columns.3
            let normal = plane.transform.columns.1
            var facing = simd_normalize(SIMD3<Float>(normal.x, 0, normal.z))
            let position = SIMD3<Float>(center.x, center.y, center.z)
            if simd_dot(facing, camera.cameraTransform.translation - position) < 0 { facing = -facing }
            let up = SIMD3<Float>(0, 1, 0)
            let right = simd_cross(up, facing)
            let transform = simd_float4x4(
                columns: (SIMD4(right, 0), SIMD4(up, 0), SIMD4(facing, 0), SIMD4(position, 1)))
            if let anchor { camera.scene.removeAnchor(anchor) }
            let newAnchor = AnchorEntity(world: transform)
            newAnchor.addChild(artwork)
            camera.scene.addAnchor(newAnchor)
            anchor = newAnchor
            owner.capture.placed = true
            owner.instruction = "Pinch to resize. Tap another spot to move the print."
            UIAccessibility.post(notification: .announcement, argument: "Print placed. \(owner.instruction)")
        }

        nonisolated func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
            guard anchors.contains(where: { ($0 as? ARPlaneAnchor)?.alignment == .vertical }) else { return }
            Task { @MainActor [weak self] in
                guard let self, self.camera != nil, self.anchor == nil else { return }
                self.owner.instruction = "Wall detected. Tap where you want the center of the print."
                UIAccessibility.post(notification: .announcement, argument: self.owner.instruction)
            }
        }

        nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
            Task { @MainActor [weak self] in
                guard let self, self.camera != nil else { return }
                self.owner.failed(
                    "AR couldn’t track this wall. Try again in even lighting, or use the studio wall.")
            }
        }

        nonisolated func sessionInterruptionEnded(_ session: ARSession) {
            Task { @MainActor [weak self] in
                guard let self, let camera = self.camera else { return }
                if let anchor = self.anchor { camera.scene.removeAnchor(anchor) }
                self.anchor = nil
                self.owner.capture.placed = false
                self.owner.instruction = "Tracking resumed. Scan the wall and tap to hang the print again."
            }
        }
    }
}
