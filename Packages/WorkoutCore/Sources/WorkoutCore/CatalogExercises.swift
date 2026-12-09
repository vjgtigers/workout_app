import Foundation

extension Catalog {
    public static let exercises: [Exercise] = forearmExercises + pushExercises + pullExercises + legAndCoreExercises

    private static let forearmExercises: [Exercise] = [
        Exercise(
            id: "reverse-ez-bar-curl", name: "Reverse EZ-Bar Curl",
            cue: "Grip the outer angled camber of an EZ-bar overhand to minimize wrist torque. Keep elbows pinned, lock wrists flat, curl to shoulder height, and lower over three seconds.",
            steps: [
                "Stand upright, core braced, holding the outer angled camber with a shoulder-width palms-down grip.",
                "Pin your elbows at your sides and lock your wrists straight.",
                "Curl the bar smoothly toward shoulder height without swinging, squeezing the forearms at the top.",
                "Lower through a controlled three-second eccentric to near full extension."
            ],
            guideURL: "https://www.jefit.com/exercises/1074/ez-bar-curl-reverse-grip", incrementHint: "+2.5–5 lb",
            primaryMuscles: [.brachioradialis, .wristExtensors], secondaryMuscles: [.brachialis, .biceps]
        ),
        Exercise(
            id: "seated-barbell-wrist-curl", name: "Seated Barbell Wrist Curl",
            cue: "Rest your forearms flat on your thighs or a bench with wrists just past the edge. Let the bar roll to your fingertips, then close the fingers and flex to a peak contraction.",
            steps: [
                "Sit on the edge of a bench holding a barbell with a shoulder-width palms-up grip.",
                "Brace your forearms across your thighs or the bench so your wrists hang just past the edge.",
                "Lower into full wrist extension under control, letting the bar roll toward your fingertips.",
                "Close your fingers and flex only your wrists upward without lifting your forearms."
            ],
            guideURL: "https://www.jefit.com/exercises/119/barbell-wrist-curl-palms-up", incrementHint: "+2.5–5 lb",
            primaryMuscles: [.wristFlexors, .fingerFlexors]
        ),
        Exercise(
            id: "dumbbell-forearm-rotation", name: "Dumbbell Forearm Rotation", isPerSide: true,
            cue: "Pin your elbows to your ribs at 90 degrees with light dumbbells. Grip one end of the handle for more leverage. Rotate slowly from palms up to palms down without shrugging.",
            steps: [
                "Hold a light dumbbell with the elbow at 90 degrees by your ribs or the forearm braced on your thigh.",
                "Start neutral, rotate slowly inward until the palm faces down, and pause briefly.",
                "Reverse under control until the palm faces up without flaring your elbow.",
                "Complete all reps on one arm before switching, or work both with elbows pinned."
            ],
            guideURL: "https://www.motra.com/exercises/dumbbellForearmRotation", incrementHint: "+2.5 lb",
            primaryMuscles: [.pronators, .supinator], secondaryMuscles: [.biceps, .brachioradialis]
        ),
        Exercise(
            id: "dumbbell-hammer-curl", name: "Dumbbell Hammer Curl",
            cue: "Keep a strict palms-facing grip. Pull straight up without twisting at the top, pause at peak flexion, and lower over two to three seconds.",
            steps: [
                "Stand tall holding dumbbells at your sides with palms facing your torso.",
                "Keep your elbows fixed and curl without twisting your wrists or swinging.",
                "Pause briefly at the top with palms still facing inward.",
                "Lower slowly over two to three seconds."
            ],
            guideURL: "https://www.hevyapp.com/exercises/how-to-hammer-curl-dumbbell/", incrementHint: "+2.5 lb",
            primaryMuscles: [.brachioradialis, .brachialis], secondaryMuscles: [.biceps, .wristExtensors]
        ),
        Exercise(
            id: "seated-reverse-wrist-curl", name: "Seated Reverse Wrist Curl",
            cue: "Brace your forearms over your thighs or a bench with a palms-down grip. Extend the wrists without lifting your forearms, hold one second, and lower into a full stretch.",
            steps: [
                "Sit on a bench holding light dumbbells with a palms-down grip.",
                "Rest your forearms on your thighs with wrists just past your knees.",
                "Raise the backs of your hands without lifting your forearms and hold one second.",
                "Lower slowly into a full wrist stretch."
            ],
            guideURL: "https://www.jefit.com/exercises/1093/dumbbell-reverse-wrist-curl", incrementHint: "+2.5 lb",
            primaryMuscles: [.wristExtensors, .fingerExtensors]
        ),
        Exercise(
            id: "behind-the-back-wrist-curl", name: "Behind-the-Back Wrist Curl",
            cue: "Stand holding a barbell behind your glutes, palms facing back and arms straight. Let it roll toward your fingertips, then close your fingers and flex your wrists.",
            steps: [
                "Stand upright holding a barbell behind your glutes with arms straight and palms facing back.",
                "Keep your shoulders back and upper arms still.",
                "Let the bar roll toward your fingertips for a full stretch.",
                "Curl your fingers closed and flex your wrists to lift the bar."
            ],
            guideURL: "https://www.hevyapp.com/exercises/behind-the-back-bicep-wrist-curl-barbell/", incrementHint: "+2.5–5 lb",
            primaryMuscles: [.wristFlexors, .fingerFlexors], secondaryMuscles: [.handMuscles]
        )
    ]

    private static let pushExercises: [Exercise] = [
        Exercise(
            id: "flat-dumbbell-press", name: "Flat dumbbell press",
            guideURL: "https://fitnessprogramer.com/exercise/dumbbell-press/",
            primaryMuscles: [.lowerChest], secondaryMuscles: [.upperChest, .frontDeltoid, .triceps]
        ),
        Exercise(
            id: "incline-dumbbell-press", name: "Incline dumbbell press",
            guideURL: "https://fitnessprogramer.com/exercise/incline-dumbbell-press/",
            primaryMuscles: [.upperChest], secondaryMuscles: [.lowerChest, .frontDeltoid, .triceps]
        ),
        Exercise(
            id: "machine-chest-press", name: "Machine chest press",
            guideURL: "https://fitnessprogramer.com/exercise/lever-chest-press/",
            primaryMuscles: [.lowerChest], secondaryMuscles: [.upperChest, .frontDeltoid, .triceps]
        ),
        Exercise(
            id: "seated-dumbbell-shoulder-press", name: "Seated dumbbell shoulder press",
            guideURL: "https://fitnessprogramer.com/exercise/dumbbell-shoulder-press/",
            primaryMuscles: [.frontDeltoid, .sideDeltoid],
            secondaryMuscles: [.triceps, .upperTraps, .serratusAnterior, .upperChest]
        ),
        Exercise(
            id: "dumbbell-lateral-raise", name: "Dumbbell lateral raise",
            guideURL: "https://fitnessprogramer.com/exercise/dumbbell-lateral-raise/",
            primaryMuscles: [.sideDeltoid], secondaryMuscles: [.frontDeltoid, .upperTraps, .rotatorCuff]
        ),
        Exercise(
            id: "rope-triceps-pressdown", name: "Rope triceps pressdown",
            guideURL: "https://fitnessprogramer.com/exercise/rope-pushdown/",
            primaryMuscles: [.triceps]
        )
    ]

    private static let pullExercises: [Exercise] = [
        Exercise(
            id: "chest-supported-row", name: "Chest-supported row",
            guideURL: "https://planworkouts.com/exercise/dumbbell-incline-row/",
            primaryMuscles: [.lats, .rhomboids, .middleTraps],
            secondaryMuscles: [.rearDeltoid, .biceps, .brachialis, .lowerTraps, .teresMajor]
        ),
        Exercise(
            id: "lat-pulldown", name: "Lat pulldown",
            guideURL: "https://fitnessprogramer.com/exercise/lat-pulldown/",
            primaryMuscles: [.lats, .teresMajor],
            secondaryMuscles: [.biceps, .brachialis, .rhomboids, .lowerTraps, .rearDeltoid]
        ),
        Exercise(
            id: "neutral-grip-lat-pulldown", name: "Neutral-grip lat pulldown",
            guideURL: "https://fitnessprogramer.com/exercise/v-bar-lat-pulldown/",
            primaryMuscles: [.lats],
            secondaryMuscles: [.teresMajor, .biceps, .brachialis, .brachioradialis, .rhomboids]
        ),
        Exercise(
            id: "seated-cable-row", name: "Seated cable row",
            guideURL: "https://fitnessprogramer.com/exercise/seated-cable-row/",
            primaryMuscles: [.rhomboids, .middleTraps, .lats],
            secondaryMuscles: [.rearDeltoid, .biceps, .spinalErectors]
        ),
        Exercise(
            id: "reverse-pec-deck", name: "Reverse pec deck",
            guideURL: "https://fitnessprogramer.com/exercise/rear-delt-machine-fly/",
            primaryMuscles: [.rearDeltoid], secondaryMuscles: [.rhomboids, .middleTraps, .rotatorCuff]
        ),
        Exercise(
            id: "cable-curl", name: "Cable curl",
            cue: "Optional. Skip curls if your forearms are still fatigued.",
            guideURL: "https://fitnessprogramer.com/exercise/cable-curl/",
            primaryMuscles: [.biceps], secondaryMuscles: [.brachialis, .brachioradialis]
        )
    ]

    private static let legAndCoreExercises: [Exercise] = [
        Exercise(
            id: "leg-press", name: "Leg press",
            guideURL: "https://fitnessprogramer.com/exercise/leg-press/",
            primaryMuscles: [.quadriceps, .gluteusMaximus], secondaryMuscles: [.adductors, .hamstrings, .soleus]
        ),
        Exercise(
            id: "dumbbell-romanian-deadlift", name: "Dumbbell Romanian deadlift",
            guideURL: "https://fitnessprogramer.com/exercise/dumbbell-romanian-deadlift/",
            primaryMuscles: [.hamstrings, .gluteusMaximus],
            secondaryMuscles: [.spinalErectors, .adductors, .fingerFlexors]
        ),
        Exercise(
            id: "seated-leg-curl", name: "Seated leg curl",
            guideURL: "https://fitnessprogramer.com/exercise/seated-leg-curl/",
            primaryMuscles: [.hamstrings], secondaryMuscles: [.gastrocnemius, .sartorius]
        ),
        Exercise(
            id: "side-plank", name: "Side plank", isTimed: true, isPerSide: true,
            guideURL: "https://www.jefit.com/exercises/633/side-plank",
            primaryMuscles: [.externalObliques, .internalObliques],
            secondaryMuscles: [.quadratusLumborum, .gluteusMedius, .transverseAbdominis]
        )
    ]
}
