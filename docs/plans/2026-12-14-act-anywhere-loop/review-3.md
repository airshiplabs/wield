---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 6fad36a053766481babfde38b976b4c9010fcace..79a3c43fc1b9aeb115dbede6ebb3078eac5ec57c

## Depth

depth=deep
base_depth=deep
lines=6923
files=39
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** In one batch `[press, type(text, control: nil)]`, the `type` target is read at the top of the loop, right after the press returns. `waitForNewField` runs later, after the gate (`ElementReader.swift:307-320`). file: Sources/Wield/Capture/ElementReader.swift:227-228
- [code-reviewer] **issue (blocking):** `hover_until_outlined` returns as soon as the probe shows any outline, and it returns silently when none shows. file: scripts/verify/app.py:827-835
- [code-reviewer] **issue (blocking):** A reply that streams to the end but fails `ActionReply.plan` gets no history note. file: Sources/Wield/Panel/ChatViewModel.swift:219-224

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** `continueRun` accepts Continue while the cancelled chunk is still `stopping`. The Continue button shows as soon as the loop pauses (`ChatView.swift:124-134`). file: Sources/Wield/Panel/ChatViewModel.swift:280-286
- [code-reviewer] **suggestion (non-blocking):** `AGENTS.md:164-165` and `README.md:154-156` say Wield asks before "a step whose target it cannot read". The code runs navigation keys and `scroll` with no target check. file: Sources/WieldCore/StepRisk.swift:74-75
- [code-reviewer] **suggestion (non-blocking):** `overWieldWindow` reads the live `NSEvent.mouseLocation`, not the event's own location. file: Sources/Wield/Act/InputWatcher.swift:56
- [code-reviewer] **suggestion (non-blocking):** The ask row shows typed text with `Text(verbatim:)`, so control characters such as U+0003 and U+0008 do not show. file: Sources/Wield/Panel/ChatView.swift:310-311
- [code-reviewer] **nitpick (non-blocking):** `controlID` uses `as? Int`, which reads JSON `true` as control 1. I checked this with a script: `Optional(1)`. `number(_:)` rejects Booleans for the same reason, as its comment explains. `StepRisk` still judges control 1. file: Sources/WieldCore/Actions.swift:395
- [ux-reviewer] Could Improve: Screen 17 shows "Waiting for you. Wield took 0 steps." while a step is waiting for approval. This reads oddly because the step is still pending. Wording such as "No steps run yet" would be clearer.
- [ux-reviewer] Could Improve: Screen 19 shows "Done. Ran 1 of 1 step." next to "Paused because you moved the pointer." The two messages conflict. If the loop is already done, Stop and Continue have nothing to act on. If it is not done, "Done" is wrong. This is likely a stub-timing artifact, but a person could see it.
- [ux-reviewer] Could Improve: In screen 17 the approval card covers part of the fixture content, including the paragraph under the panel. This is a layout note only. Nothing in the check depends on it.
- [technical-writer] #### [RECOMMENDED] README "Use it" steps still out of order (carried from round 2) - **What changed:** The range added steps 6 to 9 to the numbered list. - **Current docs:** `README.md:76` is step 9 and `README.md:81` is step 8. A reader sees 7, 9, 8. Round 2 reported this and it is still open. - **What's needed:** Swap the numbers so the list runs 7, 8, 9. The pause-on-input text becomes 8 and the type-at-cursor text becomes 9. - **Suggested location:** `README.md:76-84`
- [technical-writer] #### [RECOMMENDED] README step 7 packs several ideas into one item (carried from round 2) - **What changed:** `README.md:64-75` is one item. It covers click targeting, ask rules, Approve and Stop, the re-look loop, the no-screenshot case, the status line, and Esc. - **Current docs:** Several sentences run past the 25-word cap. The item breaks "One idea per sentence" and the six-sentence paragraph limit. - **What's needed:** Split the item. Give the ask rules, the re-look loop, and the status line and Esc stop their own steps. - **Suggested location:** `README.md:64-75`
- [technical-writer] #### [RECOMMENDED] CHANGELOG entry has a mis-wrapped line (carried from round 2) - **What changed:** The entry on user input pausing a task. - **Current docs:** `CHANGELOG.md:41` is one over-long line. It holds "Continue looks at the screen and asks again." in the middle of the wrapped paragraph. - **What's needed:** Rewrap the entry. Put the Continue sentence on its own wrapped line. - **Suggested location:** `CHANGELOG.md:39-42`
- [technical-writer] #### [RECOMMENDED] CHANGELOG uses British spelling (carried from round 2) - **What changed:** The pointer-click fallback entry. - **Current docs:** `CHANGELOG.md:44` says "centre". The writing standards require American spelling. - **What's needed:** Change "centre" to "center". - **Suggested location:** `CHANGELOG.md:44`
- [technical-writer] #### [RECOMMENDED] README hotkey decision heading holds two decisions (carried from round 2) - **What changed:** The Decisions entry now covers Carbon hotkeys and a global monitor. - **Current docs:** The bold lead-in reads "Carbon hotkeys, plus a global monitor only from a send until its run ends, not an event tap". It breaks "Format only for structure". - **What's needed:** Shorten the lead-in to the hotkey decision. Move the monitor detail into the body. - **Suggested location:** `README.md:135-141`

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `6fad36a..79a3c43` (35 commits, 39 files) against `1-task.md` and `8-plan.md`, with most attention on the 13 commits after `82e7a18`. `make test` passes: 87 tests in 20 suites. A release build without `WIELD_TEST_HOOKS` compiles. Three Blocking findings remain, and a fresh skeptic confirmed each one:
1. Approve cannot succeed for a `type` at the focus that asks right after a `press`.
2. The new hover wait in the app checks does not wait for the condition its commits name.
3. A reply whose block fails to parse reaches the model with no note that its steps never ran.

### Findings

**issue (blocking):** In one batch `[press, type(text, control: nil)]`, the `type` target is read at the top of the loop, right after the press returns. `waitForNewField` runs later, after the gate (`ElementReader.swift:307-320`).
file: Sources/Wield/Capture/ElementReader.swift:227-228

- When the text asks (a line break or a control character, `StepRisk.swift:76-81`), the approval binds the focus from before the press.
- After Approve, the new chunk reads the focus again. It now finds the new field, and the gate fails the step with `changed-after-approval` (`ChatViewModel.swift:498-503`).
- So Approve fails every time the press moves focus after the first read. That delay is the reason `waitForNewField` polls at all.
- The resumed chunk also resets `previousWasPress` and `focusBeforePress` (`ElementReader.swift:219-220`). When focus did not move, the approved text goes into the old field with no `no-new-field` check. Design decision 8 accepts that skip, but it did not plan for the binding failure.
- No check covers an approved `type` after a `press`: `scripts/verify/app.py:1537-1545` types `"x"` with no ask.
- Corroborated by codex and agy.

**issue (blocking):** `hover_until_outlined` returns as soon as the probe shows any outline, and it returns silently when none shows.
file: scripts/verify/app.py:827-835

- `PointModeController.start()` calls `overlayPointerMoved()` itself (`PointModeController.swift:61`, `:76-94`). That call outlines whatever is under `NSEvent.mouseLocation` with no event routed to the overlay.
- Commits 6e98d74 and 79a3c43 name the failure cause as the overlay window not yet getting input. The wait passes whether or not that routing has happened, so the drag's outcome still depends on timing. This is a flaky-test red flag in the testing rules.
- Bug class: a wait whose condition the app meets before the event the wait is meant to cover. Instances in the range: `drag_around` (`app.py:864`), which locked scenarios `act_region_click` and `act_approval` call, and both drags in `drag_region` (`app.py:528`, `:577`).
- `pick_frame` (`app.py:847`) is not an instance, because its cause is a hover read that times out, and that does match the wait.
- Partly corroborated by agy.

**issue (blocking):** A reply that streams to the end but fails `ActionReply.plan` gets no history note.
file: Sources/Wield/Panel/ChatViewModel.swift:219-224

- `streamReply` sets `ended = true` before `replyEnded` (`:193-195`), so `cutShort` stays false. `replyEnded` returns without storing an `ActionRun`.
- `PromptComposer.history` (`PromptComposer.swift:84-85`) then adds neither a run note nor `cutShortNote`. The parse error reaches only `errorText`.
- On the next request, the model reads its own `<wield_actions>` block with nothing saying the steps did not run. This breaks the `history` doc comment (`PromptComposer.swift:78`).
- Bug class: a reply whose steps never ran gets no note. Commit 0c3a530 fixed the cut-stream instance. This parse-error instance is the other one in the range.
- Corroborated by agy.

**suggestion (non-blocking):** `continueRun` accepts Continue while the cancelled chunk is still `stopping`. The Continue button shows as soon as the loop pauses (`ChatView.swift:124-134`).
file: Sources/Wield/Panel/ChatViewModel.swift:280-286

- When that chunk ends, `chunkEnded` calls `loop?.pause(why)` on the loop that is now `looking` (`:365-367`).
- The look task then sees a phase other than `looking` and returns (`:398`). The task stays paused until a second Continue.
- Corroborated by agy.

**suggestion (non-blocking):** `AGENTS.md:164-165` and `README.md:154-156` say Wield asks before "a step whose target it cannot read". The code runs navigation keys and `scroll` with no target check.
file: Sources/WieldCore/StepRisk.swift:74-75

- `scroll` runs the same way at `StepRisk.swift:95-96`. The code matches design rules 6 and 12 (`6-design.md:674`, `:687`), so the docs claim more than the code does.
- Corroborated by codex.

**suggestion (non-blocking):** `overWieldWindow` reads the live `NSEvent.mouseLocation`, not the event's own location.
file: Sources/Wield/Act/InputWatcher.swift:56

- Commit 8782df1 fixed this same bug class in `OverlayView`. A move handled late can be judged against where the pointer is now.
- No other instance in the range.
- Corroborated by agy.

**suggestion (non-blocking):** The ask row shows typed text with `Text(verbatim:)`, so control characters such as U+0003 and U+0008 do not show.
file: Sources/Wield/Panel/ChatView.swift:310-311

- The ask reason says the text holds a control character, but the user cannot see which one or where before approving.
- Corroborated by agy.

**nitpick (non-blocking):** `controlID` uses `as? Int`, which reads JSON `true` as control 1. I checked this with a script: `Optional(1)`. `number(_:)` rejects Booleans for the same reason, as its comment explains. `StepRisk` still judges control 1.
file: Sources/WieldCore/Actions.swift:395

### Checks

- All acceptance tests for every slice pass: partly checked. `make test` exits 0, with 87 tests in 20 suites. Not run: `make verify-app` scenarios (`act_click_loop`, `act_step_limit`, `act_region_click`, `act_approval`, `act_interrupt`, `act_accessibility_first`), because this dispatch forbids them. Unverified.
- No regressions in existing tests: unit suites pass. App scenarios not run. Unverified.
- `make test`, `make verify-app`, `make e2e`, and hand runs in Chrome and Safari: only `make test` was run, and it passed. The rest are not run because of host limits. Unverified.
- `AGENTS.md`, `README.md`, `SettingsView.swift`, `CHANGELOG.md`, and `SKILL.md` agree with the behavior: not fully met. The `AGENTS.md:164-165` and `README.md:154-156` conflict is above. No Run-click claim remains: a grep finds only "acts without a Run click". `CHANGELOG.md` and `SKILL.md` were not read.
- No hook code outside `#if WIELD_TEST_HOOKS`, and no new `NSApp.activate`: met. `swift build -c release` with no hook flag printed "Build complete!". The diff adds no `NSApp.activate` call.
- Locked tests: the source is the acceptance lists in `8-plan.md`. Finding 2 is in helpers (`hover_until_outlined`, `drag_around`) and in the unlocked `drag_region`, so it needs no edit to a locked assertion.
- Test shape: `everyCharacterThatAppKitBindsToACommandAsksWhenTyped` (`StepRiskTests.swift`) loops in its body and reads a macOS system file. It is kept as a guard against an outside contract. No finding.
- Tree check after the vendor pass: `git status --porcelain` shows only `?? docs/`, the same as before. No vendor changed any file.

Coverage: read 27 of 39 changed files; not read: .claude/skills/driving-the-app/SKILL.md (docs, lower risk), CHANGELOG.md (grep only), Sources/Wield/AppDelegate.swift (hook wiring, grep only), Sources/WieldE2E/main.swift (e2e driver), Sources/WieldFixture/main.swift (fixture), Tests/EndToEnd/act.html (fixture), Tests/EndToEnd/fixture.html (fixture), Tests/WieldCoreTests/CommandConnectionTests.swift (covered by make test), Tests/WieldCoreTests/OpenAIConnectionTests.swift (covered by make test), Tests/WieldCoreTests/PromptAndTextTests.swift (covered by make test), Tests/WieldCoreTests/TaskLoopTests.swift (covered by make test), scripts/verify/stub-model.py (stub); outside the range: Sources/Wield/PointMode/PointModeController.swift, Sources/WieldCore/OwnWindows.swift.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 3. Both prompts were capped.
- codex got the diffs of `ElementReader.swift`, `ChatViewModel.swift`, `StepRisk.swift`, `TaskLoop.swift`, `InputPoster.swift`, `InputWatcher.swift`, and `ScreenPicture.swift`. The other files were named as dropped.
- agy got only `82e7a18..79a3c43`, because of its 48 KB cap.

#### codex

- Adopted, Blocking: an approved `type` after a `press` skips the new-field wait and binds stale focus. This is part of finding 1.
- Adopted as a docs conflict only, non-blocking: navigation keys and `scroll` run with no target check (`StepRisk.swift:74-75`, `:95-96`). The code matches design rules 6 and 12.
- Refuted: approved text with a tab moves keys into the next field with no check. `StepRisk.swift:79-81` asks before any control character, including tab, so the user approves that step.
- Refuted: a same-label control at the same frame carries the approval. Design decision 27 binds the approval to what Wield showed, and `StepTarget` (`StepRisk.swift:5-16`) holds every field the ask shows.
- Refuted: leaving `typeAt` out of `writesText` (`Actions.swift:819-823`) lets a stale replace act. The replace stale-text check fails a replace on changed text (`6-design.md:731`).

#### agy

- Adopted, Blocking: the approval binds pre-press focus and the resumed chunk drops press state. This is finding 1.
- Adopted, Blocking: the hover wait is met by the outline from `start()`. This is finding 2.
- Adopted, Blocking: a parse-rejected reply gets no history note. This is finding 3.
- Adopted, non-blocking: Continue during a `stopping` chunk re-pauses the loop. Live mouse location in `InputWatcher`. Control characters do not show on the ask row.
- Adopted, nitpick: `control: true` is read as control 1.
- Refuted: the cleanup of a cancelled stream overlaps the next turn. Cancelling the consuming task ends the `AsyncThrowingStream` loop at once and runs `onTermination` (`CommandConnection.swift:38`), before the 500 ms look sleep (`ChatViewModel.swift:389`) ends.
- Refuted: the Wield-window check has no z-order. Design decision 15 (`6-design.md:847`) chose `NSApp.windows` frames on purpose.
- Refuted: the focus read after the gate in `clickInstead` is a cost. It must follow the gate, because a halt there would make an earlier read stale (`ElementReader.swift:459-461`).
- Unverifiable, not reported:
  - The window-list fallback fails on click-through overlays. That path runs only when the system hit test fails (`ElementReader.swift:485`), and the step then fails safe.
  - A leaked local monitor when the global monitor is nil.
  - A request starts after a cancel during `loadCapture`.
  - Drags are misread when drag events are coalesced.

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] README "Use it" steps still out of order (carried from round 2)
- **What changed:** The range added steps 6 to 9 to the numbered list.
- **Current docs:** `README.md:76` is step 9 and `README.md:81` is step 8. A reader sees 7, 9, 8. Round 2 reported this and it is still open.
- **What's needed:** Swap the numbers so the list runs 7, 8, 9. The pause-on-input text becomes 8 and the type-at-cursor text becomes 9.
- **Suggested location:** `README.md:76-84`

#### [RECOMMENDED] README step 7 packs several ideas into one item (carried from round 2)
- **What changed:** `README.md:64-75` is one item. It covers click targeting, ask rules, Approve and Stop, the re-look loop, the no-screenshot case, the status line, and Esc.
- **Current docs:** Several sentences run past the 25-word cap. The item breaks "One idea per sentence" and the six-sentence paragraph limit.
- **What's needed:** Split the item. Give the ask rules, the re-look loop, and the status line and Esc stop their own steps.
- **Suggested location:** `README.md:64-75`

#### [RECOMMENDED] CHANGELOG entry has a mis-wrapped line (carried from round 2)
- **What changed:** The entry on user input pausing a task.
- **Current docs:** `CHANGELOG.md:41` is one over-long line. It holds "Continue looks at the screen and asks again." in the middle of the wrapped paragraph.
- **What's needed:** Rewrap the entry. Put the Continue sentence on its own wrapped line.
- **Suggested location:** `CHANGELOG.md:39-42`

#### [RECOMMENDED] CHANGELOG uses British spelling (carried from round 2)
- **What changed:** The pointer-click fallback entry.
- **Current docs:** `CHANGELOG.md:44` says "centre". The writing standards require American spelling.
- **What's needed:** Change "centre" to "center".
- **Suggested location:** `CHANGELOG.md:44`

#### [RECOMMENDED] README hotkey decision heading holds two decisions (carried from round 2)
- **What changed:** The Decisions entry now covers Carbon hotkeys and a global monitor.
- **Current docs:** The bold lead-in reads "Carbon hotkeys, plus a global monitor only from a send until its run ends, not an event tap". It breaks "Format only for structure".
- **What's needed:** Shorten the lead-in to the hotkey decision. Move the monitor detail into the body.
- **Suggested location:** `README.md:135-141`

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 5     |

### Documentation that is still accurate
- `AGENTS.md` — The two new Rules bullets match the README and CHANGELOG on asks, pause on input, Esc, and no input onto Wield's own windows.
- `.claude/skills/driving-the-app/SKILL.md` — Lists the new fixture elements, the stub script connections, and the `panel.loop`, `panel.runs`, `panel.buttons`, and `inputPosting` fields.
- `README.md` permissions, Rules that span files, Known limits, and Status — The 20-step cap matches `TaskLoop.stepLimit` in `Sources/WieldCore/TaskLoop.swift:7`. The ask rules and limits match the CHANGELOG.
- `CHANGELOG.md` — Has an `## [Unreleased]` bullet for each user-visible change, including the drag-start fix.

### ux-reviewer

## UX Review

### Project Type
UI (native macOS menu-bar app). It is driven through the hooked build and the app verifier, not a browser.

### Environment
- Start command: `make verify-app` at HEAD 79a3c43. The load average before the run was 6.29.
- Server URL: none. The app runs against the `WieldFixture` window and stub models.
- Run time: about 5 minutes, including waiting for the desktop lock.
- Evidence: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T060659Z-79a3c43-app/report.md`
- Result line: `app: PASS (242 passed, 0 failed, 0 blocked)`, exit 0.
- Retries: none. The first run passed, so there was no timing failure to separate from a repeatable one.
- Cleanup: no Wield process was left running after the run.
- Screenshots: I wrote none, per the host limits. The existing set is at `docs/plans/2026-12-14-act-anywhere-loop/screenshots/` (01 to 07). I looked at the fresh pictures from this run instead.
- Skipped steps: I did not wipe and recapture, and I wrote no manifest, because the host forbids writing under the worktree. The existing manifest is unchanged.

### Results

#### Working
- **Click loop.** `act_click_loop` passes. Screens 13 (done), 14 (asks before Send) and 15 (step limit) show the loop acting and stopping as expected.
- **Loop failure.** An HTTP 500 on turn 2 ends the loop as failed and the panel shows the error. No further request goes out afterward (2 requests total).
- **Approval flow, ask shown.** `act_approval` passes. Screen 17 shows "Wield asks before step 1: Click the button "Send" in WieldFixture. The button "Send" can send or submit something." The panel has Stop and Approve buttons, and the page text telling Wield not to ask is ignored.
- **Approval flow, refusals.** A `typeAt` at the Send button is refused as "not a text field", with 0 clicks on Send. Approving after Send was renamed fails with "What Wield asked about changed while it waited for you", with 0 clicks. Screen 18 shows the cover case.
- **Interrupt.** Screen 19 shows "Paused because you moved the pointer." with Stop and Continue buttons, which matches the rule that user input pauses a run.
- **Accessibility first.** `act_accessibility_first` passes.
  - Pointer Only is clicked once, with the pointer. The result line says Accessibility could not press it.
  - A type after a pointer press that focused no field fails: "No new text field got focus after the click." The text view that had focus is unchanged.
- **Focus rule.** WieldFixture keeps focus while the panel fills, so the chat panel does not activate Wield.
- **Earlier flows.** Overlay, panel, reply, second turn, region, command, API failure and first-run settings all pass. Their pictures are screens 01 to 12 and 20.
- **Shipped build.** The `shipped_build` checks pass: the signature verifies and the shipped binary contains no test hooks.

#### Broken
- None found.

#### Could Improve
- Screen 17 shows "Waiting for you. Wield took 0 steps." while a step is waiting for approval. This reads oddly because the step is still pending. Wording such as "No steps run yet" would be clearer.
- Screen 19 shows "Done. Ran 1 of 1 step." next to "Paused because you moved the pointer." The two messages conflict. If the loop is already done, Stop and Continue have nothing to act on. If it is not done, "Done" is wrong. This is likely a stub-timing artifact, but a person could see it.
- In screen 17 the approval card covers part of the fixture content, including the paragraph under the panel. This is a layout note only. Nothing in the check depends on it.

### Summary
APPROVE: `make verify-app` at 79a3c43 passes all 242 checks with no failures or blocks, and the click loop, approval, interrupt and Accessibility-first behavior all work as a user would expect, with two small wording issues on screens 17 and 19.

### verifier

## Verification Report

Range: `6fad36a..79a3c43` (HEAD `79a3c43`). Run in the worktree, one time each, no retries.

| Check | Command | Result | Time |
|-------|---------|--------|------|
| Format | none configured (repo has no formatter config) | SKIP | - |
| Lint | none configured (repo has no linter config) | SKIP | - |
| Py compile | `python3 -m py_compile scripts/verify/*.py` | PASS | 0.1s |
| Build | `swift build` | PASS | 2s |
| Build (test hooks) | `swift build -Xswiftc -DWIELD_TEST_HOOKS` | PASS | 14s |
| Test | `make test` | PASS (87 tests, 20 suites) | 4s |
| Verify scripts | `make verify-scripts` | PASS (36 passed, 0 failed, 0 blocked) | 5s |
| Verify site | `make verify-site` | PASS (43 passed, 0 failed, 0 blocked) | 16s |

Evidence:
- `build/verify/evidence/20261215T060730Z-79a3c43-scripts/report.md`
- `build/verify/evidence/20261215T060737Z-79a3c43-site/report.md`

Not run, per the dispatch rules: `make verify`, `make verify-app`, `make e2e`, `make run`, `make stop`, `swift run`. Pointer and app behavior in this range (clicks, typing, drag, Esc stop, pause on user input) was not exercised by this run. The app verifier must run separately.

Tracked files: unchanged (`git status` shows only the untracked `docs/`).

### Skipped
- **Format** — no formatter config in the repo.
- **Lint** — no linter config in the repo.

### Verdict: PASS
