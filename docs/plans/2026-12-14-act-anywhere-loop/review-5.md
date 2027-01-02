---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 6fad36a053766481babfde38b976b4c9010fcace..cd90a260b2e19dc400911e7754098cafc0336b75

## Depth

depth=deep
base_depth=deep
lines=7400
files=40
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** An Accessibility step whose target is Wield's own Settings window runs with no ask. A `type` or `replace` into the Command field changes the saved command, and the next request runs that command through `eval`. file: Sources/WieldCore/StepRisk.swift:89

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** A coordinate `type` does not count as a text-writing step. A `replace` after it in the same reply therefore parses, but the `lateReplace` text says "Wield allows one replace, before any typing." Also, `typeAt` and `key` steps do not move the edit range. file: Sources/WieldCore/Actions.swift:830
- [code-reviewer] **suggestion (non-blocking):** `controlID` reads JSON `true` as control 1. This finding is still open from round 4. file: Sources/WieldCore/Actions.swift:402
- [code-reviewer] **suggestion (non-blocking):** Stop makes the panel key while a step can still be posting keys. file: Sources/Wield/Panel/ChatViewModel.swift:176
- [code-reviewer] **suggestion (non-blocking):** `wieldWindowCovers` ignores the order of windows on screen. A Settings window behind the target app's window pauses a press fallback with "A Wield window covers the spot". file: Sources/Wield/Panel/ChatViewModel.swift:554
- [code-reviewer] **suggestion (non-blocking):** A later user message in the same panel reuses the last loop screenshot. The prompt then says that screenshot was "taken after Wield's last steps", but the last batch ran after that look. file: Sources/Wield/Panel/ChatViewModel.swift:439
- [code-reviewer] **suggestion (non-blocking):** A Stop while a paused run is still stopping leaves the card at "Paused" and the history note at "the run paused". The status line says "Stopped". file: Sources/Wield/Panel/ChatViewModel.swift:177
- [code-reviewer] **suggestion (non-blocking):** For a paused run, the summary drops the failure reason. For paused and user-stopped runs, the history note drops it too. This finding is still open from round 4. file: Sources/WieldCore/Actions.swift:760
- [code-reviewer] **suggestion (non-blocking):** Between characters, typing checks only for a cancel and for Wield's own key windows. A page that moves focus to another field or app after the first key gets the rest of the text. This finding is still open from round 4. file: Sources/Wield/Act/InputPoster.swift:47
- [code-reviewer] **nitpick (non-blocking):** `typeText` checks only the top of the cursor value. A negative selection location passes the check, and `units.replaceSubrange` at `:1178` then stops the app with a range error. file: Sources/Wield/Capture/ElementReader.swift:983
- [code-reviewer] **nitpick (non-blocking):** Two lines that cd90a26 added to `CHANGELOG.md` are 112 and 113 characters long. The other entries wrap at about 78 characters. file: CHANGELOG.md:41
- [ux-reviewer] Could Improve: `screens/19-interrupt-paused.png` shows the step card reading "Done. Ran 1 of 1 step." while the line below it says "Paused because you moved the pointer." with Stop and Continue. A run that has finished its steps still offers Continue. A user could be confused about whether anything is left to continue. I did not check whether the paused turn still has work to resume, or which commit introduced this state.
- [ux-reviewer] Could Improve: The whole panel is dimmed while paused, including the input placeholder "Ask, or say what to do…". It is unclear whether the field accepts typing in that state.
- [ux-reviewer] Could Improve: Screenshots: I wrote none under `docs/plans/.../screenshots/`, because the host forbids writes under the worktree. The five existing pictures there are from an earlier round. The fresh pictures are at the evidence path above.
- [technical-writer] #### [RECOMMENDED] README usage steps 8 and 9 are out of order - **What changed:** The branch added README steps 6 to 9 for acting, pausing, and typing. - **Current docs:** `README.md:76` is numbered 9 and appears before `README.md:82`, which is numbered 8. Markdown renders the list by position, so the source numbers can disagree with what a reader sees. - **What's needed:** Put the pause step and the type-at-cursor step in one order with matching numbers. This is an accuracy defect under the writing standards, not a prose style issue. - **Suggested location:** `README.md:76-85`
- [technical-writer] #### [RECOMMENDED] Changelog entry on pausing has a broken line and an unclear sentence - **What changed:** The pause behavior (input outside the panel pauses a task) is in `CHANGELOG.md` under `## [Unreleased]`. - **Current docs:** The line "stops Wield's typing between characters. Continue looks at the screen and asks again. It is off until the step Wield was taking has ended." is cut and rewrapped in the middle of a sentence. "It is off" has no clear subject. The README says the same at `README.md:79` and it is just as unclear. This violates "Name the concrete subject" and "One idea per sentence". - **What's needed:** Name what is off. The `driving-the-app` skill says `canContinue` is false while the paused step has not returned, so the subject is the Continue button. Rewrap the bullet. - **Suggested location:** `CHANGELOG.md`, the pause bullet. `README.md:76-81`.
- [technical-writer] #### [RECOMMENDED] The 20-step limit appears only in the changelog and a README limits line - **What changed:** `TaskLoop.stepLimit = 20` (`Sources/WieldCore/TaskLoop.swift:7`). - **Current docs:** `README.md:244` states the limit. The usage step at `README.md:64-75` says a task runs "until the model replies with no steps" and never mentions the cap. - **What's needed:** Add a short pointer to the cap in the usage step, so a reader who hits the stop knows why. - **Suggested location:** `README.md:64-75`

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `6fad36a..cd90a26`: the 11 commits of draft PR #31 and the 29 commits of this topic. I judged them against `1-task.md` and `8-plan.md`. The verdict is REQUEST CHANGES because of one blocking defect. When the user points at Wield's own Settings window, Accessibility steps run on it with no ask. One such step can rewrite the shell command that Wield runs on the next request. Round 4's blocking defect is fixed: Continue now waits until the paused step returns. `make test` passes. The host limits did not let me run `make verify-app` or `make e2e`.

### Findings

**issue (blocking):** An Accessibility step whose target is Wield's own Settings window runs with no ask. A `type` or `replace` into the Command field changes the saved command, and the next request runs that command through `eval`.
file: Sources/WieldCore/StepRisk.swift:89
- `OwnWindows.isPointable` (`Sources/WieldCore/OwnWindows.swift:4-6`) and `OverlayWindow.accessibilityHitTest` (`Sources/Wield/PointMode/OverlayWindow.swift:47-53`) let the user point at Settings.
- `capture` (`Sources/Wield/Capture/ElementReader.swift:154-190`) never compares the pid with `ownPID`. It builds an element scope with an edit target and the scanned controls.
- `readTarget` and `controlTarget` (`ElementReader.swift:543-565`, `:656-675`) do not check the pid. The gate's Wield-window check (`Sources/Wield/Panel/ChatViewModel.swift:533`) runs only when the step has a point.
- `StepRisk.verdict` never reads `target.appPID`. It returns `.run` for `replace` and `type` (`:89`), and for a `press` whose label has no risk word (`:141-153`).
- The Command `TextField` (`Sources/Wield/Settings/SettingsView.swift:191-194`) saves on each change through `AppState.settings` `didSet`. `CommandConnection` runs the saved command with `eval "$WIELD_COMMAND"` (`Sources/WieldCore/Connections/CommandConnection.swift:30`).
- Later turns keep this scope and attach whole-screen screenshots. Text from any app on screen can therefore lead the model to this step. The Base URL field gives a second path: a new URL sends the API key and the screenshots to another host.
- Design decision 15 says the Settings window "is still refused". The code refuses only posted pointer input there.
- Class: an action on Wield's own window through a step that has no point. Other instances in the range: `press` on a Settings control (`ElementReader.swift:310-313`), and `type` with no control into the focused Settings field (`ElementReader.swift:333-336`, `:951`).
- A skeptic confirmed this claim with `file:line` evidence.

**suggestion (non-blocking):** A coordinate `type` does not count as a text-writing step. A `replace` after it in the same reply therefore parses, but the `lateReplace` text says "Wield allows one replace, before any typing." Also, `typeAt` and `key` steps do not move the edit range.
file: Sources/WieldCore/Actions.swift:830
`writesText` returns false for `.typeAt` and `.key`, and `:283` relies on it. The `typeAt` and `key` branches in `run` (`ElementReader.swift:342-392`) set no `movedEdit`. The stale-text check at `ElementReader.swift:1107-1112` catches most shifts. Text that repeats can still pass it, and then the replace writes over the wrong copy. Found via codex and agy, and confirmed.

**suggestion (non-blocking):** `controlID` reads JSON `true` as control 1. This finding is still open from round 4.
file: Sources/WieldCore/Actions.swift:402
`number(_:)` (`:386-389`) rejects Booleans, but `entry["control"] as? Int` does not. Found via codex and agy.

**suggestion (non-blocking):** Stop makes the panel key while a step can still be posting keys.
file: Sources/Wield/Panel/ChatViewModel.swift:176
- `stop()` ends the loop, and `loopChanged` (`:460`) calls `onTakeKeyboard` before the cancelled `runTask` returns.
- `InputPoster.type` (`Sources/Wield/Act/InputPoster.swift:46-56`) reads the key windows on the main actor, then posts the key from another executor. A Stop that lands between those two points sends one character into the panel.
- `press` (`:76-84`) can send its key-up into the panel the same way.
- Found via agy, and confirmed.

**suggestion (non-blocking):** `wieldWindowCovers` ignores the order of windows on screen. A Settings window behind the target app's window pauses a press fallback with "A Wield window covers the spot".
file: Sources/Wield/Panel/ChatViewModel.swift:554
`clickInstead` always passes the centre point to the gate (`ElementReader.swift:457`). `InputWatcher.overWieldWindow` (`Sources/Wield/Act/InputWatcher.swift:55-58`) already reads the topmost window at the point. The wrong pause is safe, but it stops the task with no real cause. Found via agy.

**suggestion (non-blocking):** A later user message in the same panel reuses the last loop screenshot. The prompt then says that screenshot was "taken after Wield's last steps", but the last batch ran after that look.
file: Sources/Wield/Panel/ChatViewModel.swift:439
`lookAgain` replaces `capture.context.picture`. `send()` reads that context (`:142`), and `PromptComposer.describe` writes the claim (`Sources/WieldCore/PromptComposer.swift:132-133`). Found via agy.

**suggestion (non-blocking):** A Stop while a paused run is still stopping leaves the card at "Paused" and the history note at "the run paused". The status line says "Stopped".
file: Sources/Wield/Panel/ChatViewModel.swift:177
`canStop` skips `.stopping` runs, so the run ends `.stopped(.paused)` through `chunkEnded` (`Sources/WieldCore/Actions.swift:715-716`). After cd90a26, Continue is off during this window, so a user who wants to move on is more likely to click Stop then. Found via agy.

**suggestion (non-blocking):** For a paused run, the summary drops the failure reason. For paused and user-stopped runs, the history note drops it too. This finding is still open from round 4.
file: Sources/WieldCore/Actions.swift:760
Found via agy.

**suggestion (non-blocking):** Between characters, typing checks only for a cancel and for Wield's own key windows. A page that moves focus to another field or app after the first key gets the rest of the text. This finding is still open from round 4.
file: Sources/Wield/Act/InputPoster.swift:47
Found via agy.

**nitpick (non-blocking):** `typeText` checks only the top of the cursor value. A negative selection location passes the check, and `units.replaceSubrange` at `:1178` then stops the app with a range error.
file: Sources/Wield/Capture/ElementReader.swift:983
Path 2 runs only for an empty field, so the location must be negative to reach `:1178`. I did not check that any app reports a negative location. Found via agy.

**nitpick (non-blocking):** Two lines that cd90a26 added to `CHANGELOG.md` are 112 and 113 characters long. The other entries wrap at about 78 characters.
file: CHANGELOG.md:41

### Checks

- `make test`: exit 0. Output: "Test run with 93 tests in 21 suites passed after 1.031 seconds."
- Round 4's blocking finding (Continue during a stopping run): resolved. `canContinue` (`Sources/WieldCore/TaskLoop.swift:140-143`) requires a paused loop, no stream, and no stopping run. The view model checks it at `ChatViewModel.swift:310`, and `ChatView` disables Continue with it. Each turn number guards the look task (`:434`), the stream (`:216`, `:221`, `:231`), and the chunk end (`:386`). I traced pause during acting, looking, and thinking, and held input on the first reply. No paused turn's work reaches the next turn.
- cd90a26 tests: `continueWaitsUntilThePausedTurnsWorkReturns` sets the expected values from the rule, not from the code. Its stopping rows reject a `canContinue` that checks only the phase. `act_continue_waits` waits on conditions, not fixed sleeps. I did not run it.
- d8dd430: the change stays inside `#if WIELD_TEST_HOOKS` (`ElementReader.swift:256-260`). A cancel check still follows the wait.
- Done criterion "All acceptance tests for every slice pass": unit tests are met. The `scripts/verify` scenarios are not verified here, because the host limits forbid `make verify-app`.
- Done criterion "`make test` and `make verify-app` pass, `make e2e` passes, hand runs in Chrome and Safari": `make test` is met. The rest is not verified here, for the same reason.
- Done criterion "Docs agree": `AGENTS.md:164-169` holds the new rule. A search of `README.md`, `AGENTS.md`, `CHANGELOG.md`, `SettingsView.swift`, and `SKILL.md` found no Run-click wording. I did not read `README.md` in full.
- Done criterion "No hook outside `#if WIELD_TEST_HOOKS`, no new `NSApp.activate`": the only added `NSApp.activate` text is a comment (`ChatPanel.swift`, `takeKeyboard`). I did not check hook containment across the whole range.
- Locked tests: the source is the acceptance list in `8-plan.md`. The blocking fix needs no edit to a locked test.
- Cross-model tree check: `git status` shows only the untracked `docs/`, which was there before the pass. No file changed after the prompts were built. HEAD is still `cd90a26`.

Coverage: read 16 of 40 changed files; not read: .claude/skills/driving-the-app/SKILL.md (searched only), README.md (searched only), Sources/Wield/AppDelegate.swift (no claim depends on it), Sources/Wield/Capture/Screenshotter.swift (no claim depends on it), Sources/Wield/Permissions.swift (no claim depends on it), Sources/Wield/PointMode/HotKey.swift (no claim depends on it), Sources/Wield/PointMode/PointModeController.swift (no claim depends on it), Sources/WieldCore/Connections/CommandConnection.swift (the skeptic read it), Sources/WieldCore/Connections/ConnectionConfig.swift (no claim depends on it), Sources/WieldCore/Connections/OpenAICompatibleConnection.swift (no claim depends on it), Sources/WieldCore/Models.swift (no claim depends on it), Sources/WieldCore/ScreenPicture.swift (no claim depends on it), Sources/WieldCore/TextFlattening.swift (no claim depends on it), Sources/WieldE2E/main.swift (no claim depends on it), Sources/WieldFixture/main.swift (no claim depends on it), Tests/EndToEnd/act.html (no claim depends on it), Tests/EndToEnd/fixture.html (no claim depends on it), Tests/WieldCoreTests/ActionTests.swift (unchanged since round 4), Tests/WieldCoreTests/CommandConnectionTests.swift (unchanged since round 4), Tests/WieldCoreTests/OpenAIConnectionTests.swift (unchanged since round 4), Tests/WieldCoreTests/PromptAndTextTests.swift (unchanged since round 4), Tests/WieldCoreTests/StepRiskTests.swift (unchanged since round 4), scripts/verify/harness.py (no claim depends on it), scripts/verify/stub-model.py (no claim depends on it); outside the range: Sources/WieldCore/OwnWindows.swift, Sources/Wield/AppState.swift.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 5. Both CLIs were ready. Each prompt was capped. The codex prompt (118,798 bytes) held the diffs of `ElementReader.swift`, `ChatViewModel.swift`, `TaskLoop.swift`, `StepRisk.swift`, `InputPoster.swift`, and `InputWatcher.swift`. The agy prompt (46,000 bytes) held the diffs of `ChatViewModel.swift`, `TaskLoop.swift`, `StepRisk.swift`, and `InputWatcher.swift`. Each prompt named the files it dropped. No vendor changed the tree.

#### codex

- Adopted, suggestion: `typeAt` and `key` leave the edit range unmoved (`Actions.swift:830`, `ElementReader.swift:342-392`). This merges with the agy claim about `writesText`.
- Adopted, suggestion: `control: true` reads as control 1 (`Actions.swift:402`). agy raised it too.
- Refuted: an approval binds the target's fields, not the element's identity. Design decision 27 and the slice 5 acceptance row define `StepTarget ==` by fields (`StepRisk.swift:5-35`).
- Refuted: the input watcher starts after the capture loads. Plan slice 6 step 6 says to start it after `loadCapture()` (`ChatViewModel.swift:142-145`).

#### agy

- Adopted, Blocking: Accessibility steps run on Wield's own Settings window with no ask. I confirmed it at `StepRisk.swift:89`, `ElementReader.swift:154-190`, and `:543-565`. A skeptic confirmed it too.
- Adopted, suggestion: Stop makes the panel key while keys can still post (`ChatViewModel.swift:176`, `InputPoster.swift:46-56`).
- Adopted, suggestion: `wieldWindowCovers` ignores window order (`ChatViewModel.swift:554-560`).
- Adopted, suggestion: a follow-up message reuses the last loop screenshot (`ChatViewModel.swift:439`, `PromptComposer.swift:132-133`).
- Adopted, suggestion: a Stop during a stopping paused run leaves "Paused" on the card (`ChatViewModel.swift:177-189`).
- Adopted, suggestion: summaries drop the failure reason (`Actions.swift:760-778`). This is still open from round 4.
- Adopted, suggestion: typing does not detect focus moving to another field or app (`InputPoster.swift:47`). This is still open from round 4.
- Adopted, suggestion: `writesText` excludes `typeAt` (`Actions.swift:830`). This merges with the codex claim.
- Adopted, suggestion: `control: true` reads as control 1. This matches the codex claim.
- Adopted, nitpick: a negative selection location passes `typeText` (`ElementReader.swift:983`, `:1178`). The code path is confirmed. The trigger cannot be verified.
- Refuted: the model's mark hides Wield's own ask reasons. Decision 6 and rule order put the model mark before the step rules (`StepRisk.swift:70`), and the step still asks.
- Refuted as a new defect: the window title and document URL sit outside the untrusted tags. The same lines exist at `6fad36a` (`PromptComposer.swift:28`, `:31`). Screenshots carry the same text, and `StepRisk` decides asks without the model.
- Unverifiable: the input watcher leaks its local monitor when the global monitor returns nil (`InputWatcher.swift:19-35`). I found no case in which macOS returns nil.
- Unverifiable: a request still starts after a cancel during the capture wait (`ChatViewModel.swift:141-146`). A similar pattern exists at the base, and I did not check how much it changed.
- Unverifiable: `topWindow` picks a click-through window at a high layer (`ElementReader.swift:686-702`). It runs only when the hit test fails, and the result fails safe.
- Unverifiable: the Settings window has no row for input-posting permission. I did not check whether `CGPreflightPostEventAccess` differs from the Accessibility grant on this macOS.
- Not adopted: `stepsTaken` grows after the loop ends (`TaskLoop.swift:76-88`). This changes only the log count.
- Not adopted: repeated reads of the role attribute in `describeTarget` (`ElementReader.swift:635-641`). This affects speed only, and I measured nothing.

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] README usage steps 8 and 9 are out of order
- **What changed:** The branch added README steps 6 to 9 for acting, pausing, and typing.
- **Current docs:** `README.md:76` is numbered 9 and appears before `README.md:82`, which is numbered 8. Markdown renders the list by position, so the source numbers can disagree with what a reader sees.
- **What's needed:** Put the pause step and the type-at-cursor step in one order with matching numbers. This is an accuracy defect under the writing standards, not a prose style issue.
- **Suggested location:** `README.md:76-85`

#### [RECOMMENDED] Changelog entry on pausing has a broken line and an unclear sentence
- **What changed:** The pause behavior (input outside the panel pauses a task) is in `CHANGELOG.md` under `## [Unreleased]`.
- **Current docs:** The line "stops Wield's typing between characters. Continue looks at the screen and asks again. It is off until the step Wield was taking has ended." is cut and rewrapped in the middle of a sentence. "It is off" has no clear subject. The README says the same at `README.md:79` and it is just as unclear. This violates "Name the concrete subject" and "One idea per sentence".
- **What's needed:** Name what is off. The `driving-the-app` skill says `canContinue` is false while the paused step has not returned, so the subject is the Continue button. Rewrap the bullet.
- **Suggested location:** `CHANGELOG.md`, the pause bullet. `README.md:76-81`.

#### [RECOMMENDED] The 20-step limit appears only in the changelog and a README limits line
- **What changed:** `TaskLoop.stepLimit = 20` (`Sources/WieldCore/TaskLoop.swift:7`).
- **Current docs:** `README.md:244` states the limit. The usage step at `README.md:64-75` says a task runs "until the model replies with no steps" and never mentions the cap.
- **What's needed:** Add a short pointer to the cap in the usage step, so a reader who hits the stop knows why.
- **Suggested location:** `README.md:64-75`

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 3     |

### Documentation that is still accurate
- `AGENTS.md` — the two new Rules bullets match the README rules and the changelog.
- `.claude/skills/driving-the-app/SKILL.md` — the new fixture elements, stub connections, and `panel.loop`, `panel.runs`, `panel.buttons`, and `inputPosting` state fields are documented.
- `CHANGELOG.md` — has Added and Fixed entries under `## [Unreleased]` for the user-visible changes (edit, click, type, keys, scroll, loop, pause, rectangle clicks, and the drag-start fix).
- `README.md` — permissions, architecture notes (`Act/`, the `<wield_actions>` block, the global monitor), cross-file rules, and known limits reflect the new behavior.

### ux-reviewer

## UX Review

### Project Type
UI (native macOS menu-bar app, AppKit and SwiftUI). I used the hooked build, which is the only supported way to drive it.

### Environment
- Start command: `make verify-app`. It ran in the foreground at HEAD cd90a26.
- Server URL: none. A hooked Wield ran against a fixture window and stub models.
- Startup time: the whole run took about 3 minutes. The desktop lock `/tmp/wield-desktop.lock` was free before the run, and the load average was 5.4.
- Evidence: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T072127Z-cd90a26-app/report.md`
- Pictures: `build/verify/evidence/20261215T072127Z-cd90a26-app/screens/` (21 pictures).
- Cleanup: no Wield process was left running, and the worktree is unchanged (`?? docs/` only).

### Results

#### Working
- The report says `app: PASS (279 passed, 0 failed, 0 blocked)`, and the run exited 0. I ran it once and no check failed, so I did not need a rerun.
- Click loop: one turn ends "Done. Ran 1 of 1 step." (`screens/13-click-loop-done.png`). A second turn that asks before Send, and the step limit, both behave as the plan describes (`screens/14-click-loop-asks-send.png`, `screens/15-step-limit.png`).
- Failure handling:
  - An HTTP 500 on turn 2 ends the loop as failed and shows the error in the panel. No further request goes out.
  - A turn-2 reply Wield cannot read ends the loop as failed. It clicks once. The next request tells the model that none of that reply's steps ran, and why.
- Approvals:
  - A press the model marked as needing approval asks first.
  - A type at a button is refused as "not a text field", and Send is not clicked.
  - Approve fails the step with "What Wield asked about changed while it waited for you" when Send was renamed after Wield asked. It clicks nothing.
  - These checks are in `screens/17-approval-asks.png` and `screens/18-approval-cover.png`.
- Type after a press (the latest fixes in this range):
  - When the press opens no new text field, the type fails with "No new text field got focus after the click." The field that already had focus is unchanged.
  - The same failure appears when focus went back to the old field before Approve.
- Interrupt and pause (the last commit, cd90a26): moving the pointer pauses the run, and the panel shows Stop and Continue (`screens/19-interrupt-paused.png`). Continue is greyed out while a stop is in progress, and the step shows "Stopping after the current step." (`screens/20-continue-while-stopping.png`).
- First run: with no connections, Settings opens on launch (`screens/21-first-run-settings.png`).
- Shipped build: the build has no test hooks, and the hooked binary does contain them, so that check can fail.
- Teardown: after each scenario the stub session left nothing behind. Wield was still running.

#### Broken
- None found. Every check passed in this run.

#### Could Improve
- `screens/19-interrupt-paused.png` shows the step card reading "Done. Ran 1 of 1 step." while the line below it says "Paused because you moved the pointer." with Stop and Continue. A run that has finished its steps still offers Continue. A user could be confused about whether anything is left to continue. I did not check whether the paused turn still has work to resume, or which commit introduced this state.
- The whole panel is dimmed while paused, including the input placeholder "Ask, or say what to do…". It is unclear whether the field accepts typing in that state.
- Screenshots: I wrote none under `docs/plans/.../screenshots/`, because the host forbids writes under the worktree. The five existing pictures there are from an earlier round. The fresh pictures are at the evidence path above.

### Summary
APPROVE: the hooked app works as a user would expect at cd90a26, with 279 of 279 checks passing on a single run, and the only notes are cosmetic ones about the paused state.

### verifier

## Verification Report

| Check | Command | Result | Time |
|-------|---------|--------|------|
| Format | none configured | SKIP | - |
| Lint | none configured | SKIP | - |
| Byte-compile | `python3 -m py_compile scripts/verify/*.py` | PASS (exit 0) | 0.1s |
| Build | `swift build` | PASS (exit 0) | 2s |
| Build with test hooks | `swift build -Xswiftc -DWIELD_TEST_HOOKS` | PASS (exit 0) | 13s |
| Unit tests | `make test` | PASS (exit 0, 93 tests in 21 suites) | 13s |
| Site verifier | `make verify-site` | PASS (43 passed, 0 failed, 0 blocked) | 20s |
| Scripts verifier | `make verify-scripts` | PASS (36 passed, 0 failed, 0 blocked) | 5s |

Revision: `cd90a26` (worktree `busy-moore-5e9788`). Each check ran once, with no retries.

Evidence locations:
- Site report: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T072214Z-cd90a26-site/report.md`
- Scripts report: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T072233Z-cd90a26-scripts/report.md`
- Raw logs: `/private/tmp/claude-501/s/372529086735/scratchpad/` (`swift-build.log`, `swift-hooks.log`, `make-test.log`, `verify-site.log`, `verify-scripts.log`)

### Failures

None.

### Skipped
- **Format** — No format target or formatter config in the project (per dispatcher note).
- **Lint** — No lint target or linter config in the project (per dispatcher note).
- **Not run, by instruction** — `make verify`, `make verify-app`, `make e2e`, `make run`, `make stop`, `swift run`, `pkill`, `verify-up`/`verify-down`. The app verifier and e2e driver take the pointer and keyboard and were excluded.

### Notes
- No acceptance claims were supplied to this run, so no behavior check beyond the project checks above was exercised. Behavior claims for pointing, overlay label, or captured text need `make e2e` run separately.

### Verdict: PASS
