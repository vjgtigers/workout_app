import Foundation

public enum BodyMeshError: Error, Equatable {
    case notABodyMesh
    case unsupportedVersion(UInt32)
    case truncated
    case indexOutOfRange(String)
}

/// The 3D body written by `tools/build_body_model.py`.
public struct BodyMesh: Sendable {
    public enum Side: String, Decodable, Sendable {
        case left, right, center
    }

    public struct Part: Identifiable, Sendable {
        /// A `Muscle` raw value, or "skin".
        public let name: String
        public let side: Side
        /// Meters; y is up, the body faces +z and its own left is +x.
        public let positions: [SIMD3<Float>]
        public let normals: [SIMD3<Float>]
        public let indices: [UInt16]

        public var muscle: Muscle? { Muscle(rawValue: name) }
        public var id: String { "\(name)-\(side.rawValue)" }
    }

    public let attribution: String
    public let parts: [Part]

    private struct Header: Decodable {
        struct Entry: Decodable {
            let id: String
            let side: Side
            let vertexCount: Int
            let indexCount: Int
        }

        let metersPerUnit: Float
        let attribution: String
        let parts: [Entry]
    }

    /// Layout: "BMSH", u32 version, u32 header length, JSON header, then for each part its
    /// int16 xyz positions followed by its u16 indices. All values are little endian.
    public init(data: Data) throws {
        let bytes = [UInt8](data)
        guard bytes.count >= 12, Array(bytes[0..<4]) == Array("BMSH".utf8) else {
            throw BodyMeshError.notABodyMesh
        }
        func unsigned32(at offset: Int) -> UInt32 {
            (0..<4).reduce(0) { $0 | UInt32(bytes[offset + $1]) << (8 * $1) }
        }
        let version = unsigned32(at: 4)
        guard version == 1 else { throw BodyMeshError.unsupportedVersion(version) }

        var cursor = 12 + Int(unsigned32(at: 8))
        guard cursor <= bytes.count else { throw BodyMeshError.truncated }
        let header = try JSONDecoder().decode(Header.self, from: Data(bytes[12..<cursor]))
        attribution = header.attribution

        var parts: [Part] = []
        for entry in header.parts {
            let positionBytes = entry.vertexCount * 6
            let indexBytes = entry.indexCount * 2
            guard entry.vertexCount >= 0, entry.indexCount >= 0, entry.indexCount % 3 == 0,
                  cursor + positionBytes + indexBytes <= bytes.count
            else { throw BodyMeshError.truncated }

            func unsigned16(at offset: Int) -> UInt16 {
                UInt16(bytes[offset]) | UInt16(bytes[offset + 1]) << 8
            }
            let positions = (0..<entry.vertexCount).map { vertex -> SIMD3<Float> in
                let start = cursor + vertex * 6
                let x = Int16(bitPattern: unsigned16(at: start))
                let y = Int16(bitPattern: unsigned16(at: start + 2))
                let z = Int16(bitPattern: unsigned16(at: start + 4))
                return SIMD3(Float(x), Float(y), Float(z)) * header.metersPerUnit
            }
            cursor += positionBytes
            let indices = (0..<entry.indexCount).map { unsigned16(at: cursor + $0 * 2) }
            cursor += indexBytes

            guard indices.allSatisfy({ Int($0) < positions.count }) else {
                throw BodyMeshError.indexOutOfRange(entry.id)
            }
            parts.append(Part(
                name: entry.id, side: entry.side, positions: positions,
                normals: BodyMesh.vertexNormals(positions: positions, indices: indices), indices: indices
            ))
        }
        self.parts = parts
    }

    /// Area-weighted smooth normals.
    static func vertexNormals(positions: [SIMD3<Float>], indices: [UInt16]) -> [SIMD3<Float>] {
        var normals = [SIMD3<Float>](repeating: .zero, count: positions.count)
        for triangle in stride(from: 0, to: indices.count - 2, by: 3) {
            let a = Int(indices[triangle]), b = Int(indices[triangle + 1]), c = Int(indices[triangle + 2])
            let first = positions[b] - positions[a]
            let second = positions[c] - positions[a]
            let face = SIMD3<Float>(
                first.y * second.z - first.z * second.y,
                first.z * second.x - first.x * second.z,
                first.x * second.y - first.y * second.x
            )
            normals[a] += face
            normals[b] += face
            normals[c] += face
        }
        return normals.map { normal in
            let length = (normal * normal).sum().squareRoot()
            return length > 0 ? normal / length : SIMD3(0, 1, 0)
        }
    }
}
