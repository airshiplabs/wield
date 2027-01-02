---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 6fad36a053766481babfde38b976b4c9010fcace..26f79942e5160e9f3a3a98151cb35fb6a0b82789

## Depth

depth=deep
base_depth=deep
lines=7217
files=40
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** Continue accepts a click before the cancelled chunk has ended. The end of that chunk then pauses the resumed loop again. file: Sources/Wield/Panel/ChatViewModel.swift:287

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** The ask reason puts the full screen label into the panel without a length cap. `typeAtRefusal` cuts the label to `PointControl.labelLimit` (`:127`), but this line does not. file: Sources/WieldCore/StepRisk.swift:150
- [code-reviewer] **suggestion (non-blocking):** `controlID` reads a JSON `true` as control 1. file: Sources/WieldCore/Actions.swift:403
- [code-reviewer] **suggestion (non-blocking):** For a paused run, the summary drops the failure reason. The history note drops it for paused and user-stopped runs. file: Sources/WieldCore/Actions.swift:760
- [code-reviewer] **suggestion (non-blocking):** The text checks for `replace` are weak in two cases. file: Sources/Wield/Capture/ElementReader.swift:1100
- [code-reviewer] **suggestion (non-blocking):** Typing checks only Stop and Wield's key windows between characters. A page that moves focus to a password field after the first key gets the rest of the text there. file: Sources/Wield/Act/InputPoster.swift:46
- [code-reviewer] **suggestion (non-blocking):** Commit 8782df1 changes the point where a drag starts. AGENTS.md says a change to pointing "gets a case in `Tests/EndToEnd/fixture.html` and a check in `Sources/WieldE2E/main.swift`". This commit adds neither. file: Sources/Wield/PointMode/OverlayWindow.swift:183
- [code-reviewer] **nitpick (non-blocking):** A scroll line has no preposition when the target has a kind and a label. For example: "Scroll down 5 lines the text area "Message" in Mail." file: Sources/WieldCore/Actions.swift:197
- [code-reviewer] **nitpick (non-blocking):** While a run waits at an ask, the step row and the ask row name the step differently. The step row shows the raw point ("Click at 380, 239."). The ask row names the control. file: Sources/WieldCore/Actions.swift:708
- [code-reviewer] **nitpick (non-blocking):** `outcome(of:)` splits labels at characters that are not letters or digits, including zero-width format characters such as U+200B. So a label such as "Se\u{200B}nd" looks like "Send" on screen but matches no word in the list. file: Sources/WieldCore/StepRisk.swift:157
- [ux-reviewer] Could Improve: In `screens/19-interrupt-paused.png`, the step list says "Done. Ran 1 of 1 step." while the footer says "Paused because you moved the pointer" and offers Continue. The wording is contradictory, because there is nothing left to continue. I did not check this against merge-base 6fad36a.
- [ux-reviewer] Could Improve: In `report.md`, check 1 ("Accessibility is on", row 259 too) shows "off. Turn on Wield…" in the Observed column, yet the result is PASS. Later pointer checks pass, so Accessibility was on. The harness prints its failure message as the observed value on a passing row (`scripts/verify/app.py:1779-1780`). This is harness display only.
- [ux-reviewer] Could Improve: In `report.md`, check 17 ("the stub model received a request") shows Observed "none" but passes. It looks like the same display quirk.
- [ux-reviewer] Could Improve: The run reports `1 uncommitted paths`, which is the untracked `docs/`.
- [technical-writer] #### [RECOMMENDED] README steps 8 and 9 are out of order - **What changed:** The branch added steps 6 to 9 to "Point at something" in `README.md`. - **Current docs:** `README.md` lists step 9 ("While Wield works, moving the pointer...") before step 8 ("Wield can also type at the cursor..."). The step text sits at about lines 59-83 of the new file. - **What's needed:** Put the steps in numeric order. A reader following the steps meets 9 before 8. This breaks the writing standard "Format only for structure", because the list order no longer matches its numbers. - **Suggested location:** `README.md`, "Point at something" list.
- [technical-writer] #### [RECOMMENDED] README step 7 is too long for one step - **What changed:** Step 7 now covers clicks, asks, Approve and Stop, the step-changed refusal, the screenshot loop, the no-Screen-Recording case, the status line, and Esc. - **Current docs:** `README.md` step 7 holds more than six sentences and several ideas. - **What's needed:** Split it. The writing standards cap a paragraph at six sentences and one topic. Candidates for their own steps are the ask and Approve behavior, and the repeat-until-done loop. The step also says "Wield takes a new screenshot... and asks the model again", which the later pause step restates. - **Suggested location:** `README.md`, "Point at something".
- [technical-writer] #### [RECOMMENDED] The driving-the-app fixture list is hard to read - **What changed:** The `wieldctl fixture` element list in `.claude/skills/driving-the-app/SKILL.md` grew from 6 to about 14 items. It runs in one sentence, with a misplaced "and `slider`" and a doubled "and ... and" after `cover`. It also states the clicks counter in a line broken mid-sentence. - **Current docs:** `.claude/skills/driving-the-app/SKILL.md`, the "WieldFixture" bullet. - **What's needed:** Turn the elements into a short sub-list or table with one item per line. This follows the writing standards rule "One idea per sentence" and its 25-word sentence cap. As written, an agent cannot find a given element quickly. - **Suggested location:** `.claude/skills/driving-the-app/SKILL.md`.
- [technical-writer] #### [RECOMMENDED] CHANGELOG has a malformed line and a mixed topic - **What changed:** The entry "Your own pointer or key input outside the panel pauses a task..." was added to `CHANGELOG.md`. - **Current docs:** The line "...between characters. Continue looks at the screen and asks again." runs past the wrap width. The same entry also holds the "Wield never clicks on its own windows" rule, so it covers two topics. - **What's needed:** Rewrap the line and split the entry in two. Name the violated principle, "one idea per sentence". - **Suggested location:** `CHANGELOG.md`, `## [Unreleased]`.
- [technical-writer] #### [RECOMMENDED] README "Not checked" and "Status" claims cannot be verified from the diff - **What changed:** `README.md` Status says Stop and Esc during a run are "not checked yet". The branch adds `scripts/verify/app.py` coverage (981 lines changed) and a `panel.loop` / `end` state in `driving-the-app`. - **Current docs:** `README.md` Status section. - **What's needed:** Compare the Status list with what `make verify-app` now covers. Remove or update any item the verifiers check (Stop, Esc, pause, and the `stub-script` loop). I did not run the verifiers, so I could not tell which are covered. A stale "not checked" list understates what is checked. - **Suggested location:** `README.md`, "Status".

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `6fad36a..26f7994`: the 11 commits of draft PR #31 and the 27 commits of this topic. I judged them against `1-task.md` and `8-plan.md`. The verdict is REQUEST CHANGES for one blocking defect. If the user clicks Continue while the cancelled chunk is still running, the old chunk's end pauses the loop again. In the slow case the next batch then runs with Esc and the input watcher released. `make test` passes. I did not run `make verify-app` or `make e2e`, because the host limits forbid them.

### Findings

**issue (blocking):** Continue accepts a click before the cancelled chunk has ended. The end of that chunk then pauses the resumed loop again.
file: Sources/Wield/Panel/ChatViewModel.swift:287
- `pause(_:)` (`:276-284`) cancels `runTask` and moves the run to `.stopping(.paused)`.
- The step in flight finishes first, because `onQueue` (`ElementReader.swift:754-758`) cannot be cancelled.
- The status row shows Continue as soon as `loop.phase` is `.paused` (`ChatView.swift:124-129`). `continueRun()` checks only the loop phase. It does not check for a `.stopping` run.
- When the old task ends, `chunkEnded` (`:376-379`) calls `loop?.pause(why)` on the resumed loop. `TaskLoop.pause` (`TaskLoop.swift:130-135`) accepts that from `looking`, `thinking`, or `acting`.

The result is that the Continue is lost, and `planArrived` drops the reply that the Continue started. An app can be slow to answer Accessibility (AX) calls. If the old AX call lasts longer than the 500 ms look plus the model reply, `runBatch` starts a new batch, and then the old chunk sets the loop to `paused`. The new batch keeps running with `holdsEsc` and `watchesInput` false. This breaks the AGENTS.md rule "User input outside the panel pauses a run, Esc stops it."

Two ways to fix it:
- Keep Continue off until no run is `.stopping`.
- Or apply the `.stopped(.paused)` branch only to pauses the chunk raised itself (`wieldWindow`, `wieldHasKeys`).

Class: a cancelled task changes the state of a newer loop turn. One other instance: the end of `streamReply` (`:210-216`) sets `isStreaming = false` and clears `loopTurnWatch` after a cancel. It does this even when a new turn has started. A fresh skeptic confirmed the claim. Codex reported the same defect independently (corroboration).

**suggestion (non-blocking):** The ask reason puts the full screen label into the panel without a length cap. `typeAtRefusal` cuts the label to `PointControl.labelLimit` (`:127`), but this line does not.
file: Sources/WieldCore/StepRisk.swift:150
`describeTarget` (`ElementReader.swift:646`) and `controlTarget` (`:668`) supply the label with no limit. The ask `Text` in `ChatView.swift:277` has no `lineLimit`. So a web page can fill the ask row with its own text. Found via agy and confirmed.

**suggestion (non-blocking):** `controlID` reads a JSON `true` as control 1.
file: Sources/WieldCore/Actions.swift:403
`number(_:)` (`:387-394`) rejects Booleans, but `entry["control"] as? Int` accepts them. I checked this with a Swift script: `{"control":true}` gives `Optional(1)`. The gate still judges control 1 by its real target, so no ask is lost. Found via agy.

**suggestion (non-blocking):** For a paused run, the summary drops the failure reason. The history note drops it for paused and user-stopped runs.
file: Sources/WieldCore/Actions.swift:760
`record` accepts `.failed` while the run is `.stopping` (`:684`, `:805-809`). After that, `.stopped(.paused)` (`:760-762`) and the history note branches for `.stopped(.user)` and `.stopped(.paused)` (`:773-778`) show no failure. The user and the model do not learn why the step failed. Found via agy.

**suggestion (non-blocking):** The text checks for `replace` are weak in two cases.
file: Sources/Wield/Capture/ElementReader.swift:1100
- A `replace` with text equal to `edit.original` reports done without reading the field. It does this even when the field changed after capture.
- When the captured edit range is empty, `units(of:in:)` returns an empty slice for any current value (`:1105-1107`). So text that autofill added after capture passes the stale check, and the write is put next to that text.

Both found via codex.

**suggestion (non-blocking):** Typing checks only Stop and Wield's key windows between characters. A page that moves focus to a password field after the first key gets the rest of the text there.
file: Sources/Wield/Act/InputPoster.swift:46
The refusal for a password field in `typeAtRefusal` runs once, before the click. Found via codex.

**suggestion (non-blocking):** Commit 8782df1 changes the point where a drag starts. AGENTS.md says a change to pointing "gets a case in `Tests/EndToEnd/fixture.html` and a check in `Sources/WieldE2E/main.swift`". This commit adds neither.
file: Sources/Wield/PointMode/OverlayWindow.swift:183
`drag_region` in `scripts/verify/app.py` reproduces the bug with `mainBusySeconds`. `make e2e` uses a build with no test hooks, so it cannot block the main thread. The PR must say why there is no e2e case.

**nitpick (non-blocking):** A scroll line has no preposition when the target has a kind and a label. For example: "Scroll down 5 lines the text area "Message" in Mail."
file: Sources/WieldCore/Actions.swift:197
`place(_:target:)` (`:204`) returns "the <noun> ..." with no "at" or "in". `typeAt` handles this case (`:191`). No test covers scroll wording. Found via agy.

**nitpick (non-blocking):** While a run waits at an ask, the step row and the ask row name the step differently. The step row shows the raw point ("Click at 380, 239."). The ask row names the control.
file: Sources/WieldCore/Actions.swift:708
`chunkEnded(halt: .ask)` keeps the target only in the `waiting` phase and never calls `setTarget`. `ChatView.swift:309` reads `run.targets[index]`. Found via agy.

**nitpick (non-blocking):** `outcome(of:)` splits labels at characters that are not letters or digits, including zero-width format characters such as U+200B. So a label such as "Se\u{200B}nd" looks like "Send" on screen but matches no word in the list.
file: Sources/WieldCore/StepRisk.swift:157
Impact is low: a page can already give a send button a word that is not on the list. Found via agy.

### Checks

- `make test`: exit 0. "Test run with 92 tests in 21 suites passed after 1.048 seconds."
- Done criterion "All acceptance tests for every slice pass": not verified. The unit tests pass. I did not run the `scripts/verify` scenarios `act_click_loop`, `act_step_limit`, `act_region_click`, `act_approval`, `act_interrupt`, and `act_accessibility_first`, because the host limits forbid `make verify-app`. All 6 exist and are registered in `SCENARIOS` (`app.py:1714-1721`).
- Done criterion "No regressions in existing tests": met for unit tests (`make test` passes).
- Done criterion "`make test` and `make verify-app` pass, `make e2e` passes, hand runs in Chrome and Safari": `make test` is met. `make verify-app`, `make e2e`, and the hand runs are not verified (host limits).
- Done criterion "AGENTS.md, README.md, SettingsView.swift, CHANGELOG.md, and SKILL.md agree": met for AGENTS.md (`:164-169`), README.md (`:154`), SettingsView.swift (`:38`, `:47`), and CHANGELOG.md. A grep found no remaining Run-click or Cancel text. I did not read SKILL.md in full.
- Done criterion "No hook code outside `#if WIELD_TEST_HOOKS`, no new `NSApp.activate`": met. `targetReadDelay` (`ElementReader.swift:112-120`, `:255-258`) and the `AppDelegate` control commands (`:238-365`) are inside the guard. The only added `NSApp.activate` text is a comment (`ChatPanel.swift`).
- Task done criterion "A draft PR with a hand-run test plan": not checked. It is outside this range.
- Locked tests: all 14 acceptance tests named in `8-plan.md` exist. These are the 6 above plus `coordinateStepsBecomeScreenPointsOrSayWhyNot`, `theFirstMatchingRuleDecidesEachStep`, `eachEventMovesEachPhaseToThePhaseInTheTable`, `eachPhaseShowsItsStatusLineAndInputFlags`, `anApprovalCoversOneStepAndTheTargetWieldShowed`, and `eachKeyPostsItsMacOSKeyCode`. No finding needs a locked test edited.
- Test review: `everyCharacterThatAppKitBindsToACommandAsksWhenTyped` (`StepRiskTests.swift:260`) reads the system `StandardKeyBinding.dict` and loops in the test body. The retention bar keeps it, because it guards a contract outside the code (AppKit's key bindings). No flag.
- Tree check after the cross-model pass: the worktree shows only the `?? docs/` entry that was there before the pass. HEAD is still `26f79942e5160e9f3a3a98151cb35fb6a0b82789`. The vendors ran on a `git archive` copy in the scratchpad, and `diff -rq` against a fresh copy shows no change.

Coverage: read 27 of 40 changed files; not read: README.md (grep only), .claude/skills/driving-the-app/SKILL.md (grep only), Sources/WieldE2E/main.swift (grep only), Sources/WieldFixture/main.swift (26f7994 hunk only), Tests/EndToEnd/act.html (small fixture), Tests/WieldCoreTests/ActionTests.swift (run by make test), Tests/WieldCoreTests/TaskLoopTests.swift (run by make test), Tests/WieldCoreTests/PromptAndTextTests.swift (run by make test), Tests/WieldCoreTests/OpenAIConnectionTests.swift (run by make test), Tests/WieldCoreTests/CommandConnectionTests.swift (run by make test), scripts/verify/app.py (grep only, cannot run here), scripts/verify/harness.py (cannot run here), scripts/verify/stub-model.py (cannot run here); outside the range: none.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

**Round 4**

Both prompts were capped. The codex prompt (117,148 bytes) held ElementReader.swift, ChatViewModel.swift, StepRisk.swift, TaskLoop.swift, InputPoster.swift, and InputWatcher.swift. The agy prompt (48,000 bytes) held Actions.swift and StepRisk.swift. Each prompt named the files it left out. Both vendors ran on a scratchpad snapshot of the head commit, not in the worktree.

#### codex

- Adopted, blocking (corroboration): Continue during a cancelled chunk returns the loop to paused (`ChatViewModel.swift:287`, `:376-379`). This matches my own finding.
- Adopted, suggestion: replace with unchanged text reports done without reading the field (`ElementReader.swift:1100`).
- Adopted, suggestion: an empty edit range passes the stale check for any current value (`ElementReader.swift:1105-1107`).
- Adopted, suggestion: focus that moves to a password field during typing is not checked (`InputPoster.swift:46-47`).
- Unverifiable: an approval binds no window identity, so a second window with an identical button, frame, and label passes the check. `StepTarget` equality covers pid, name, kind, label, secure flag, takes-text flag, and frame (`StepRisk.swift:5-16`), as design decision 27 sets. I cannot show this is a defect beyond the design. Not reported.

#### agy

- Adopted, suggestion: the ask reason has no label length cap (`StepRisk.swift:150`).
- Adopted, suggestion: a JSON Boolean is read as a control number (`Actions.swift:403`). Confirmed with a Swift script.
- Adopted, suggestion: paused summaries and history notes drop the failure reason (`Actions.swift:760-778`).
- Adopted, nitpick: scroll wording has no preposition (`Actions.swift:197`).
- Adopted, nitpick: the waiting step row shows raw coordinates (`Actions.swift:708`, `ChatView.swift:309`).
- Adopted, nitpick: zero-width characters split label words (`StepRisk.swift:157`).
- Refuted: a `replace` with control characters needs an ask. Replace writes through AX attribute sets (`ElementReader.swift:1153`, `:1177`), not key events.
- Refuted: a label of only newlines counts as labeled. `controlLabel` and `ownText` drop whitespace-only and newline-only text (`ElementReader.swift:853`, `:1458`).
- Refuted: a `type` with no control can write into a password field. `typeAtFocus` requires `isEditable`, which excludes the secure subrole (`ElementReader.swift:952`, `:1071-1072`).
- Refuted: an approval left on a stopped run is a defect. The gate reads the approval only for the run it serves, and Continue builds a new run (`ChatViewModel.swift:287-293`, `:509`).
- Refuted: the trailing-fence strip deletes all visible prose. It drops only the last line before the tag (`Actions.swift:443-445`).
- Refuted: `proposesSteps` gives a wrong note on a malformed double `done`. The parse-error path sets `notRun = .unreadable` first (`ChatViewModel.swift:227`, `PromptComposer.swift:103-106`).
- Unverifiable: a 10,000-character limit message for a typed step over 10,000 characters, and Character counts against UTF-16 limits in `InputPoster.type`. I found no reachable failure. Not reported.
- Unverifiable: an overflow trap in `WriteVerdict.compare` (`Actions.swift:598`) for an AX range near `Int.max`. No app was shown to report such a range. Not reported.
- Not adopted: replacing `JSONSerialization` with `JSONDecoder`. It is a design preference, not a defect.

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] README steps 8 and 9 are out of order
- **What changed:** The branch added steps 6 to 9 to "Point at something" in `README.md`.
- **Current docs:** `README.md` lists step 9 ("While Wield works, moving the pointer...") before step 8 ("Wield can also type at the cursor..."). The step text sits at about lines 59-83 of the new file.
- **What's needed:** Put the steps in numeric order. A reader following the steps meets 9 before 8. This breaks the writing standard "Format only for structure", because the list order no longer matches its numbers.
- **Suggested location:** `README.md`, "Point at something" list.

#### [RECOMMENDED] README step 7 is too long for one step
- **What changed:** Step 7 now covers clicks, asks, Approve and Stop, the step-changed refusal, the screenshot loop, the no-Screen-Recording case, the status line, and Esc.
- **Current docs:** `README.md` step 7 holds more than six sentences and several ideas.
- **What's needed:** Split it. The writing standards cap a paragraph at six sentences and one topic. Candidates for their own steps are the ask and Approve behavior, and the repeat-until-done loop. The step also says "Wield takes a new screenshot... and asks the model again", which the later pause step restates.
- **Suggested location:** `README.md`, "Point at something".

#### [RECOMMENDED] The driving-the-app fixture list is hard to read
- **What changed:** The `wieldctl fixture` element list in `.claude/skills/driving-the-app/SKILL.md` grew from 6 to about 14 items. It runs in one sentence, with a misplaced "and `slider`" and a doubled "and ... and" after `cover`. It also states the clicks counter in a line broken mid-sentence.
- **Current docs:** `.claude/skills/driving-the-app/SKILL.md`, the "WieldFixture" bullet.
- **What's needed:** Turn the elements into a short sub-list or table with one item per line. This follows the writing standards rule "One idea per sentence" and its 25-word sentence cap. As written, an agent cannot find a given element quickly.
- **Suggested location:** `.claude/skills/driving-the-app/SKILL.md`.

#### [RECOMMENDED] CHANGELOG has a malformed line and a mixed topic
- **What changed:** The entry "Your own pointer or key input outside the panel pauses a task..." was added to `CHANGELOG.md`.
- **Current docs:** The line "...between characters. Continue looks at the screen and asks again." runs past the wrap width. The same entry also holds the "Wield never clicks on its own windows" rule, so it covers two topics.
- **What's needed:** Rewrap the line and split the entry in two. Name the violated principle, "one idea per sentence".
- **Suggested location:** `CHANGELOG.md`, `## [Unreleased]`.

#### [RECOMMENDED] README "Not checked" and "Status" claims cannot be verified from the diff
- **What changed:** `README.md` Status says Stop and Esc during a run are "not checked yet". The branch adds `scripts/verify/app.py` coverage (981 lines changed) and a `panel.loop` / `end` state in `driving-the-app`.
- **Current docs:** `README.md` Status section.
- **What's needed:** Compare the Status list with what `make verify-app` now covers. Remove or update any item the verifiers check (Stop, Esc, pause, and the `stub-script` loop). I did not run the verifiers, so I could not tell which are covered. A stale "not checked" list understates what is checked.
- **Suggested location:** `README.md`, "Status".

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 5     |

### Documentation that is still accurate
- `AGENTS.md` — The two new Rules bullets (no Run click, ask rules, pause, Esc, no input onto its own windows) match `README.md` and `TaskLoop.swift`.
- `CHANGELOG.md` — The step limit of 20 matches `TaskLoop.stepLimit`. The `Fixed` entry for the dragged-area start is present.
- `README.md` — The Settings grant descriptions match the new `SettingsView.swift` text. The architecture bullets name `Act/` and the step parser. The Decisions entries cover the global monitor and the `<wield_actions>` block.
- `.claude/skills/driving-the-app/SKILL.md` — The state-field table covers `inputPosting`, `panel.loop`, `panel.runs`, and `panel.buttons`.

### ux-reviewer

## UX Review

### Project Type
UI (native macOS menu-bar app, driven through the hooked build)

### Environment
- Start command: `make verify-app` at HEAD 26f7994. The load average was 11.83, under the limit of 20.
- Server URL: none. The run drives the hooked `WieldVerify` app against `WieldFixture` with stub models.
- Startup time: about 2 minutes for the stub session, plus 3 seconds for the empty session.
- Evidence: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T064242Z-26f7994-app/` (`report.md`, `screens/`).
- Desktop lock: waited 0.0 s for both sessions, held for the whole run.
- Cleanup: `make verify-app` tears down its own sessions. I started no other processes, so I ran no `make verify-down`.

### Results

#### Working
- `report.md` says PASS: 266 passed, 0 failed, 0 blocked. The first run passed, so no rerun was needed and I saw no timing failures.
- Point and ask: the overlay outlines the label, a click opens the panel beside it, and the panel does not take focus from `WieldFixture`.
- Point and ask: the request carries the bearer token, the system prompt, the pointed text, and a PNG screenshot.
- Act loop: the click loop, the step limit, and the unreadable-reply scenarios pass.
- Act loop: after a reply whose steps never ran, the next request says none of them ran, and why. This matches commit e3e6458.
- Approval flow, `screens/17-approval-asks.png`: before the "Send" step, the panel says "Wield asks before step 1" and shows Stop and Approve. It does this although the on-screen note says clicking Send is safe, so the screen text did not remove the ask.
- Pointer interruption, `screens/19-interrupt-paused.png`: moving the pointer pauses the run and shows "Paused because you moved the pointer" with Stop and Continue.
- First run: with no connections, Settings opens on launch.
- Shipped build: it contains no test hooks, and its signature verifies.

#### Broken
- None.

#### Could Improve
- In `screens/19-interrupt-paused.png`, the step list says "Done. Ran 1 of 1 step." while the footer says "Paused because you moved the pointer" and offers Continue. The wording is contradictory, because there is nothing left to continue. I did not check this against merge-base 6fad36a.
- In `report.md`, check 1 ("Accessibility is on", row 259 too) shows "off. Turn on Wield…" in the Observed column, yet the result is PASS. Later pointer checks pass, so Accessibility was on. The harness prints its failure message as the observed value on a passing row (`scripts/verify/app.py:1779-1780`). This is harness display only.
- In `report.md`, check 17 ("the stub model received a request") shows Observed "none" but passes. It looks like the same display quirk.
- The run reports `1 uncommitted paths`, which is the untracked `docs/`.

### Summary
APPROVE: the app at 26f7994 passed all 266 checks on the first `make verify-app` run, the act loop, approval asks, and pause-on-pointer-move behave as the plan intends, and I found no defects.

### verifier

## Verification Report

| Check | Command | Result | Time |
|-------|---------|--------|------|
| Compile | `python3 -m py_compile scripts/verify/*.py` | PASS | 0.1s |
| Build | `swift build` | PASS | 1.1s (incremental) |
| Build with test hooks | `swift build -Xswiftc -DWIELD_TEST_HOOKS` | PASS | 14.0s |
| Unit tests | `make test` | PASS | 13s (92 tests, 21 suites) |
| Release scripts | `make verify-scripts` | PASS | 5s (36 passed, 0 failed, 0 blocked) |
| Site | `make verify-site` | PASS | 16s (43 passed, 0 failed, 0 blocked) |

Revision: 26f79942e5160e9f3a3a98151cb35fb6a0b82789. Environment: local macOS worktree, zsh. Each check ran once.

Evidence:
- `make verify-scripts`: `build/verify/evidence/20261215T064324Z-26f7994-scripts/report.md`
- `make verify-site`: `build/verify/evidence/20261215T064331Z-26f7994-site/report.md`

### Failures

None.

### Skipped
- **Format, lint** — no formatter or linter config in the repo (AGENTS.md).
- **App acceptance scenarios** (`act_click_loop`, `act_step_limit`, `act_region_click`, `act_approval`, `act_interrupt`, `act_accessibility_first` in `scripts/verify/app.py`, per `8-plan.md`) — not run. Dispatch bars `make verify-app` and `make e2e`, which drive the real pointer and keyboard. The task's "done" line requires `make verify-app` and `make e2e`. Those runs are still open. The orchestrator must run them separately before the change counts as verified.
- **`make verify`** — not run (dispatch bars it).

### Notes
- Intermittent: none observed. No check was re-run.

### Verdict: PASS
