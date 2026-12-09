import XCTest
@testable import WorkoutCore

final class BodyStyleTests: XCTestCase {
    func testAppearanceFollowsHighlightAndSelection() {
        let resting = BodyStyle()
        XCTAssertEqual(resting.appearance(of: .biceps), .resting)

        let style = BodyStyle(highlight: [.biceps: 1, .triceps: 0.45], selected: .triceps)
        XCTAssertEqual(style.appearance(of: .biceps), .worked(1))
        XCTAssertEqual(style.appearance(of: .triceps), .selected)
        XCTAssertEqual(style.appearance(of: .soleus), .unused)
    }

    func testSeeThroughFadesOnlyMusclesNotInUse() {
        var style = BodyStyle(highlight: [.rhomboids: 1])
        XCTAssertEqual(style.opacity(of: .lats), 1)

        style.isSeeThrough = true
        XCTAssertEqual(style.opacity(of: .lats), BodyStyle.fadedOpacity)
        XCTAssertEqual(style.opacity(of: .rhomboids), 1)
        // The rhomboids sit under the traps, so a tap should pick them over the faded cover.
        XCTAssertEqual(style.tapped([.middleTraps, .rhomboids]), .rhomboids)
        XCTAssertEqual(style.tapped([.middleTraps]), .middleTraps)
        XCTAssertNil(style.tapped([]))
    }

    func testDeepMainMusclesAskForSeeThrough() {
        XCTAssertTrue(BodyStyle.prefersSeeThrough([.brachialis: MuscleLoad.primary]))
        XCTAssertFalse(BodyStyle.prefersSeeThrough([.brachialis: MuscleLoad.secondary, .biceps: 1]))
        XCTAssertFalse(BodyStyle.prefersSeeThrough([:]))
    }
}
