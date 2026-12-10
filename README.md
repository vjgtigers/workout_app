# Workout

An iPhone workout tracker, rebuilt in Swift from the "Iron Log" web app, with a smoother way to mix
upper-body and forearm work and a 3D body that highlights the muscles a workout trains.

## What changed from Iron Log

Iron Log kept forearms and upper body on two separate pages, each with its own draft, tabs, stats
and Save button, even though the forearm plan says to do it at the end of an upper-body day. Here:

- **Blocks stack into one workout.** Upper A, Legs & Shoulders, Upper B, Forearm A, Forearm B, Home Upper,
  Home Upper Lite (dumbbells and an adjustable bench; Lite is half the lifts and about half the sets), Home Legs (hex bar,
  dumbbells and a bench, as long as Home Lite) and your own custom blocks are building blocks. Put any of them in one session: one screen, one rest
  timer, one Save. Jump between blocks with the chips at the top.
- **Save a stack and repeat it.** A saved workout is an ordered list of blocks (including any
  exercises you added or removed). The **Workouts** tab lists them; start one with a tap. Three are
  provided: "Upper A + Forearms", "Legs & Shoulders", "Upper B + Forearms".
- **Today suggests what is next**, with forearms as an optional toggle, and shows recovery time.
- Mid-workout you can add another block, add an exercise, reorder blocks, or minimize the workout
  and keep browsing; a bar above the tab bar returns to it.
- Everything else from Iron Log is kept: ramp-up and standard phases, reps-in-reserve targets,
  "ready to progress" hints, last-time numbers, progress charts, measurements,
  the schedule, kg/lb, and JSON import/backup.

## 3D body

The **Body** tab shows an anatomical model with 51 muscle groups.

- **This week:** a heat map of the sets you have done.
- **Workouts:** pick a saved workout or block and see what it trains (main muscles strongest,
  supporting muscles lighter).
- **Muscles:** pick or tap any muscle to see what it does and which exercises train it.
- Every exercise card, workout detail, history entry and the running session also has a
  "muscles worked" button.
- Drag to turn, drag up/down to slide, two fingers to move, pinch to zoom, double-tap to reset.
  **Deep** fades the surface muscles so hidden ones (rotator cuff, brachialis, ...) show.

## Build and run (Mac)

Requires Xcode 16 or later and an iPhone or simulator on iOS 17 or later.

1. Open `WorkoutApp.xcodeproj`.
2. Select the WorkoutApp target, then Signing & Capabilities: choose your team and change the bundle
   identifier (`local.antigravity.workoutapp`) to one of yours.
3. Run.

To run the logic tests: `cd Packages/WorkoutCore && swift test` (or use the WorkoutCore scheme).

If the Body tab says the model is missing, check that `WorkoutApp/Resources/body.bodymesh` is listed
under the target's Build Phases > Copy Bundle Resources, and add it if not.

Your data is one JSON file in the app's Application Support folder, written after every change.
Settings > Import and backup restores a backup or imports an Iron Log "Export JSON" file (records
already present are skipped, so importing twice is safe).

## Layout

| Path | What |
| --- | --- |
| `Packages/WorkoutCore` | Models, built-in programs, training rules, scheduling, saved-data store, importer, mesh reader and highlight rules. Foundation only, fully unit tested. |
| `WorkoutApp` | SwiftUI screens (thin) and the SceneKit body view (`Body/BodyModel.swift`, `Body/BodyScene.swift` are the only SceneKit files). |
| `WorkoutApp/Resources/body.bodymesh` | The generated 3D model (3.2 MB). |
| `tools/` | Build and check scripts, described below. |
| `HANDOFF.md` | Working notes for anyone continuing this project. |

## Tools (developed on Windows with a Linux Swift toolchain in WSL)

| Command | What |
| --- | --- |
| `python tools/test_core.py [--parse]` | Runs the WorkoutCore tests; `--parse` also syntax-checks the app and checks the Xcode project file. |
| `python tools/typecheck_app.py` | Type-checks the SwiftUI app against hand-written stand-ins for Apple's frameworks. Useful, but only as accurate as those stand-ins. |
| `python -I -B tools/bodyparts3d.py <dir> --download` | Downloads the source anatomy meshes (about 660 MB, hash-verified). |
| `python -I -B tools/build_body_model.py` | Rebuilds `body.bodymesh` from those meshes. |
| `python -I -B tools/repair_body_model.py [in [out]]` | Removes stray triangles from an existing `body.bodymesh` without the source meshes: inside-out muscle triangles, and loose fins and flaps on the skin (a fresh build already does this). Running it again changes nothing. |
| `python -I -B tools/render_body_preview.py <dir> [muscle ...]` | Draws the model to PNG files so it can be checked without a device. |

## Status

Verified: the core package (compiled and tested on Swift 6.1, Linux); the body model (rendered and
inspected, and the shipped file is read back by a unit test); the Xcode project file parses and
every reference resolves; the SwiftUI sources parse and type-check against stand-in frameworks.

**Not yet verified:** the app has never been built by Xcode or run on a device. Expect a few
compile fixes on first open, and look over the layout, the 3D view's frame rate and the gestures.

Known gaps and choices:

- The model has no face, pelvic floor, hyoid, foot or hand-intrinsic detail, no intercostals or
  diaphragm, and a few small deep neck and spine muscles are missing, to stay within the approved
  download. They can be added to `tools/muscle_map.json`.
- The source scan is anatomically complete. The skin outline's groin is smoothed over, and the tendon
  sheets in front of the rectus abdominis are removed so the abs can be highlighted. See
  `SMOOTH_GROIN` and `uncover_rectus` in `tools/build_body_model.py`.
- SceneKit is in Apple's soft-deprecated list; it is confined to two files so RealityKit could
  replace it later.
- The app icon (`WorkoutApp/Assets.xcassets/AppIcon.appiconset`) is one 1024 px image: the torso from the
  shipped model, main muscles red and supporting ones amber like the Body tab, on charcoal. Replace
  `AppIcon.png` to change it; Xcode makes every size.

## Credits and license

3D anatomy: BodyParts3D, (c) The Database Center for Life Science (2008 Life Science Integrated
Database Center), licensed under
[CC Attribution-Share Alike 2.1 Japan](https://creativecommons.org/licenses/by-sa/2.1/jp/deed.en).
The bundled model is a modified derivative and is shared under the same license; see
`WorkoutApp/Resources/body-model-license.txt`. The credit is also shown in Settings.
