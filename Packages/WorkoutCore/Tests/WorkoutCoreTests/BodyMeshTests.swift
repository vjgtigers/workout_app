import XCTest
@testable import WorkoutCore

final class BodyMeshTests: XCTestCase {
    /// One triangle in the xy plane, with 0.001 m units.
    private func sample(indices: [UInt16] = [0, 1, 2], version: UInt32 = 1) -> Data {
        let header = Data("""
        {"metersPerUnit": 0.001, "attribution": "test", "parts": [
          {"id": "biceps", "side": "left", "vertexCount": 3, "indexCount": 3}]}
        """.utf8)
        var data = Data("BMSH".utf8)
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        append(version)
        append(UInt32(header.count))
        data.append(header)
        for value: Int16 in [0, 0, 0, 1000, 0, 0, 0, 1000, -500] {
            append(value)
        }
        indices.forEach { append($0) }
        return data
    }

    func testReadsPositionsAndComputesNormals() throws {
        let mesh = try BodyMesh(data: sample())
        let part = try XCTUnwrap(mesh.parts.first)

        XCTAssertEqual(part.muscle, .biceps)
        XCTAssertEqual(part.side, .left)
        XCTAssertEqual(part.positions[1].x, 1, accuracy: 0.0001)
        XCTAssertEqual(part.positions[2].z, -0.5, accuracy: 0.0001)
        let normal = part.normals[0]
        XCTAssertEqual((normal * normal).sum(), 1, accuracy: 0.0001)
        XCTAssertGreaterThan(normal.z, 0)
    }

    func testRejectsDamagedFiles() {
        func assertThrows(_ data: Data, _ expected: BodyMeshError) {
            XCTAssertThrowsError(try BodyMesh(data: data)) {
                XCTAssertEqual($0 as? BodyMeshError, expected)
            }
        }
        assertThrows(Data("nope".utf8), .notABodyMesh)
        assertThrows(sample(version: 9), .unsupportedVersion(9))
        assertThrows(sample().dropLast(4), .truncated)
        assertThrows(sample(indices: [0, 1, 7]), .indexOutOfRange("biceps"))
    }

    /// Checks the generated model that ships with the app.
    func testShippedModelCoversEveryMuscle() throws {
        let url = repositoryRoot.appendingPathComponent("WorkoutApp/Resources/body.bodymesh")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: url.path), "model not generated yet")

        let mesh = try BodyMesh(data: Data(contentsOf: url))

        XCTAssertEqual(Set(mesh.parts.compactMap(\.muscle)), Set(Muscle.allCases))
        XCTAssertTrue(mesh.parts.contains { $0.name == "skin" })
        XCTAssertFalse(mesh.attribution.isEmpty)
        for part in mesh.parts {
            XCTAssertFalse(part.indices.isEmpty, part.id)
        }
        // A standing adult, centered, with its own left on +x.
        let all = mesh.parts.filter { $0.muscle != nil }.flatMap(\.positions)
        let height = all.map(\.y).max()! - all.map(\.y).min()!
        XCTAssertTrue((1.4...2.0).contains(height), "height \(height)")
        for part in mesh.parts where part.muscle != nil && part.side != .center {
            let meanX = part.positions.reduce(Float(0)) { $0 + $1.x } / Float(part.positions.count)
            XCTAssertEqual(meanX > 0, part.side == .left, part.id)
        }
        func meanHeight(_ muscle: Muscle) -> Float {
            let points = mesh.parts.filter { $0.muscle == muscle }.flatMap(\.positions)
            return points.reduce(0) { $0 + $1.y } / Float(points.count)
        }
        func meanDepth(_ muscle: Muscle) -> Float {
            let points = mesh.parts.filter { $0.muscle == muscle }.flatMap(\.positions)
            return points.reduce(0) { $0 + $1.z } / Float(points.count)
        }
        XCTAssertGreaterThan(meanHeight(.sternocleidomastoid), meanHeight(.rectusAbdominis))
        XCTAssertGreaterThan(meanHeight(.rectusAbdominis), meanHeight(.soleus))
        XCTAssertGreaterThan(meanDepth(.rectusAbdominis), meanDepth(.spinalErectors), "front is +z")
    }

    /// A triangle that faces against its own corners' smooth normals is lit from the wrong side and
    /// draws as a dark speck, so the shipped muscles must have none (`tools/repair_body_model.py`).
    func testShippedMusclesHaveNoInsideOutTriangles() throws {
        let mesh = try shippedMesh()

        for part in mesh.parts where part.muscle != nil {
            XCTAssertEqual(insideOutTriangleCount(in: part), 0, "\(part.id) has inside-out triangles")
        }
    }

    /// The skin is drawn see-through, so loose fins and inside-out triangles on it show as specks.
    /// It should be one closed surface with none of either.
    func testShippedSkinIsOneCleanSurface() throws {
        let mesh = try shippedMesh()
        let skin = try XCTUnwrap(mesh.parts.first { $0.name == "skin" })

        XCTAssertEqual(insideOutTriangleCount(in: skin), 0, "skin has inside-out triangles")
        XCTAssertEqual(surfacePieceCount(of: skin.indices), 1, "skin has loose pieces")
    }

    private func shippedMesh() throws -> BodyMesh {
        let url = repositoryRoot.appendingPathComponent("WorkoutApp/Resources/body.bodymesh")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: url.path), "model not generated yet")
        return try BodyMesh(data: Data(contentsOf: url))
    }

    private func insideOutTriangleCount(in part: BodyMesh.Part) -> Int {
        var insideOut = 0
        for start in stride(from: 0, to: part.indices.count, by: 3) {
            let corners = (0..<3).map { Int(part.indices[start + $0]) }
            let first = part.positions[corners[1]] - part.positions[corners[0]]
            let second = part.positions[corners[2]] - part.positions[corners[0]]
            let face = SIMD3<Float>(
                first.y * second.z - first.z * second.y,
                first.z * second.x - first.x * second.z,
                first.x * second.y - first.y * second.x
            )
            let length = (face * face).sum().squareRoot()
            let smooth = corners.reduce(SIMD3<Float>.zero) { $0 + part.normals[$1] }
            // A little slack for rounding in 32-bit floats.
            if length > 0, (face * smooth).sum() / length < -0.001 { insideOut += 1 }
        }
        return insideOut
    }

    /// How many groups of triangles there are, where triangles join through an edge that exactly two
    /// triangles share. A fin on an edge three triangles share is a group of its own.
    private func surfacePieceCount(of indices: [UInt16]) -> Int {
        let triangleCount = indices.count / 3
        var owners: [UInt32: [Int]] = [:]
        for triangle in 0..<triangleCount {
            for corner in 0..<3 {
                let from = indices[triangle * 3 + corner]
                let to = indices[triangle * 3 + (corner + 1) % 3]
                owners[UInt32(min(from, to)) << 16 | UInt32(max(from, to)), default: []].append(triangle)
            }
        }
        var parent = Array(0..<triangleCount)
        func root(_ triangle: Int) -> Int {
            var current = triangle
            while parent[current] != current {
                parent[current] = parent[parent[current]]
                current = parent[current]
            }
            return current
        }
        for pair in owners.values where pair.count == 2 {
            parent[root(pair[0])] = root(pair[1])
        }
        return Set((0..<triangleCount).map(root)).count
    }
}
