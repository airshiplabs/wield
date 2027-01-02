---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 6fad36a053766481babfde38b976b4c9010fcace..9b7e467e7c612d2452d1ed466b2fb7ddd4bcb604

## Depth

depth=deep
base_depth=deep
lines=6628
files=38
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** A scroll step with a whole-number `amount` above `Int.max` (for example `1e20`) passes `amount.rounded() == amount`. `Int(amount)` then traps, which crashes the app. The parse runs on the main actor from `ChatViewModel.replyEnded`, so any model reply can kill Wield, including one steered by text on screen. It should throw `.malformed`. I reproduced the trap with a standalone build: "Fatal error: Double value cannot be converted to Int", exit 133. Via codex. file: Sources/WieldCore/Actions.swift:353
- [code-reviewer] **issue (blocking):** After a `press` that ends through the pointer fallback, `focusBeforePress` becomes nil. The reason is that `clickInstead` returns a `StepOutcome` with no `focusBeforePress` (`ElementReader.swift:462`), and `press()` sets it only when it succeeds (`:905`). A following `type` with no control then calls `waitForNewField(after: nil)`. `hasNewFocusedField` returns true for any focused editable field (`:1002`). So the text goes into the field that held focus before the click, and the `no-new-field` check never fires. This breaks the prompt's rule that a type after a press goes into "the field that the press opened". Via codex. file: Sources/Wield/Capture/ElementReader.swift:301-302
- [code-reviewer] **issue (blocking):** `lookBlocker` reads `appState.settings.selected?.sendsPictures`, not the `sendsPictures` stored in `taskConnection` (`:122`). The panel's connection menu stays enabled during a task (`ChatView.swift:61-84`). If the user switches connections mid-task, two things go wrong: - A task on a text-only connection enters `looking`, captures the display, and sends a look turn whose look note says a screenshot is attached. No picture goes with it, and `replyEnded` parses with `picture: nil`. Decision 17 (`6-design.md:880,886`) says this turn must never exist. - A task on a connection that sends pictures ends as `cannotLook(.connection)` for no reason. `reportedModels` at `:175` has the same mix-up: it reads the live selection, not the task's connection. Via codex and agy. file: Sources/Wield/Panel/ChatViewModel.swift:373-377
- [code-reviewer] **issue (blocking):** User input during a loop turn's stream cancels it through `pause()` (`ChatViewModel.swift:264-272`). If the bubble already holds text, `streamReply` keeps it (`:204`) but never calls `replyEnded`, so the reply has no `ActionRun`. On Continue, `PromptComposer.history` adds no run note for that reply. It then appends `lookNote`, "Wield took the steps above." The model reads its partly streamed steps as done when none ran. This breaks the contract at `Actions.swift:758-759`. The trade-off in design decision 12 says a mouse move while Wield thinks pauses the run, so this path is common. `act_interrupt` case c only covers an empty reply. Via agy. file: Sources/WieldCore/PromptComposer.swift:77-89
- [code-reviewer] **issue (blocking):** If the system-wide hit test fails at the control's centre, `uncoveredCentre` hit-tests only `targets.pid` and forces `pid = targets.pid`. It never reads the window list. Another app's window over the control therefore does not fail the step with `covered`, and the fallback click lands on a window Wield never read. Decision 10 (`6-design.md:786`) requires the topmost-window owner check. `pointRead` keeps that check through `windowListTarget` (`:587-596`), but this path does not. The gate checks only Wield's own windows (`ChatViewModel.swift:512-518`). Via agy. file: Sources/Wield/Capture/ElementReader.swift:477-484

### Major

- [ux-reviewer] Broken: **Pointer-move pause is unreliable.** This is the "user input pauses a run" rule in AGENTS.md. My run failed two checks in `act_interrupt`. - Reproduction: run `make verify-app`. In `act_interrupt`, a pointer move is made while Wield waits for the second model reply. - Check 174, "a pointer move while Wield thinks pauses the run", expected pause `"pointer"`. It observed `{'end': 'done', 'phase': 'ended', 'status': 'Done. Wield took 2 steps.'}`. The move did not pause the run, and the run kept acting. - Check 175 then died with `KeyError: 'status.Continue'` at `scripts/verify/app.py:1280`, because no pause card existed. - The earlier run at 82e7a18 (`20261215T031752Z`) failed the same check, and 9b7e467 failed it again in my run. The other pause scenarios passed. These include the first-request pointer pause, and the key press and click pauses on the same turn. - Cause not found: the app log has no `input-watch` lines, and I did not narrow it down. Candidates are the 3 s stub delay racing the move, or `InputWatcher.pause(for:)` at `Sources/Wield/Act/InputWatcher.swift:40` treating the move as over a Wield window and dropping it. - Impact: Wield can keep acting after the user moves the pointer. That is a safety rule, and it fails intermittently.
- [ux-reviewer] Broken: **Screenshot of a dragged region fails its corner check.** This is `drag_region` check 48 in the existing 9b7e467 run (it passed in my run). Wield sent a 864x176 picture, aspect 4.91, which is the right shape and has a magenta centre. The four corners were blue (65,143,248) instead of magenta. The earlier runs at 82e7a18 (`20261215T032424Z` and `20261215T032712Z`) failed the same way. Blue is the selection color, so the capture may include Wield's own drag outline. If so, the model sees Wield's overlay in its picture. A related check, "the screenshot shows the label: its shape and its yellow background" (check 23, bottom corners blue), failed twice at 82e7a18. It passed at HEAD in both runs.
- [ux-reviewer] Broken: **Check 1 report row is wrong.** In the existing run, "Accessibility is on for the hooked Wield" is marked PASS while its observed text says "off. Turn on Wield in System Settings...". The harness records a pass on a line that says the opposite. In my run the check passed with no such text. Later steps drove the app, so Accessibility was likely on, and the observed text is likely stale or a harness bug. I did not confirm this.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** `continueRun` does not check for a run still in `.stopping`. If Continue comes before the cancelled `runTask` returns, `chunkEnded` (`:360-363`) calls `loop?.pause(why)` on the new `looking` or `thinking` loop. The loop pauses again without cancelling the new look or stream. Its reply's steps are then silently dropped, because `planArrived` ignores a non-`thinking` phase. Via agy. file: Sources/Wield/Panel/ChatViewModel.swift:275-281
- [code-reviewer] **suggestion (non-blocking):** The prefix match cannot see two-word labels such as "Check out" or "Sign up and pay". Here "check" and "out" match no list word, so a "Check out" button runs with no ask unless `typedSinceButton` is set. This follows the word list in design decision 7, so it is a gap in the list, not a code deviation. Via agy. file: Sources/WieldCore/StepRisk.swift:140-144
- [code-reviewer] **suggestion (non-blocking):** Before each character, `InputPoster.type` checks only for a cancel and for a Wield key window. It does not check that the frontmost app is still the target app. If another app takes focus during a long `typeAt` (up to 1,000 characters), the keys go to that app. Design decision 28 asks only for those two checks, so this is a gap in the design. Via agy. file: Sources/Wield/Act/InputPoster.swift:45-47
- [code-reviewer] **nitpick (non-blocking):** `target(atTopLeft:)` and `focusTarget(in:)` have no callers. `run` uses `pointRead` and the private `focusTarget(of:)`. The private `target(at:)` exists only for `target(atTopLeft:)`. file: Sources/Wield/Capture/ElementReader.swift:554-573
- [code-reviewer] **nitpick (non-blocking):** `lookAgain` starts `loopTurnWatch` before the 500 ms wait. It does not stop the watch when the look exits early on a cancel or a nil screenshot. A later `streamReply` then stops it and logs a wrong `loop-turn` time. Via agy. file: Sources/Wield/Panel/ChatViewModel.swift:381-396
- [ux-reviewer] Could Improve: The runs at this range are flaky. Of the 9 `app` runs at 0f9f207, 82e7a18, and 9b7e467, three passed and six failed, each failing a different check. A reviewer cannot tell a real regression from a timing failure without reruns. The evidence should record a retry or a stable ordering for the pointer-timing checks.
- [ux-reviewer] Could Improve: `make verify-app` returns `make`'s exit 2 for a failed check. The report's own status is 1. This matches AGENTS.md, so the verdict has to come from `report.md`.
- [ux-reviewer] Could Improve: I captured no screenshots. I did not create a `screenshots/` directory or a manifest. The branch changes UI behavior, but the hooked verifier already writes its own pictures to `build/verify/evidence/.../screens/`. I did not copy them into `docs/plans/`.
- [ux-reviewer] Could Improve: I did not cover the following, per the report's "Not covered": the controls inside Settings, the menu-bar menu, speech input, other displays, and real model providers.
- [technical-writer] #### [RECOMMENDED] README "Use" steps are out of order - **What changed:** The range adds steps 6 to 9 to the numbered list in `README.md`. - **Current docs:** `README.md:56-83`. Step 9 ("While Wield works, moving the pointer...") comes before step 8 ("Wield can also type at the cursor of a field..."). Step 7 also runs very long. It holds the click, ask, approve, screenshot loop, status line and Esc behavior in one item. - **What's needed:** Put the steps in numeric order. Split step 7 so each item covers one behavior. This follows the writing standards' principle of one idea per unit, and the misordering makes readers lose their place. - **Suggested location:** `README.md`, the numbered "Use" list.
- [technical-writer] #### [RECOMMENDED] CHANGELOG entry has a line far over the file's wrap width - **What changed:** The pause bullet in `## [Unreleased]` is one long line: "...stops Wield's typing between characters. Continue looks at the screen and asks again." The other bullets wrap at about 78 columns. - **Current docs:** `CHANGELOG.md`, the "Your own pointer or key input outside the panel pauses a task" bullet. - **What's needed:** Re-wrap the line to match the other bullets. - **Suggested location:** `CHANGELOG.md`, `## [Unreleased]`.
- [technical-writer] #### [RECOMMENDED] The new end-to-end page and verifier are not listed in AGENTS.md - **What changed:** The range adds `Tests/EndToEnd/act.html` and checks in `Sources/WieldE2E/main.swift`. It adds `Sources/Wield/Act/` and the `inputPosting` grant. - **Current docs:** The `AGENTS.md` Layout section names only `fixture.html` as the page the e2e driver points at. The "End-to-end check" section covers only the original checks. `README.md` does list `Act/` in its architecture notes. - **What's needed:** Name `act.html` and the new e2e checks in `AGENTS.md`. Add one line for `Sources/Wield/Act`. The e2e section should also say whether the new checks take the pointer for longer than the stated 20 seconds. - **Suggested location:** `AGENTS.md`, Layout and "End-to-end check".
- [technical-writer] #### [RECOMMENDED] Two Accessibility-level claims need a check against current behavior - **What changed:** Two bullets state limits that the code in this range governs. The Status section says "Stop and Esc during a run" is unchecked. The Accessibility bullet says it lets Wield "click and type for you". - **Current docs:** `README.md:45-48` and `README.md:266`. - **What's needed:** Confirm the Accessibility bullet. The code adds an `inputPosting` grant, and the skill doc lists it as a separate grant. If it is separate, the README's Permissions section should say so and name where users turn it on. If Accessibility covers it, the skill table row needs no change. - **Suggested location:** `README.md`, the Permissions section.

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed range `6fad36a..9b7e467` (22 commits, 38 files). I judged it against `1-task.md`, `8-plan.md`, and the `6-design.md` decisions those files name. `make test` passes. Five defects belong to the branch and block approval:
- A model reply can crash Wield.
- The pointer fallback for `press` drops the new-field check.
- The look decision reads the wrong connection.
- After a pause in the middle of a reply, the next request tells the model that steps ran when none did.
- The fallback click skips the check for another app's window covering the control.

A skeptic confirmed each of the five.

### Findings

**issue (blocking):** A scroll step with a whole-number `amount` above `Int.max` (for example `1e20`) passes `amount.rounded() == amount`. `Int(amount)` then traps, which crashes the app. The parse runs on the main actor from `ChatViewModel.replyEnded`, so any model reply can kill Wield, including one steered by text on screen. It should throw `.malformed`. I reproduced the trap with a standalone build: "Fatal error: Double value cannot be converted to Int", exit 133. Via codex.
file: Sources/WieldCore/Actions.swift:353

**issue (blocking):** After a `press` that ends through the pointer fallback, `focusBeforePress` becomes nil. The reason is that `clickInstead` returns a `StepOutcome` with no `focusBeforePress` (`ElementReader.swift:462`), and `press()` sets it only when it succeeds (`:905`). A following `type` with no control then calls `waitForNewField(after: nil)`. `hasNewFocusedField` returns true for any focused editable field (`:1002`). So the text goes into the field that held focus before the click, and the `no-new-field` check never fires. This breaks the prompt's rule that a type after a press goes into "the field that the press opened". Via codex.
file: Sources/Wield/Capture/ElementReader.swift:301-302

**issue (blocking):** `lookBlocker` reads `appState.settings.selected?.sendsPictures`, not the `sendsPictures` stored in `taskConnection` (`:122`). The panel's connection menu stays enabled during a task (`ChatView.swift:61-84`). If the user switches connections mid-task, two things go wrong:
- A task on a text-only connection enters `looking`, captures the display, and sends a look turn whose look note says a screenshot is attached. No picture goes with it, and `replyEnded` parses with `picture: nil`. Decision 17 (`6-design.md:880,886`) says this turn must never exist.
- A task on a connection that sends pictures ends as `cannotLook(.connection)` for no reason.

`reportedModels` at `:175` has the same mix-up: it reads the live selection, not the task's connection. Via codex and agy.
file: Sources/Wield/Panel/ChatViewModel.swift:373-377

**issue (blocking):** User input during a loop turn's stream cancels it through `pause()` (`ChatViewModel.swift:264-272`). If the bubble already holds text, `streamReply` keeps it (`:204`) but never calls `replyEnded`, so the reply has no `ActionRun`. On Continue, `PromptComposer.history` adds no run note for that reply. It then appends `lookNote`, "Wield took the steps above." The model reads its partly streamed steps as done when none ran. This breaks the contract at `Actions.swift:758-759`. The trade-off in design decision 12 says a mouse move while Wield thinks pauses the run, so this path is common. `act_interrupt` case c only covers an empty reply. Via agy.
file: Sources/WieldCore/PromptComposer.swift:77-89

**issue (blocking):** If the system-wide hit test fails at the control's centre, `uncoveredCentre` hit-tests only `targets.pid` and forces `pid = targets.pid`. It never reads the window list. Another app's window over the control therefore does not fail the step with `covered`, and the fallback click lands on a window Wield never read. Decision 10 (`6-design.md:786`) requires the topmost-window owner check. `pointRead` keeps that check through `windowListTarget` (`:587-596`), but this path does not. The gate checks only Wield's own windows (`ChatViewModel.swift:512-518`). Via agy.
file: Sources/Wield/Capture/ElementReader.swift:477-484

**suggestion (non-blocking):** `continueRun` does not check for a run still in `.stopping`. If Continue comes before the cancelled `runTask` returns, `chunkEnded` (`:360-363`) calls `loop?.pause(why)` on the new `looking` or `thinking` loop. The loop pauses again without cancelling the new look or stream. Its reply's steps are then silently dropped, because `planArrived` ignores a non-`thinking` phase. Via agy.
file: Sources/Wield/Panel/ChatViewModel.swift:275-281

**suggestion (non-blocking):** The prefix match cannot see two-word labels such as "Check out" or "Sign up and pay". Here "check" and "out" match no list word, so a "Check out" button runs with no ask unless `typedSinceButton` is set. This follows the word list in design decision 7, so it is a gap in the list, not a code deviation. Via agy.
file: Sources/WieldCore/StepRisk.swift:140-144

**suggestion (non-blocking):** Before each character, `InputPoster.type` checks only for a cancel and for a Wield key window. It does not check that the frontmost app is still the target app. If another app takes focus during a long `typeAt` (up to 1,000 characters), the keys go to that app. Design decision 28 asks only for those two checks, so this is a gap in the design. Via agy.
file: Sources/Wield/Act/InputPoster.swift:45-47

**nitpick (non-blocking):** `target(atTopLeft:)` and `focusTarget(in:)` have no callers. `run` uses `pointRead` and the private `focusTarget(of:)`. The private `target(at:)` exists only for `target(atTopLeft:)`.
file: Sources/Wield/Capture/ElementReader.swift:554-573

**nitpick (non-blocking):** `lookAgain` starts `loopTurnWatch` before the 500 ms wait. It does not stop the watch when the look exits early on a cancel or a nil screenshot. A later `streamReply` then stops it and logs a wrong `loop-turn` time. Via agy.
file: Sources/Wield/Panel/ChatViewModel.swift:381-396

### Checks

- `make test`: exit 0, "Test run with 84 tests in 20 suites passed".
- Done criterion "All acceptance tests for every slice pass": partly met. The unit tests pass. The `scripts/verify` scenarios (`act_click_loop`, `act_step_limit`, `act_region_click`, `act_approval`, `act_interrupt`, `act_accessibility_first`) were not run because the host forbids `make verify-app`. Unverified.
- Done criterion "No regressions in existing tests": met for `make test`.
- Done criterion "`make test` and `make verify-app` pass, `make e2e` passes, hand runs in Chrome and Safari": not verified. The host forbids `make verify-app` and `make e2e`, and a reviewer cannot do the hand runs.
- Done criterion "Docs agree with the behavior": met for `AGENTS.md` (Run-click rule gone, new rules at `:164-169`), the `SettingsView.swift` row texts, the `CHANGELOG.md` `### Added` bullets, and the `README.md` monitor line (`:135`) and limit line (`:242`). I did not read `.claude/skills/driving-the-app/SKILL.md`.
- Done criterion "No hook code outside `#if WIELD_TEST_HOOKS`, no new `NSApp.activate`": met for the places I checked (`targetReadDelay`, `buttonFrames`, the probe, the `InputWatcher` debug log). The only `NSApp.activate` is `SettingsView.swift:24`, which is in the settings window and was already there.
- Task signal "text on the fixture cannot remove the ask": in code, `markedByModel` only adds an ask, and `StepRisk` reads labels from Wield's own target read. The skipped cover check (finding 5) is a gap in this.
- Locked tests: the lock source is the acceptance list in `8-plan.md`. No finding needs an edit to a locked test.
- Test quality: `StepRiskTests` gets the typed-then-button flag from a real `TaskLoop`. I did not audit `TaskLoopTests` or `ActionTests` row by row.
- Coverage: read 23 of 38 changed files; not read: README.md (grep only), .claude/skills/driving-the-app/SKILL.md (time), Sources/WieldCore/TextFlattening.swift (small helper), Sources/WieldE2E/main.swift (test driver), Sources/WieldFixture/main.swift (fixture), Tests/EndToEnd/act.html (fixture), Tests/EndToEnd/fixture.html (fixture), Tests/WieldCoreTests/ActionTests.swift (test list only), Tests/WieldCoreTests/CommandConnectionTests.swift (type rename), Tests/WieldCoreTests/OpenAIConnectionTests.swift (type rename), Tests/WieldCoreTests/PromptAndTextTests.swift (time), Tests/WieldCoreTests/TaskLoopTests.swift (test list only), scripts/verify/app.py (cannot run), scripts/verify/harness.py (two lines), scripts/verify/stub-model.py (cannot run); outside the range: none.
- Partial read: in `Sources/Wield/Capture/ElementReader.swift` I read only lines 185-745 and 876-1055 (run, target reads, fallback, press, type).

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 1. Both prompts were capped. The codex prompt held the diffs of `ElementReader.swift`, `Actions.swift`, `StepRisk.swift`, and `PromptComposer.swift` (124,613 bytes). The agy prompt held `StepRisk.swift`, `TaskLoop.swift`, `ChatViewModel.swift`, `InputPoster.swift`, and `InputWatcher.swift` (48,536 bytes). Each prompt named the files it left out. After the pass, `git status` showed no change outside `docs/plans/2026-12-14-act-anywhere-loop/`, and HEAD stayed at `9b7e467`.

#### codex

- Adopted, Blocking: an out-of-range scroll amount traps at `Actions.swift:353`. I reproduced it with a standalone build.
- Adopted, Blocking: the pointer fallback drops the focus read from before the press (`ElementReader.swift:301-302`).
- Adopted, Blocking: the look decision reads the selected connection, not the task's (`ChatViewModel.swift:375`).
- Refuted: an approval that resumes after a press resets the press flag, so the new-field wait is skipped (`ElementReader.swift:220`). Design decision 8 (`6-design.md:723`) accepts this.

#### agy

- Adopted, Blocking: the look decision and the reported-model write use the selected connection (`ChatViewModel.swift:175`, `:375`). This matches the codex claim.
- Adopted, Blocking: a reply cut off by a pause gets the look note with no run note (`PromptComposer.swift:77-89`).
- Adopted, Blocking: the fallback cover check skips the window owner when the system-wide hit test fails (`ElementReader.swift:477-484`).
- Adopted, suggestion: Continue during a run that is still stopping can pause the new turn again (`ChatViewModel.swift:275-281`, `:360-363`).
- Adopted, suggestion: two-word labels such as "Check out" miss the word list (`StepRisk.swift:140-144`).
- Adopted, suggestion: typing does not check that the frontmost app is still the target (`InputPoster.swift:45-47`).
- Adopted, nitpick: the loop-turn stopwatch keeps running after an early look exit (`ChatViewModel.swift:381-396`).
- Refuted: the Wield-window check ignores window order. Design decision 15 (`6-design.md:847-852`) chooses the `NSApp.windows` frame test.
- Refuted: a click or scroll swallows a cancel between its events. Decision 20 (`6-design.md:949`) says a click or scroll that posted its first event finishes.
- Not a branch finding: a send still streams after a cancel during capture. The merge-base `send()` at `6fad36a` already streams after awaiting `contextTask` with no cancel check.
- Unverifiable, not reported: the unicode-string length cut for long characters in `InputPoster.swift:48-54`, held modifier flags on scroll events in `InputPoster.swift:96-103`, and a monitor or hotkey left behind on `deinit`. Checking these needs runtime work.

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] README "Use" steps are out of order
- **What changed:** The range adds steps 6 to 9 to the numbered list in `README.md`.
- **Current docs:** `README.md:56-83`. Step 9 ("While Wield works, moving the pointer...") comes before step 8 ("Wield can also type at the cursor of a field..."). Step 7 also runs very long. It holds the click, ask, approve, screenshot loop, status line and Esc behavior in one item.
- **What's needed:** Put the steps in numeric order. Split step 7 so each item covers one behavior. This follows the writing standards' principle of one idea per unit, and the misordering makes readers lose their place.
- **Suggested location:** `README.md`, the numbered "Use" list.

#### [RECOMMENDED] CHANGELOG entry has a line far over the file's wrap width
- **What changed:** The pause bullet in `## [Unreleased]` is one long line: "...stops Wield's typing between characters. Continue looks at the screen and asks again." The other bullets wrap at about 78 columns.
- **Current docs:** `CHANGELOG.md`, the "Your own pointer or key input outside the panel pauses a task" bullet.
- **What's needed:** Re-wrap the line to match the other bullets.
- **Suggested location:** `CHANGELOG.md`, `## [Unreleased]`.

#### [RECOMMENDED] The new end-to-end page and verifier are not listed in AGENTS.md
- **What changed:** The range adds `Tests/EndToEnd/act.html` and checks in `Sources/WieldE2E/main.swift`. It adds `Sources/Wield/Act/` and the `inputPosting` grant.
- **Current docs:** The `AGENTS.md` Layout section names only `fixture.html` as the page the e2e driver points at. The "End-to-end check" section covers only the original checks. `README.md` does list `Act/` in its architecture notes.
- **What's needed:** Name `act.html` and the new e2e checks in `AGENTS.md`. Add one line for `Sources/Wield/Act`. The e2e section should also say whether the new checks take the pointer for longer than the stated 20 seconds.
- **Suggested location:** `AGENTS.md`, Layout and "End-to-end check".

#### [RECOMMENDED] Two Accessibility-level claims need a check against current behavior
- **What changed:** Two bullets state limits that the code in this range governs. The Status section says "Stop and Esc during a run" is unchecked. The Accessibility bullet says it lets Wield "click and type for you".
- **Current docs:** `README.md:45-48` and `README.md:266`.
- **What's needed:** Confirm the Accessibility bullet. The code adds an `inputPosting` grant, and the skill doc lists it as a separate grant. If it is separate, the README's Permissions section should say so and name where users turn it on. If Accessibility covers it, the skill table row needs no change.
- **Suggested location:** `README.md`, the Permissions section.

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 4     |

### Documentation that is still accurate
- `AGENTS.md` Rules: the new ask, pause and Esc rules match the README rules and the CHANGELOG.
- `README.md`: the Decisions entries for the `<wield_actions>` block and the global monitor, the Known limits additions, and the Status additions.
- `.claude/skills/driving-the-app/SKILL.md`: the new fixture elements, the stub-script model, and the `panel.loop`, `panel.runs` and `panel.buttons` fields.
- `CHANGELOG.md`: the user-visible changes each have a bullet under `[Unreleased]`.

### ux-reviewer

## UX Review

### Project Type
UI (native macOS menu-bar app, AppKit and SwiftUI). It is driven through the hooked build and stub models, not a dev server. No web surface changed, so the browser steps do not apply.

### Environment
- Start command: `make verify-app`. It builds the hooked app, runs the fixture window and stub models, and drives real pointer and key events under `/tmp/wield-desktop.lock`.
- Server URL: none. The stub model is a local port chosen per run.
- Startup time: the full run takes about 92 s. The build and launch took under 10 s.
- Runs read, both at HEAD 9b7e467:
  - Existing run: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T033129Z-9b7e467-app/report.md`
  - My run: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T033448Z-9b7e467-app/report.md`
- Cleanup: the desktop lock is free and no `WieldVerify` process remains. `make verify-app` tears down its own session.

### Results

#### Working
- Point and ask works. The overlay shows. The hover outline and chip name the app and text. A click opens the panel next to the label. The panel header is correct. Focus stays on the fixture the whole time.
- Typing, streaming, and the request contents are correct. The request goes to `/v1/chat/completions` with streaming on and the Keychain bearer key. The system prompt carries the app, the window title, the pointed text, and the act-anywhere instructions.
- The shipped build has no test hooks. All four `shipped_build` checks passed in both runs.
- The first-run flow passed. With no connections, Settings opens.
- The desktop lock held across sessions. A second run was refused with exit 2 and a message naming the holder.
- Most act-loop scenarios passed in both runs: the click loop, the ask-before-send step, the step limit, region click, approval asks and cover, and key and click interrupts. In the existing run, 223 of 224 checks passed. In mine, 194 of 196 passed.

#### Broken
1. **Pointer-move pause is unreliable.** This is the "user input pauses a run" rule in AGENTS.md. My run failed two checks in `act_interrupt`.
   - Reproduction: run `make verify-app`. In `act_interrupt`, a pointer move is made while Wield waits for the second model reply.
   - Check 174, "a pointer move while Wield thinks pauses the run", expected pause `"pointer"`. It observed `{'end': 'done', 'phase': 'ended', 'status': 'Done. Wield took 2 steps.'}`. The move did not pause the run, and the run kept acting.
   - Check 175 then died with `KeyError: 'status.Continue'` at `scripts/verify/app.py:1280`, because no pause card existed.
   - The earlier run at 82e7a18 (`20261215T031752Z`) failed the same check, and 9b7e467 failed it again in my run. The other pause scenarios passed. These include the first-request pointer pause, and the key press and click pauses on the same turn.
   - Cause not found: the app log has no `input-watch` lines, and I did not narrow it down. Candidates are the 3 s stub delay racing the move, or `InputWatcher.pause(for:)` at `Sources/Wield/Act/InputWatcher.swift:40` treating the move as over a Wield window and dropping it.
   - Impact: Wield can keep acting after the user moves the pointer. That is a safety rule, and it fails intermittently.
2. **Screenshot of a dragged region fails its corner check.** This is `drag_region` check 48 in the existing 9b7e467 run (it passed in my run). Wield sent a 864x176 picture, aspect 4.91, which is the right shape and has a magenta centre. The four corners were blue (65,143,248) instead of magenta. The earlier runs at 82e7a18 (`20261215T032424Z` and `20261215T032712Z`) failed the same way. Blue is the selection color, so the capture may include Wield's own drag outline. If so, the model sees Wield's overlay in its picture. A related check, "the screenshot shows the label: its shape and its yellow background" (check 23, bottom corners blue), failed twice at 82e7a18. It passed at HEAD in both runs.
3. **Check 1 report row is wrong.** In the existing run, "Accessibility is on for the hooked Wield" is marked PASS while its observed text says "off. Turn on Wield in System Settings...". The harness records a pass on a line that says the opposite. In my run the check passed with no such text. Later steps drove the app, so Accessibility was likely on, and the observed text is likely stale or a harness bug. I did not confirm this.

#### Could Improve
- The runs at this range are flaky. Of the 9 `app` runs at 0f9f207, 82e7a18, and 9b7e467, three passed and six failed, each failing a different check. A reviewer cannot tell a real regression from a timing failure without reruns. The evidence should record a retry or a stable ordering for the pointer-timing checks.
- `make verify-app` returns `make`'s exit 2 for a failed check. The report's own status is 1. This matches AGENTS.md, so the verdict has to come from `report.md`.
- I captured no screenshots. I did not create a `screenshots/` directory or a manifest. The branch changes UI behavior, but the hooked verifier already writes its own pictures to `build/verify/evidence/.../screens/`. I did not copy them into `docs/plans/`.
- I did not cover the following, per the report's "Not covered": the controls inside Settings, the menu-bar menu, speech input, other displays, and real model providers.

### Summary
The point-and-ask flow and most of the act loop work, but a pointer move can fail to pause a running task, and the dragged-region screenshot sometimes carries Wield's own blue outline; verdict REQUEST CHANGES.

### verifier

## Verification Report

| Check | Command | Result | Time |
|-------|---------|--------|------|
| Format | none configured | SKIP | - |
| Lint | none configured | SKIP | - |
| Python compile | `python3 -m py_compile scripts/verify/*.py` | PASS | 0s |
| Build | `swift build` | PASS | 1s |
| Build (test hooks) | `swift build -Xswiftc -DWIELD_TEST_HOOKS` | PASS | 16s |
| Test | `make test` (`swift test`) | PASS | 14s |
| Release scripts | `make verify-scripts` | PASS | 7s |
| Site | `make verify-site` | PASS | 16s |

Revision: 9b7e467 (review range 6fad36a..9b7e467). Environment: local macOS worktree, zsh.

Evidence:
- `make test`: Swift Testing reports 84 tests in 20 suites passed. The XCTest line "Executed 0 tests" is an empty XCTest run, not a failure. Log: `<scratchpad>/test.log`.
- `make verify-scripts`: 36 passed, 0 failed, 0 blocked. Report: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T033528Z-9b7e467-scripts/report.md`
- `make verify-site`: 43 passed, 0 failed, 0 blocked. Report: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T033536Z-9b7e467-site/report.md`

### Failures

None.

### Skipped
- **Format** — No format config or script in the project.
- **Lint** — No lint config or script in the project.
- **Pointing, overlay label, captured text, chat panel behavior** — Not driven. `make verify-app` and `make e2e` are excluded by this run's instructions (they take the real pointer and keyboard). The 84 unit tests cover `WieldCore` only.

### Notes
- Verdict covers the detected checks above. Behavior in the app (the commits 0f9f207 through 9b7e467 that touch clicking, typing, and key presses) was not exercised on its surface. Run `make verify-app` separately to cover it.

### Verdict: PASS
