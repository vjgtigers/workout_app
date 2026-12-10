# HANDOFF: workout-app

Read this first if you are resuming. Last updated: after the 3D body view, README and type-check pass (2026-12-08, America/New_York).

## Goal (the user's original request)

> make a new project folder in antigravity, called workout-app. the goal is to build an applicaiton
> similar to that [Iron Log], but improve the workflow inside the app, its kinda funky with swapping
> between forearm workouts and upper body workouts. im sure there is a better way to make that happen
> for a smoother user experiance. recreate it as a swift ios application code. Once you complete that.
> start work on having a 3d model of the human body with all the muscles so you have the ability to
> highlight certain ones to show what a workout is doing. im going to bed now so loop yourself to you
> think youre at a good stopping place. follow the agents.md file in the antigravity folder.

## Rules that apply

- Follow `H:\antigravity\AGENTS.md` (timestamped reply headers, local commits, no push).
- **Never modify the original Iron Log** at `H:\antigravity\workout-tracker`. Read only.
  Use `git --no-optional-locks` there. Do not open `data\workout-data.json` (personal data).
- **All downloads stay inside `H:\antigravity`. Nothing downloaded may go on C:.**
  Docker Desktop stores images on C:, so do **not** `docker pull`.
- Do not push, publish, or download anything beyond what is listed under "Approved downloads".
- Authorized by the user on 2026-12-08: a commit labeled **WIP** is allowed when work is unfinished or
  unverified, as long as the message says what is unverified.
- Keep this file current after every meaningful step and include it in each commit.

## The user's answers to my questions

| Question | Answer |
| --- | --- |
| How will you build and run it? | Mac with Xcode |
| Forearm + upper body on one day? | "I want the stack blocks freely option with the ability to save a workout and repeat it next time... and have a list of workouts somewhere that i can select from." |
| Downloads? | Both approved, "they need to be stored inside the antigravity folder somewhere. they cant go on the C drive" |
| Is the other chat stopped? | Yes |

Assumptions I told the user (they did not object): iOS 17+, keep measurements (the to-do list was dropped later, see below),
add an importer for Iron Log's exported JSON, never read their logged data.

## What the other chat had done

Only downloaded anatomy metadata into `downloads\bodyparts3d` (parts lists, FMA.csv, repository file
listing, README, license) at 10:14 PM. No code, no meshes, no git repo.

## Why Iron Log feels awkward (the problem to fix)

Forearm (`/`) and upper body (`/planner/`) are separate pages with their own drafts, tabs, stats and
Save buttons, reached by link buttons. The forearm protocol itself says to run it at the end of
upper-body or pull sessions.

## Design decisions

- **Blocks** (Upper A, Legs & Shoulders, Upper B, Forearm A, Forearm B, Home Upper, Home Upper Lite, Home Legs, custom) stack into **one
  session** with one draft, one rest timer and one Save. A stack can be saved as a **Routine**
  ("saved workout") and repeated. A **Workouts** tab lists saved workouts, then one row per kind of block
  (Upper body, Forearm, Home, Custom) that opens a page (`ProgramBlocksView`) of the blocks of that kind.
- `Packages/WorkoutCore`: Foundation + Observation only, so models, rules, store, importer and mesh
  parser are testable on Linux. Swift 5 language mode (tools version 5.9).
- `WorkoutApp/`: thin SwiftUI screens. Tabs: Today, Workouts, Body, History, More.
- 3D body: SceneKit (soft-deprecated by Apple but stable; keep it behind one view so it can be swapped
  for RealityKit). Muscle ids = `Muscle` enum raw values = keys of `tools/muscle_map.json`.
- Body mesh asset format (`*.bodymesh`, little endian): `BMSH`, u32 version=1, u32 header length,
  JSON header `{metersPerUnit, attribution, parts:[{id, side, vertexCount, indexCount}]}`, then per
  part int16 xyz positions followed by u16 indices. Normals are computed at load. Skin part id `skin`.
- Xcode project: hand-written `WorkoutApp.xcodeproj` using synchronized folder groups (Xcode 16+).

## Status

All planned work is written. **Nothing has been built by Xcode or run on a device.**

### Done and verified
- git repo on `main`, commits are local only (nothing pushed).
- `Packages/WorkoutCore` (models, catalog, rules, store, importer, mesh parser, highlight rules):
  compiled and tested on Swift 6.1.3 Linux, **40 tests, 0 failures, 0 skipped**. Run with
  `python -B tools/test_core.py`. One test loads the shipped `body.bodymesh`.
- Body model: `tools/build_body_model.py` builds `WorkoutApp/Resources/body.bodymesh` (103 parts,
  287,484 muscle and 68,467 skin triangles, 3.2 MB) in about a minute. Previews were rendered and
  looked at with `python -I -B tools/render_body_preview.py <output-dir> [muscle ...]`.
- **Dark triangles on the muscles (fixed 2026-12-09, on the Mac):** mesh simplification had left about
  12% of the muscle triangles inside out, mostly as back-to-back pairs from collapsed thin sheets. SceneKit
  lights a back-facing triangle with its smooth normal reversed, so any that surfaced drew as a dark
  triangle (the Python preview does not show it: it ignores winding). `tools/mesh_cleanup.py` removes them;
  `build_body_model.py` runs it on every muscle and `tools/repair_body_model.py` applied it to the shipped
  file, because the source meshes (`downloads\`, gitignored) are not on the Mac. 50,089 triangles removed.
  `testShippedMusclesHaveNoInsideOutTriangles` guards it. Checked with offscreen SceneKit renders of
  the shipped file, not yet on a device. **The build-script change itself has not been run**, since it
  needs the source meshes; the repair tool runs the same function on the finished file.
- **Specks on the skin layer (fixed 2026-12-09):** the skin is drawn at 16% opacity, from the front only,
  with no depth writes. Opaque it looked clean, but 644 inside-out triangles and about 700 loose fins and
  flaps (710 separate pieces, from the same simplification) are drawn through the body from its far side
  and showed as faint specks. `clean_closed_surface` in `mesh_cleanup.py` removes the inside-out triangles
  and every loose piece under 100 triangles, closes the small holes that leaves, and repeats until stable
  (1,158 triangles net removed; the skin is now one piece, 69.5 L as before, and a second run changes
  nothing). `build_body_model.py` calls it on the skin; `repair_body_model.py` applied it to the shipped
  file. `testShippedSkinIsOneCleanSurface` guards it. Same checks as above: offscreen SceneKit renders,
  not a device, and the build-script change is unrun.
- **Muscle highlight colors (reworked 2026-12-09):** main and supporting muscles were two similar oranges,
  the tapped muscle turned teal and lost its color, and nothing explained any of it. Now a key under the
  body (`ColorKey` in `BodyExplorerView.swift`, entries from `BodyStyle.legend`) lists only the colors on
  screen: red = main muscle, amber = supporting (`MuscleLoad.secondary` is now 0.3, was 0.45), grey = not
  used, teal = selected. The "This week" tab uses the same yellow-to-red ramp, worded as most and fewer
  sets, and the info card states the tapped muscle's role. Checked: 45 core tests, a build against the
  iOS simulator SDK (`xcodebuild -target WorkoutApp -sdk iphonesimulator`), and an offscreen render; not
  yet looked at in the running app.
- **Keyboard on the workout screen (2026-12-09):** the number pads have no Return key and the only way
  out was a `.keyboard` toolbar Done that SwiftUI can leave out. `keyboardDoneBar()` (in `NumberField.swift`)
  now puts a Done button above the keyboard whenever it is open, driven by the keyboard notifications; it
  is on `SessionView` (replacing that toolbar item), `FinishSheet`, the new-measurement form and the
  past-workout editor in History (replacing its toolbar item too). Every screen with a number pad has it; the
  other text boxes have a Return key.
  Parsed only (`swiftc -parse`); not built and not run, the user runs the app.
- **Home Upper block and the Home program (2026-12-09):** `Catalog.homeUpper`, id `home-upper`, for dumbbells
  plus an adjustable bench: incline press, chest-supported row, flat press, one-arm row, seated shoulder
  press, lateral raise, overhead triceps extension, incline curl (18 sets; three exercises are new). It is
  in its own `Program.home` (listed before `.custom`, so the Workouts tab and the block picker list
  Home above Custom). It was first made `.custom`, and kept out of `.upperBody` on
  purpose: `Training.weeklyTarget` sums every block of the program (41 sets for the Iron Log A, Legs and B
  days), so adding it there would have moved that target. Home has no ramp-up weeks (phase always
  standard, no phase setting), the reps-in-reserve hint is 2, and it is not in the schedule. The new exercises have no
  `guideURL`: the sandbox blocked the site, and no link was made up. Checked with a standalone compile of
  the package without `WorkoutStore.swift` (it needs the macro plugin, which the sandbox blocks), not with
  `swift test`; `testHomeUpperBlockCoversTheUpperBodyAndLeavesTheGymProgramAlone` is written but not run.
  `home-upper-lite` ("Home Lite", also `.home`) is half of it for easing back in or a second session: incline
  press, chest-supported row, seated shoulder press and incline curl at two sets each (8 sets against 18),
  guarded by `testHomeUpperLiteIsAboutHalfOfHomeUpper`, also written but not run. The Home program's
  weekly target would add both blocks up (26), which means nothing for alternatives, so it is not shown.
- **Home Legs block (2026-12-10, on request: legs at home, as long as Home Lite):** `Catalog.homeLegs`, id
  `home-legs`, short name "Home Legs", program `.home` (so it stays out of the gym program's weekly target and
  ramp-up), for the user's hex bar, dumbbells and bench. Four lifts at two sets each, 8 sets like Home Lite: hex bar
  deadlift 6–10, dumbbell Bulgarian split squat 8–12 per leg (back foot on the bench), dumbbell Romanian deadlift
  8–12 (the existing exercise, so its history is shared with Legs & Shoulders) and hex bar calf raise 10–15. The
  three new exercises have cues and steps, no `guideURL` (none was looked up, and none was made up). No saved
  workout was added; it is started from the Home section of the Workouts tab like the other home blocks.
  `testHomeLegsIsAsLongAsHomeLiteAndWorksTheWholeLeg` is written and its checks passed in a standalone compile;
  not run with `swift test`.
- **Workout recap (2026-12-09):** saving a workout from the finish sheet now swaps the workout screen for a
  recap (`WorkoutApp/Session/WorkoutRecapView.swift`, held in `SessionView.finishedLog`; the finish sheet passes
  the saved log back). It shows "Workout complete", the name, date and duration; tiles for exercises, finished
  sets and volume (weight × reps in the workout's unit; reps instead when nothing had weight, nothing for timed
  holds); a "Compared with <date>" card against the newest earlier workout with exactly the same blocks (volume as
  a rounded percent, or reps when either side has no weight, then sets; green up, orange down, grey same); and the
  body with this workout's muscles highlighted. A full-width Done button (52 pt tall, 24 pt side margins) is pinned
  at the bottom; it switches to the Today tab and closes the workout screen. The numbers come from
  `WorkoutRecap` (core, `WorkoutRecap.swift`). History's workout page has "Show recap", which opens the same
  screen in a sheet whose Done just closes it. Personal records are not on it; that feature is not built yet.
  `testRecapAddsUpTheWorkoutAndComparesWithTheLastSameWorkout` is written and its cases passed standalone; the recap
  screen type-checks against the iOS 17 SDK with stand-ins for the store and body view; `SessionView`,
  `SessionSheets` and `HistoryView` only parse. Not run.
- **Set-done haptic and rating prompt (2026-12-09):** ticking a set done in the workout screen now gives a
  medium haptic tap (`.sensoryFeedback` on the set's done button in `ExerciseCard.swift`; unticking is silent;
  the existing buzz at the end of rest is unchanged). The App Store rating request (`WorkoutApp/App/ReviewPrompt.swift`,
  `.reviewPrompt()` on the TabView in `RootView`) runs 2 seconds after a workout is finished, once the workout
  screen has closed, when `ReviewRules.shouldAsk` allows it: at least 3 workouts in History (imported ones count)
  and not already asked for this app version (`@AppStorage("lastReviewPromptVersion")`). `AppRouter.finishedWorkouts`
  is bumped by `SessionView` when Done closes the recap that follows Save, so the request waits until then. iOS also limits real prompts to a few a year and never
  shows them in TestFlight; development builds always show it. The rule's test is written and passed standalone;
  the haptic and StoreKit calls type-check in a stand-in file against the iOS 17 SDK; the real screens only parse.
- **Launch ad timing (2026-12-09, the user's plan):** no ad for the first weeks of training, then one ad when
  the app starts, never when switching back and never mid-workout. `AdRules.allowsLaunchAd` (core,
  `AdRules.swift`) is true only when `AdRules.adFreeWeeks` (4, my pick for "several weeks") have passed since the
  oldest logged workout's day and no workout is in progress (a workout restored after iOS closed the app counts
  as in progress). No logged workout means no ad. The developer switch still turns it off completely; its footer
  explains the rule. Imported Iron Log history counts, so an importer with old history sees it from the start.
  `testLaunchAdWaitsForTheAdFreeWeeksAndNeverShowsMidWorkout` is written; the same cases passed in a standalone
  compile of the package without `WorkoutStore.swift`. The screens only parse.
- **Launch ad (2026-12-09):** `WorkoutApp/App/LaunchAd.swift` puts a placeholder ad card ("Ad" tag, "Your ad
  here", a close button and "Continue to app") over the whole app once each time it starts, not when it returns
  from the background. It is applied with `.launchAd()` on the TabView in `RootView`. There is no ad network: it
  shows its own text and sends nothing. The on/off switch is `@AppStorage("showsLaunchAd")`, on by default, kept
  in this phone's preferences (not in `AppData` or backups). Settings has a "Developer" section with "Show ad when
  the app opens", only in DEBUG builds, so release builds always show the ad. `LaunchAd.swift` type-checks alone
  against the iOS 17 simulator SDK; `RootView` and `SettingsView` only parse (the core package cannot be built
  in the sandbox because of the `@Observable` macro). Not run.
- **Delete from the History editor (2026-12-09):** tapping Edit on a past workout now ends with a red "Delete
  workout" button. It asks "Delete this workout?" first (same wording as the swipe-to-delete in the list), then
  removes the saved workout with the existing `store.deleteLog`, drops any unsaved edits and goes back to the
  list. The swipe action is unchanged. The store was not touched, so there is no new test; the screen has only
  been parsed, not built or run.
- **Body tab with nothing highlighted (2026-12-09):** the Muscles mode before a muscle is picked (and This week
  before anything is logged) drew every muscle in a reddish pink, `BodyColors.resting`, which read as a pink
  screen. `resting` is now the same plain grey as `unused`, so the body shows neutral and picking a muscle just
  turns that one teal. Only the color changed: the style rules, the legend and see-through mode are as before
  (see-through still fades a body with nothing highlighted to 10%, as it did). The new look has not been seen
  on a device; the file only parses.
- **Daily to-do removed (2026-12-09, on request: the app is only for working out):** the More tab link, the
  Today tab section, `TodoView.swift`, the store's to-do functions, the Iron Log importer's reading of to-dos and
  the tests for them are gone. `AppData.todos` and the `TodoItem`, `TodoCategory` and `TodoTier` types stay on
  purpose, unread and unwritten, so a saved file or backup made before this still loads and its to-dos are not
  deleted by the next save. To delete the data too, remove those four things and the `todos` key in
  `AppData.swift`; old files still decode, since unknown keys are ignored. Checked with a standalone compile
  of the package without `WorkoutStore.swift` (import fixture and a saved file with a to-do); the XCTests and the
  screens only parse.
- **Progress tab "Best set" (2026-12-09):** the summary row that said "Best weight" is now "Best set", the finished set
  with the highest weight times reps (`Training.bestSet`, `BestSet`; ties go to the heavier set, then the newer
  session; kg is converted to the display unit first; sets not marked done are ignored; a set with no weight
  counts as 1 so push-ups rank by reps; timed holds still show "Longest hold"). The chart above it still plots
  the top weight per session, since only the row was asked about. Checked with a standalone compile of the
  package without `WorkoutStore.swift`; `testBestSetIsTheHighestWeightTimesRepsNotTheHeaviestWeight` is written
  but not run with `swift test`, and the screen only parses.
- **Today tab "This week" box removed (2026-12-09, on request):** it showed sets done out of the weekly target
  (Upper body of 41, Forearm) and ignored Home blocks. `Training.weeklySets` and `Training.weeklyTarget` stay
  in WorkoutCore, tested but no longer used by the app. If it comes back, a Home row should be a plain count
  ("Home: 10 sets") shown once a Home set is logged. The Body tab's This week heat map is separate and stays.
- Xcode project file parses and every reference resolves (`tools/check_project.swift`, run by
  `python -B tools/test_core.py --parse`, which also syntax-checks the 27 app files).
- **Type-check against stand-ins:** `python -B tools/typecheck_app.py` compiles all 27 SwiftUI files
  against hand-written stubs of SwiftUI, UIKit, SceneKit, Charts, UserNotifications
  (`tools/stubs/`). It passes. That proves the app's own logic and its calls into WorkoutCore agree;
  it does not prove Xcode accepts the code, because the stubs are written from memory of Apple's
  signatures. It found real mistakes (a wrongly named property, an unused binding) and the skipped-
  block state not resetting on Today.
- Deliberate changes to the anatomy, **to mention to the user**: the groin of the skin outline is
  smoothed over (`SMOOTH_GROIN` turns that off), and the tendon sheets in front of rectus abdominis
  are removed so the abs can be highlighted.

### Features written (all of the user's request)
- Stacked blocks in one session, saved workouts ("routines") with a Workouts tab, Today suggestion,
  history, charts, measurements, schedule, Iron Log import and backup.
- 3D body (`Body/`): This week heat map, Workouts, Muscles; Deep and Skin toggles; "Muscles worked"
  sheets from exercises, workouts, history and the running session.

### Not verified (needs a Mac)
- Real Xcode compile of the SwiftUI/SceneKit/Charts files; expect a few fixes.
- That Xcode's synchronized folder group copies `body.bodymesh` into the app bundle. If the Body tab
  says "body.bodymesh is not included in the app bundle", add it under Copy Bundle Resources.
- 3D frame rate, gestures, layouts on small phones, notifications, haptics.
- App icon (added 2026-12-09): `WorkoutApp/Assets.xcassets/AppIcon.appiconset/AppIcon.png`, 1024 px, no
  transparency. Rendered offscreen with SceneKit from the shipped `body.bodymesh` (front view of the
  torso, chest main and the rest of the front amber, in the Body tab's colors) over a charcoal gradient.
  `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` is set on both target configurations. The build puts
  it in the app (checked with `xcodebuild -target WorkoutApp -sdk iphonesimulator`); not looked at on a
  device or the home screen. No dark or tinted iOS 18 variants.
- Signing: choose a team and change the bundle id `local.antigravity.workoutapp`.

## Next steps (if resuming)

1. On the Mac: open `WorkoutApp.xcodeproj`, fix compile errors, run on a simulator, look over every
   tab. Run the WorkoutCore tests.
2. Optional: add the left-out muscles (needs the user's OK to download more).
3. Optional: replace SceneKit with RealityKit (confined to `Body/BodyScene.swift` and `BodyModel.swift`).

## Approved downloads (all done, no background tasks running)

| What | Where | Size |
| --- | --- | --- |
| Anatomy metadata (from the other chat) | `downloads\bodyparts3d\` | ~7 MB |
| 242 muscle STL + skin `FMA7163` from `github.com/Kevin-Mattheus-Moerman/BodyParts3D` | `downloads\bodyparts3d\stl\` | ~662 MB |
| Docker Hub `library/swift:6.1` layers and merged `rootfs.tar` | `downloads\swift-image\` | ~4.2 GB |

`downloads\` and `.tools\` are gitignored. Face, pelvic floor, hyoid, foot, intercostal and some small
deep spine muscles were **left out** to stay within the "about 250 files" the user approved; adding
them needs the user's OK.

Re-run (skips files already present):

```powershell
python -B H:\antigravity\workout-app\tools\bodyparts3d.py H:\antigravity\workout-app\downloads\bodyparts3d --download
```

## Tools set up on this PC

- WSL distro **`workout-app-swift`**, disk at `H:\antigravity\workout-app\.tools\wsl-swift`
  (built from `downloads\swift-image\rootfs.tar`; `/etc/wsl.conf` disables drive mounting and Windows
  interop). Registering it adds one WSL entry in Windows. Use it with `wsl -d workout-app-swift -- <cmd>`.
- To remove it completely (deletes its disk): `wsl --unregister workout-app-swift`.
  `downloads\swift-image\` can then be deleted.
- Python 3.11 certificate checks fail for Docker Hub on this PC, so downloads use `curl`.

## Licensing

BodyParts3D, © The Database Center for Life Science, licensed under CC Attribution-Share Alike 2.1
Japan. The app must show this credit, and derived mesh files carry the same license.
