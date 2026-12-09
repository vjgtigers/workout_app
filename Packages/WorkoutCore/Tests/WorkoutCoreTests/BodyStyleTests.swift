import XCTest
@testable import WorkoutCore

final class BodyStyleTests: XCTestCase {
    func testAppearanceFollowsHighlightAndSelection() {
        let resting = BodyStyle()
        XCTAssertEqual(resting.appearance(of: .biceps), .resting)

        let style = BodyStyle(highlight: [.biceps: MuscleLoad.primary, .triceps: MuscleLoad.secondary], selected: .triceps)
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

    func testLegendListsOnlyColorsThatAreDrawn() {
        XCTAssertEqual(BodyStyle().legend, [], "nothing highlighted, so there is nothing to explain")

        let both = BodyStyle(highlight: [.biceps: MuscleLoad.primary, .brachialis: MuscleLoad.secondary])
        XCTAssertEqual(both.legend.map(\.label), ["Main muscle", "Supporting", "Not used"])
        XCTAssertEqual(both.legend.first?.appearance, .worked(MuscleLoad.primary))

        let mainOnly = BodyStyle(highlight: [.biceps: MuscleLoad.primary])
        XCTAssertEqual(mainOnly.legend.map(\.label), ["Main muscle", "Not used"])

        // The tapped muscle turns teal, so its own color is no longer on the body.
        let tapped = BodyStyle(highlight: [.biceps: MuscleLoad.primary, .brachialis: MuscleLoad.secondary], selected: .biceps)
        XCTAssertEqual(tapped.legend.map(\.label), ["Supporting", "Not used", "Selected"])
    }

    func testLegendWordsFollowWhatTheColorsMean() {
        let sets: [Muscle: Double] = [.quadriceps: 1, .gastrocnemius: 0.4]
        XCTAssertEqual(BodyStyle(highlight: sets, meaning: .weeklySets).legend.map(\.label),
                       ["Most sets", "Fewer sets", "None"])

        let picked = BodyStyle(highlight: [.lats: MuscleLoad.primary], selected: .lats, meaning: .choice)
        XCTAssertEqual(picked.legend.map(\.label), ["Other muscles", "Selected"])
    }

    func testMainAndSupportingColorsAreFarApart() {
        // The two roles are what the colors tell apart, so they must not sit close on the scale.
        XCTAssertGreaterThanOrEqual(MuscleLoad.primary - MuscleLoad.secondary, 0.5)
        XCTAssertEqual(MuscleLoad.roleName(of: MuscleLoad.primary), "Main muscle")
        XCTAssertEqual(MuscleLoad.roleName(of: MuscleLoad.secondary), "Supporting muscle")
        XCTAssertNil(MuscleLoad.roleName(of: nil))
        XCTAssertNil(MuscleLoad.roleName(of: 0))
    }
}
