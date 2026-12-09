import Foundation
import Observation
import SceneKit
import WorkoutCore

/// The bundled body mesh, read once and shared by every 3D view.
@MainActor
@Observable
final class BodyModel {
    struct Part {
        /// Nil for the skin.
        let muscle: Muscle?
        let geometry: SCNGeometry
    }

    static let shared = BodyModel()

    private(set) var parts: [Part]?
    private(set) var failure: String?
    @ObservationIgnored private var isLoading = false

    func load() async {
        guard parts == nil, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        guard let url = Bundle.main.url(forResource: "body", withExtension: "bodymesh") else {
            failure = "body.bodymesh is not included in the app bundle."
            return
        }
        do {
            // Parsing takes a moment, so it runs off the main thread.
            let mesh = try await Task.detached(priority: .userInitiated) {
                try BodyMesh(data: Data(contentsOf: url))
            }.value
            parts = mesh.parts.map { Part(muscle: $0.muscle, geometry: Self.geometry(for: $0)) }
        } catch {
            failure = "The body model could not be read: \(error.localizedDescription)"
        }
    }

    private static func geometry(for part: BodyMesh.Part) -> SCNGeometry {
        SCNGeometry(
            sources: [
                SCNGeometrySource(vertices: part.positions.map { SCNVector3($0.x, $0.y, $0.z) }),
                SCNGeometrySource(normals: part.normals.map { SCNVector3($0.x, $0.y, $0.z) })
            ],
            elements: [SCNGeometryElement(indices: part.indices, primitiveType: .triangles)]
        )
    }
}
