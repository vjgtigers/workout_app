import SceneKit
import SwiftUI
import WorkoutCore

// Everything that depends on SceneKit lives in this file and BodyModel.swift, so the renderer
// can be replaced (for example with RealityKit) without touching the screens.

/// A side to look from. Raising `revision` turns back to it after the user has rotated the body.
struct BodyViewpoint: Equatable {
    enum Side: String, CaseIterable, Identifiable {
        case front = "Front"
        case side = "Side"
        case back = "Back"

        var id: String { rawValue }

        var angle: Float {
            switch self {
            case .front: return 0
            case .side: return -Float.pi / 2
            case .back: return .pi
            }
        }
    }

    var side = Side.front
    var revision = 0
}

enum BodyColors {
    static let unused = UIColor(white: 0.52, alpha: 1)
    /// With nothing highlighted the body is plain grey, the same as the muscles that are not worked,
    /// so picking a muscle only lights that one up instead of changing the color of everything else.
    static let resting = unused
    static let selected = UIColor.systemTeal
    static let skin = UIColor(red: 0.80, green: 0.68, blue: 0.60, alpha: 1)

    /// Yellow for little, through orange, to red for the most. A supporting muscle (0.3) lands on
    /// amber and a main muscle (1) on red, which are easy to tell apart.
    private static let heat: [(red: CGFloat, green: CGFloat, blue: CGFloat)] = [
        (1.00, 0.90, 0.30), (0.98, 0.52, 0.14), (0.80, 0.10, 0.12),
    ]

    static func worked(_ load: Double) -> UIColor {
        let position = CGFloat(min(max(load, 0), 1)) * CGFloat(heat.count - 1)
        let lower = min(Int(position), heat.count - 2)
        let blend = position - CGFloat(lower)
        let from = heat[lower], to = heat[lower + 1]
        return UIColor(
            red: from.red + (to.red - from.red) * blend,
            green: from.green + (to.green - from.green) * blend,
            blue: from.blue + (to.blue - from.blue) * blend,
            alpha: 1
        )
    }

    static func color(for appearance: BodyStyle.Appearance) -> UIColor {
        switch appearance {
        case .selected: return selected
        case .worked(let load): return worked(load)
        case .resting: return resting
        case .unused: return unused
        }
    }
}

struct BodySceneView: UIViewRepresentable {
    let parts: [BodyModel.Part]
    let style: BodyStyle
    let viewpoint: BodyViewpoint
    let onTap: (Muscle?) -> Void

    func makeCoordinator() -> BodyScene {
        BodyScene(parts: parts)
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = context.coordinator.scene
        view.pointOfView = context.coordinator.camera
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        context.coordinator.addGestures(to: view)
        view.isAccessibilityElement = true
        view.accessibilityLabel = "3D body. Muscle names are listed on screen."
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.onTap = onTap
        context.coordinator.apply(style)
        context.coordinator.turn(to: viewpoint)
    }
}

/// Owns the SceneKit objects and handles rotate, move, zoom and tap.
@MainActor
final class BodyScene: NSObject {
    private static let centerHeight: Float = 0.83
    private static let fullScale = 0.9
    private static let skinOpacity: CGFloat = 0.16

    let scene = SCNScene()
    let camera = SCNNode()
    var onTap: (Muscle?) -> Void = { _ in }

    private let body = SCNNode()
    private var muscleNodes: [(node: SCNNode, muscle: Muscle)] = []
    private var skinNode: SCNNode?
    private var style = BodyStyle()
    private var viewpoint = BodyViewpoint()

    init(parts: [BodyModel.Part]) {
        super.init()
        scene.rootNode.addChildNode(body)
        for part in parts {
            // A copy shares the vertex data but lets each view color it separately.
            let geometry = part.geometry.copy() as! SCNGeometry
            geometry.materials = [Self.material(isDoubleSided: part.muscle != nil)]
            let node = SCNNode(geometry: geometry)
            body.addChildNode(node)
            if let muscle = part.muscle {
                node.name = muscle.rawValue
                muscleNodes.append((node, muscle))
            } else {
                skinNode = node
                Self.paint(node, BodyColors.skin, opacity: Self.skinOpacity, order: 20)
            }
        }
        setUpCameraAndLights()
        apply(style)
    }

    private static func material(isDoubleSided: Bool) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .lambert
        material.isDoubleSided = isDoubleSided
        return material
    }

    /// See-through parts are drawn last and do not hide what is behind them.
    private static func paint(_ node: SCNNode, _ color: UIColor, opacity: CGFloat, order: Int) {
        guard let material = node.geometry?.firstMaterial else { return }
        material.diffuse.contents = color
        material.transparency = opacity
        material.writesToDepthBuffer = opacity >= 1
        node.renderingOrder = order
    }

    private func setUpCameraAndLights() {
        let lens = SCNCamera()
        lens.usesOrthographicProjection = true
        lens.orthographicScale = Self.fullScale
        lens.zNear = 0.01
        lens.zFar = 20
        camera.camera = lens
        camera.position = SCNVector3(0, Self.centerHeight, 4)
        scene.rootNode.addChildNode(camera)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 350
        scene.rootNode.addChildNode(ambient)

        // Attached to the camera so the side facing the viewer is always lit.
        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 750
        key.eulerAngles = SCNVector3(-0.4, 0.3, 0)
        camera.addChildNode(key)
    }

    func apply(_ newStyle: BodyStyle) {
        style = newStyle
        for (node, muscle) in muscleNodes {
            let opacity = style.opacity(of: muscle)
            Self.paint(node, BodyColors.color(for: style.appearance(of: muscle)),
                       opacity: CGFloat(opacity), order: opacity >= 1 ? 0 : 10)
        }
        skinNode?.isHidden = !style.showsSkin
    }

    func turn(to newViewpoint: BodyViewpoint) {
        guard newViewpoint != viewpoint else { return }
        viewpoint = newViewpoint
        reset()
    }

    // MARK: - Gestures

    func addGestures(to view: SCNView) {
        let oneFinger = UIPanGestureRecognizer(target: self, action: #selector(rotate(_:)))
        oneFinger.maximumNumberOfTouches = 1
        let twoFingers = UIPanGestureRecognizer(target: self, action: #selector(move(_:)))
        twoFingers.minimumNumberOfTouches = 2
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(zoom(_:)))
        let singleTap = UITapGestureRecognizer(target: self, action: #selector(tap(_:)))
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(reset))
        doubleTap.numberOfTapsRequired = 2
        singleTap.require(toFail: doubleTap)
        for gesture in [oneFinger, twoFingers, pinch, singleTap, doubleTap] as [UIGestureRecognizer] {
            view.addGestureRecognizer(gesture)
        }
    }

    /// One finger: sideways turns the body, up and down slides along it.
    @objc private func rotate(_ gesture: UIPanGestureRecognizer) {
        guard let view = gesture.view else { return }
        let change = gesture.translation(in: view)
        gesture.setTranslation(.zero, in: view)
        body.eulerAngles.y += Float(change.x) * 0.01
        moveCamera(right: 0, up: Float(change.y) * metersPerPoint(in: view))
    }

    @objc private func move(_ gesture: UIPanGestureRecognizer) {
        guard let view = gesture.view else { return }
        let change = gesture.translation(in: view)
        gesture.setTranslation(.zero, in: view)
        let scale = metersPerPoint(in: view)
        moveCamera(right: -Float(change.x) * scale, up: Float(change.y) * scale)
    }

    @objc private func zoom(_ gesture: UIPinchGestureRecognizer) {
        guard let lens = camera.camera else { return }
        lens.orthographicScale = min(max(lens.orthographicScale / Double(gesture.scale), 0.12), 1.2)
        gesture.scale = 1
    }

    @objc private func reset() {
        body.eulerAngles.y = viewpoint.side.angle
        camera.position = SCNVector3(0, Self.centerHeight, 4)
        camera.camera?.orthographicScale = Self.fullScale
    }

    @objc private func tap(_ gesture: UITapGestureRecognizer) {
        guard let view = gesture.view as? SCNView else { return }
        let options: [SCNHitTestOption: Any] = [.searchMode: SCNHitTestSearchMode.all.rawValue]
        let hits = view.hitTest(gesture.location(in: view), options: options)
            .compactMap { $0.node.name.flatMap(Muscle.init(rawValue:)) }
        onTap(style.tapped(hits))
    }

    private func metersPerPoint(in view: UIView) -> Float {
        guard let lens = camera.camera, view.bounds.height > 0 else { return 0 }
        return Float(lens.orthographicScale * 2 / Double(view.bounds.height))
    }

    private func moveCamera(right: Float, up: Float) {
        camera.position.x = min(max(camera.position.x + right, -0.6), 0.6)
        camera.position.y = min(max(camera.position.y + up, 0), 1.75)
    }
}
