---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..50431e5eb89e251710d779d376e557492ed734e0

## Depth

depth=deep
base_depth=deep
lines=11362
files=46
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** User input that pauses a run ends the task as failed when it lands on a `type` step with no control. file: Sources/Wield/Capture/ElementReader.swift:527
- [code-reviewer] **issue (blocking):** An arrow key that changes a slider, stepper, or number field leaves `typedSinceButton` false. file: Sources/WieldCore/TaskLoop.swift:109

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** A label made only of symbols, such as "➤", "🗑", "✓", or "$99", runs with no ask on a native target or an approved page. The English word list cannot judge such a label any better than it can judge "Löschen", which now asks. file: Sources/WieldCore/StepRisk.swift:408
- [code-reviewer] **suggestion (non-blocking):** A `typeAt` types once any text field that holds the point has focus. It does not check that the focused field is the one the gate judged and the user approved. file: Sources/Wield/Capture/ElementReader.swift:1088
- [code-reviewer] **suggestion (non-blocking):** The scroll event never clears its modifier flags, though `keyEvent` (`:178`) and `mouse` (`:187`) set `event.flags` explicitly. file: Sources/Wield/Act/InputPoster.swift:159
- [code-reviewer] **suggestion (non-blocking):** Commit `c63ecbf` makes the web window key before each web scenario. CI showed that a `typeAt` into a WKWebView field in a window that is not key fails with `no-field-focus`, and nothing now checks that behavior. README Known limits does not name it. A user who points at a Safari window that is not key gets that failure. file: scripts/verify/app.py:2084
- [code-reviewer] **nitpick (non-blocking):** `replace` has no password-field check. `type` with a control refuses one (`checkedFields`, `ElementReader.swift:1412`), and typing at the focus refuses one (`isEditable`, `:1442`), but `StepRisk` refuses a secure target only for `typeAt` (`StepRisk.swift:209`). `replace` does not read the subrole again before it writes. file: Sources/Wield/Capture/ElementReader.swift:1472
- [code-reviewer] **nitpick (non-blocking):** When Wield's Settings window is key, a typing step pauses with "Wield's panel has keyboard focus". Continue calls `releaseKeyboard()`, which cycles only the chat panel (`ChatPanel.swift:184-193`), so the next typing step pauses again. file: Sources/WieldCore/TaskLoop.swift:82
- [code-reviewer] **nitpick (non-blocking):** The doc comment says "An invalid call changes nothing", but `stepTaken` (`:98`) and `approvedAsk` (`:136`) have no phase guard. Per the execution rules, act on the code: counting a step that ended after Stop is accurate. Change the comment, or the code if the guard is the intent. file: Sources/WieldCore/TaskLoop.swift:3
- [ux-reviewer] Could Improve: **Pending steps show raw coordinates.** Pending and paused cards say "1. Click at 224, 203." (screens 21, 14, 18). The same step reads "Click the button "Fixture Button" in WieldFixture." once it has run (screen 20). At the pause the user cannot tell from the card what the next click targets. This is a clarity note, not a failure.
- [ux-reviewer] Could Improve: **Selected-area chip.** In the Send ask the chip reads "Selected area", so the user sees the target only in the card text. It is understandable, but weaker than a named chip.
- [ux-reviewer] Could Improve: **Evidence rows pass with expected and observed that disagree.** I did not treat these as product findings. - "Accessibility is on for the hooked Wield" (checks 1 and 387) expects "on", observes "off. Turn on Wield in System Settings...", and is marked PASS. The log says accessibility was true. - "Show Cover opens the cover window" (168) expects a cover frame and observes "none". - "the typeAt starts typing" (222 and 228) expects new characters and observes "none". - "page one got no click before Approve" (346) expects "2 clicks" and observes "2 clicks". - These rows are probably preconditions or poll results recorded loosely, but the report cannot show that. Someone should make the verifier log what it actually tested. ### Not checked
- [ux-reviewer] Could Improve: No live session ran. I saw no motion, timing as felt, animation, or real pointer and keyboard behavior.
- [ux-reviewer] Could Improve: Evidence is from a CI runner with stub models, one fixture window, and two fixture windows only. Real model providers and real agent commands were not exercised.
- [ux-reviewer] Could Improve: The report's own "not covered" list says these were not exercised: - speech input - the Settings controls - the menu-bar icon and menu - the connection menu in the panel - a second display - full-screen apps - apps other than the fixture - release signing and notarization
- [ux-reviewer] Could Improve: The evidence commit `3d61faa` could not be resolved locally, so the match with review HEAD `50431e5` rests on the dispatch.
- [ux-reviewer] Could Improve: I read panel code only for the Approve wording (`StepRisk.swift` lines 232, 309, 336). I did not review the rest of the panel code.
- [ux-reviewer] Could Improve: I did not capture screenshots or write `screenshots/manifest.md`, because the host forbids it.

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed the range `0c2d254..50431e5`, which is 98 commits over 46 files, against `1-task.md` and `8-plan.md`. I read the 16 files changed since `4604ba4` (round 10's fixes) most closely. Two Blocking defects remain, and each is a class the branch already patched in one place:

1. A `type` with no control, and a `replace`, end the task as failed when the user's own input caused the change. The `key` step was fixed for this in `5601050`.
2. An arrow key that changes a slider, stepper, or number field does not set `typedSinceButton`. Space, Delete, and arrows on choice controls were fixed for this in `7140f1b` and `42ed9b2`.

`make test` passes. The CI run of `make verify-app` (394/394) and `make e2e` (24/24) passes.

### Findings

**issue (blocking):** User input that pauses a run ends the task as failed when it lands on a `type` step with no control.
file: Sources/Wield/Capture/ElementReader.swift:527
Class: a read before a step that the user's own input can change is mapped to a failure without a cancel check. Commit `5601050` fixed the `key` instance at `ElementReader.swift:487-491` (`if Task.isCancelled { cancelled = true; break steps }`). The sibling instances were left as they were:
- `type` with no control: `typeAtFocus` throws `focus-changed` at `ElementReader.swift:1315` (reached from `:433-436`). `run` reports it at `:527-530` with no `Task.isCancelled` check.
- `replace`: the user's typing into the field throws `stale-text` at `ElementReader.swift:1482` (reached from `:404-407`). It goes through the same unguarded report.

What follows: `ActionRun.chunkEnded` maps `(.stopping(.paused), _) where firstFailure != nil` to `.finished` (`Actions.swift:814-815`). `TaskLoop.batchEnded` then ends a paused loop as `.failed` (`TaskLoop.swift:151-153`). The user gets "Failed" with no Continue. That breaks acceptance signal 4 ("Moving the pointer or typing during a run pauses it"). It also contradicts `README.md:224-227`, which says the task pauses when the user's own input caused the change. No step posts input, so the result is safe, but the pause is lost. The skeptic confirmed this. No test covers `focus-changed` on the `type` path.

**issue (blocking):** An arrow key that changes a slider, stepper, or number field leaves `typedSinceButton` false.
file: Sources/WieldCore/TaskLoop.swift:109
Class: a step that changes a form value but does not set `typedSinceButton`. The branch closed some instances: typing, a choice click, an arrow on a radio button, pop-up button, or combo box (`42ed9b2`), and Space, Delete, and Forward Delete (`7140f1b`). These instances remain:
- `up`, `down`, `left`, or `right` on `AXSlider` or `AXIncrementor`. `kind(ofRole:)` maps neither role (`ElementReader.swift:1243-1256`), so the target kind is nil and `stepTaken` reaches `break` at `TaskLoop.swift:113`.
- `up` or `down` in a number field that reads as `.textField`. Same `break`.
- `home`, `end`, `pageUp`, or `pageDown` on a slider. These change its value and match no case in `stepTaken`.
- An approved click on a slider or stepper. Its kind is nil, so `TaskLoop.swift:107` leaves the flag alone.

What follows: a later click on a button with no list word, such as "Save" or "Next", gets no ask (`StepRisk.swift:420-423`), even on a native target or an approved page. The doc comment at `TaskLoop.swift:22-25` says the flag exists because "that is how a form gets submitted." The skeptic confirmed this, and found no test for slider, stepper, or number-field keys (`StepRiskTests.swift:596-605` covers only the choice controls). Codex reported the number-field case too.

**suggestion (non-blocking):** A label made only of symbols, such as "➤", "🗑", "✓", or "$99", runs with no ask on a native target or an approved page. The English word list cannot judge such a label any better than it can judge "Löschen", which now asks.
file: Sources/WieldCore/StepRisk.swift:408
The `pointerAsk` guard needs only a label that is not blank. The StepRiskTests row "Next → runs, because an arrow is not a letter" makes symbols that sit next to a word intentional. A label with no letter or digit at all is not addressed. Neither ask before such labels nor name them in README Known limits (`README.md:317-321`). Via agy.

**suggestion (non-blocking):** A `typeAt` types once any text field that holds the point has focus. It does not check that the focused field is the one the gate judged and the user approved.
file: Sources/Wield/Capture/ElementReader.swift:1088
`focusedFieldHolds` checks `takesText` and `frame.contains(point)` only. A page script that moves focus on click to an overlapping field, including one in another frame, gets the text under the first field's approval. `README.md:325-328` names focus moves during typing, not before the first character. Comparing the focused field with the gate's `StepTarget` (frame and place) closes this. Via codex, corroborated by agy.

**suggestion (non-blocking):** The scroll event never clears its modifier flags, though `keyEvent` (`:178`) and `mouse` (`:187`) set `event.flags` explicitly.
file: Sources/Wield/Act/InputPoster.swift:159
With a modifier held, a scroll can become a zoom or a horizontal scroll. I did not test the effect on a scroll event with a nil source. Via agy.

**suggestion (non-blocking):** Commit `c63ecbf` makes the web window key before each web scenario. CI showed that a `typeAt` into a WKWebView field in a window that is not key fails with `no-field-focus`, and nothing now checks that behavior. README Known limits does not name it. A user who points at a Safari window that is not key gets that failure.
file: scripts/verify/app.py:2084

**nitpick (non-blocking):** `replace` has no password-field check. `type` with a control refuses one (`checkedFields`, `ElementReader.swift:1412`), and typing at the focus refuses one (`isEditable`, `:1442`), but `StepRisk` refuses a secure target only for `typeAt` (`StepRisk.swift:209`). `replace` does not read the subrole again before it writes.
file: Sources/Wield/Capture/ElementReader.swift:1472
Via agy.

**nitpick (non-blocking):** When Wield's Settings window is key, a typing step pauses with "Wield's panel has keyboard focus". Continue calls `releaseKeyboard()`, which cycles only the chat panel (`ChatPanel.swift:184-193`), so the next typing step pauses again.
file: Sources/WieldCore/TaskLoop.swift:82
Via agy.

**nitpick (non-blocking):** The doc comment says "An invalid call changes nothing", but `stepTaken` (`:98`) and `approvedAsk` (`:136`) have no phase guard. Per the execution rules, act on the code: counting a step that ended after Stop is accurate. Change the comment, or the code if the guard is the intent.
file: Sources/WieldCore/TaskLoop.swift:3

### Checks

- All acceptance tests for every slice pass: met.
  - `make test` exit 0, 155 tests in 27 suites passed (my run at `50431e5`).
  - `make verify-app` PASS, 394 passed, 0 failed, 0 blocked. Report: `/private/tmp/claude-501/s/372529086735/scratchpad/proof/run4/desktop-evidence/verify/evidence/20261215T195019Z-3d61faa-app/report.md`.
- What the CI run tested: commit `3d61faa`, GitHub's merge of `7a6c69d` into `0c2d254`. `gh api compare 50431e5...7a6c69d` shows 1 commit ahead and 0 behind. It adds `.github/workflows/desktop-checks.yml`, and `stub-model.py` swaps `ThreadingHTTPServer` for a `ThreadingTCPServer` subclass. The swap changes server startup only, not replies.
- Every scenario ran on CI, including the nested-Delete case (#263) and `shipped_build` (4 checks). Commit `5608f4d` says that case was "NOT RUN".
- No regressions: met. `make test` green. `make e2e` 24/24 PASS (`.../desktop-evidence/e2e/report.md`).
- `make test`, `make verify-app`, and `make e2e` pass: met, per the two items above.
- Hand runs on `Tests/EndToEnd/act.html` in Chrome and Safari for slices 1, 7, and 8: not verified. No record exists, and no draft PR exists yet (`gh pr list --head claude/busy-moore-5e9788` returns `[]`). These runs belong to the PR's hand-run test plan.
- `AGENTS.md`, `README.md`, `SettingsView.swift`, `CHANGELOG.md`, and `SKILL.md` match what ships: met, with one exception. `README.md:224-227` promises a pause that the first Blocking finding breaks for `type` and `replace`. The Run-click text is gone from all five.
- No hook code outside `#if WIELD_TEST_HOOKS`: met. The `shipped_build` checks pass on CI. The new `DrawnButton` and `recordsFrame(enabled:)` are inside the hook block.
- No new `NSApp.activate`: met. The only added match is a comment (`ChatPanel.swift`, "never calls `NSApp.activate`").
- Locked tests: the lock comes from the `8-plan.md` acceptance list. The edited StepRiskTests row ("link Über uns") was added by fix commit `42ed9b2`, not by the original acceptance tests. Changed tests in this round (`PressFallbackTests`, `VisibleTextTests`, the `PointerArrivalTests` rows, `aCancelDuringTheLastReadThatDoesNotMatchIsACancel`, the new StepRiskTests rows) each guard a named regression and fall in no junk class.
- Vendor pass tree check: `git status --porcelain` shows only the untracked `docs/`, and HEAD is unchanged at `50431e5`.
- The CI report's first row reads PASS with the observed text "off. Turn on Wield…". That observed text is a pre-existing display quirk of `app.py` from #29 (`64d4363`), not this branch.

Coverage: read 21 of 46 changed files; not read: CHANGELOG.md (grep only), Sources/Wield/AppDelegate.swift, Sources/Wield/Capture/Screenshotter.swift, Sources/Wield/PointMode/OverlayWindow.swift, Sources/Wield/PointMode/PointModeController.swift, Sources/WieldCore/Connections/CommandConnection.swift, Sources/WieldCore/Connections/ConnectionConfig.swift, Sources/WieldCore/Connections/OpenAICompatibleConnection.swift, Sources/WieldCore/Models.swift, Sources/WieldCore/OwnWindows.swift, Sources/WieldCore/PromptComposer.swift, Sources/WieldCore/ScreenPicture.swift, Sources/WieldCore/TargetPlace.swift, Sources/WieldCore/TextFlattening.swift, Sources/WieldE2E/main.swift, Tests/EndToEnd/act.html, Tests/EndToEnd/fixture.html, Tests/WieldCoreTests/CommandConnectionTests.swift, Tests/WieldCoreTests/FieldSnapshotTests.swift, Tests/WieldCoreTests/OpenAIConnectionTests.swift, Tests/WieldCoreTests/PromptAndTextTests.swift, Tests/WieldCoreTests/TargetPlaceTests.swift, Tests/WieldCoreTests/TaskLoopTests.swift, scripts/verify/harness.py, scripts/verify/stub-model.py (all 25 unchanged since 4604ba4, round 10's fixes; make test and the CI verify run cover them); outside the range: none.

### Refuted by verification

Nothing refuted. Both Blocking findings went to fresh skeptics, and both came back CONFIRMED with file:line evidence.

### Cross-model disposition

Round 11. Both CLIs were ready. Codex got StepRisk, TaskLoop, ChatViewModel, InputPoster, and InputWatcher (full range), plus the ElementReader and Actions changes since `9c07aa1~1`. Agy got StepRisk, TaskLoop, and InputPoster only, under its 48 KB cap. Each prompt named the files it left out. The tree was unchanged after the pass.

#### codex

- Adopted, Blocking: arrow keys on a number field leave the typed-then-button flag false. Confirmed at `TaskLoop.swift:109-114` and `ElementReader.swift:1243-1256`. Folded into the second Blocking finding with the slider and stepper instances.
- Adopted, suggestion: the focus check after a `typeAt` click accepts any text field at the point, not the one the gate judged. Confirmed at `ElementReader.swift:1088-1091` and `:463-465`.

#### agy

- Adopted, suggestion: the scroll event never clears modifier flags. Confirmed at `InputPoster.swift:159-167` against `:178` and `:187`.
- Adopted, suggestion: labels with only symbols run with no ask. Confirmed at `StepRisk.swift:408-423`.
- Adopted, nitpick: `replace` has no password-field check. Confirmed at `StepRisk.swift:209` and `ElementReader.swift:1472-1484`.
- Adopted, nitpick: a key Settings window gives the wrong status text and a repeat pause after Continue. Confirmed at `ElementReader.swift:1083`, `ChatPanel.swift:184-193`, and `TaskLoop.swift:82`.
- Adopted, nitpick: TaskLoop's "invalid call changes nothing" comment does not match `stepTaken` and `approvedAsk`. Confirmed at `TaskLoop.swift:3-4`, `:98`, and `:136`. Its claim that the count goes wrong is refuted: a step that ended after Stop did run.
- Corroborates codex: typing goes on after focus moves to another field (same suggestion as above).
- Refuted: checking for a Wield key window before a cancel gives the wrong halt. After Stop, `Actions.swift:816-817` maps any halt during `stopping(.user)` to `stopped(.user)`, and `TaskLoop.pause` does nothing once the loop ended (`TaskLoop.swift:182-186`).
- Refuted: showing only the first ask reason hides risk. The card line names the target (`ChatViewModel.swift:111`), and an ask that grants nothing covers one step (`StepRisk.swift:216-230`).
- Refuted: an exact frame in `WebField` causes harm. A changed frame only asks again (`StepRisk.swift:305-306`), and two fields that collide sit on one page that already reads both.
- Refuted: "Failed after 0 steps" after partial typing is wrong. Plan assumption 4 (`8-plan.md:26`) skips `stepTaken` on `.failed`, and the reason names the count typed (`InputPoster.swift:106`).
- Refuted: menu-button choice changes skip the flag. A menu button opens a menu, and the pick is a click on an item of no known kind, which asks (`StepRisk.swift:408-409`).
- Unverifiable: `keyboardSetUnicodeString` cuts off a character longer than 20 UTF-16 units (`InputPoster.swift:109-112`).
- Unverifiable: page addresses with `data:` or `javascript:` collide across sites (`StepRisk.swift:340-343`).
- Unverifiable: Home, End, Page Up, and Page Down change a radio or pop-up choice on macOS (`TaskLoop.swift:109-114`).

### technical-writer

## Documentation Review

### Gaps Found

No REQUIRED or RECOMMENDED gaps found.

I checked the 11 round-range commits for user-visible behavior changes and compared them with the docs. The newest behavior changes are:
- **`0ef0e38`:** "Execute" and "Finalize" now ask before a click. The change is in `Sources/WieldCore/StepRisk.swift:170`. No doc lists the individual words, so nothing is stale. `CHANGELOG.md:78` mentions only "the word list" in general terms. `AGENTS.md` and `README.md` state the ask rules by category: sends, deletes, buys, submits.
- **`50431e5` and `c63ecbf`:** both are test-only changes to the fixture and the verifier, with no public behavior change.
- **`138c06e`:** this is also a test-only fixture change.

The act-anywhere feature as a whole is documented:
- `README.md` (+202 lines) and `CHANGELOG.md` (+112 lines under Unreleased).
- `AGENTS.md` layout and rules for `Act`, `InputPoster`, `InputWatcher`, the ask rules, and the picture scope.
- `.claude/skills/driving-the-app/SKILL.md`.

I did not audit every line of the 11,196-line range against the README text. This report covers the user-visible changes and the files above.

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 0     |

### Documentation that is still accurate
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/AGENTS.md`: the layout and rule bullets for act, ask, and picture scope match the code's behavior.
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/CHANGELOG.md`: the Unreleased entries cover the user-visible behavior. They use no per-word list, so `0ef0e38` leaves them current.
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/README.md`: the Continue and pause description at lines 97-98 is consistent with the change.

### ux-reviewer

## UX Review

This round reviewed recorded evidence only. No live session ran: nothing was launched and nothing took the screen, pointer, or keyboard.

### Project Type
UI (native macOS menu-bar app; AppKit and SwiftUI)

### Environment
- Start command: none run. The evidence came from `make verify-app` and `make e2e` on a GitHub Mac (run 49631667904).
- Evidence read: `verify/evidence/20261215T195019Z-3d61faa-app/` (report.md, report.json, 30 screens, requests, 2 app logs) and `e2e/` (report.md, 10 pictures, trace).
- The app report says commit `3d61faa`. I could not resolve that commit in the worktree, so I could not diff it against review HEAD `50431e5`. The dispatch describes it as HEAD plus a workflow file and a stub-model hunk.
- Startup: the hooked app launched with `accessibility: true, screen recording: true`. Both app logs contain 0 error or fault lines.

### Results

#### Working
- **Overall result.** The app report shows 394 passed, 0 failed, 0 blocked. The e2e report shows all 23 checks PASS.
- **Ask card (screens 14, 18, 25, 29).** It shows the numbered step ("1. Click at 380, 203."), the wording, Stop and Approve, and the status "Waiting for you. Wield took 0 steps."
  - Send: "Wield asks before step 1: Click the button "Send" in WieldFixture. The button "Send" can send or submit something."
  - Web page: names `one.wield.test` and says "Approve lets Wield click, scroll, and press keys on this page until the task ends."
  - Other app: "WieldFixture is not the app you pointed at. That window is not in the screenshot the model saw."
  - The ask wording stays readable. No text is cut off in the card, buttons, or status.
- **Approve and Stop.**
  - Approve clicked Send once, then the loop ran turn 2 and ended "Done. Wield took 1 step." (check 143-144).
  - Esc at an ask stopped the loop with 0 clicks (149).
  - Approve after the target was renamed failed the step with "What Wield asked about changed while it waited for you, so Wield did not do step 1." and made no click (178).
- **Pause and Continue.**
  - Pointer, key, and panel-click pauses each show a plain status ("Paused because you moved the pointer.", "Paused because you pressed a key.", "A Wield window covers the spot Wield needs. Move it, then click Continue.").
  - While the step is still finishing, Continue is greyed out and the card reads "Stopping after the current step." (screen 21, checks 238-239).
  - After the step ends, Continue turns on and runs the rest (240-244).
  - A reply cut off mid-stream gets a note that none of its steps ran (198).
- **Stop and end states.**
  - Esc stops the loop and leaves the panel open. A second Esc closes the panel (208, 230-231).
  - Step limit: "Wield stopped at its limit of 20 steps." and the card "Stopped at the limit. Ran 2 of 3 steps." with the third step marked "Not run" (screen 16, checks 124-129).
- **Failures read plainly.**
  - Unreadable reply: "Wield cannot read the actions in this reply: the list is not valid JSON." The next request tells the model none of those steps ran (288, 291).
  - Typing at a button or at a field that takes no focus gives a named refusal (158, 162).
  - Acting on Wield's own window: "Wield does not act on its own windows." (screen 22).
- **Running status.** The "Thinking. Wield took 1 step." status shows with a spinner. When another app holds secure keyboard entry, a clear extra line explains why key presses are not seen (screen 15). The line clears once secure entry ends (118).
- **Focus.** The fixture app kept focus whenever a check required it (lost focus 0 times, many rows). No Wield window held the keyboard while a run was live (202).
- **e2e.** The checks cover label text, outline, captured text, the prompt that reached the command, the reply in the panel, and the Safari selection. All pass.

#### Broken
- None found in the recorded evidence.

#### Could Improve
- **Pending steps show raw coordinates.** Pending and paused cards say "1. Click at 224, 203." (screens 21, 14, 18). The same step reads "Click the button "Fixture Button" in WieldFixture." once it has run (screen 20). At the pause the user cannot tell from the card what the next click targets. This is a clarity note, not a failure.
- **Selected-area chip.** In the Send ask the chip reads "Selected area", so the user sees the target only in the card text. It is understandable, but weaker than a named chip.
- **Evidence rows pass with expected and observed that disagree.** I did not treat these as product findings.
  - "Accessibility is on for the hooked Wield" (checks 1 and 387) expects "on", observes "off. Turn on Wield in System Settings...", and is marked PASS. The log says accessibility was true.
  - "Show Cover opens the cover window" (168) expects a cover frame and observes "none".
  - "the typeAt starts typing" (222 and 228) expects new characters and observes "none".
  - "page one got no click before Approve" (346) expects "2 clicks" and observes "2 clicks".
  - These rows are probably preconditions or poll results recorded loosely, but the report cannot show that. Someone should make the verifier log what it actually tested.

### Not checked
- No live session ran. I saw no motion, timing as felt, animation, or real pointer and keyboard behavior.
- Evidence is from a CI runner with stub models, one fixture window, and two fixture windows only. Real model providers and real agent commands were not exercised.
- The report's own "not covered" list says these were not exercised:
  - speech input
  - the Settings controls
  - the menu-bar icon and menu
  - the connection menu in the panel
  - a second display
  - full-screen apps
  - apps other than the fixture
  - release signing and notarization
- The evidence commit `3d61faa` could not be resolved locally, so the match with review HEAD `50431e5` rests on the dispatch.
- I read panel code only for the Approve wording (`StepRisk.swift` lines 232, 309, 336). I did not review the rest of the panel code.
- I did not capture screenshots or write `screenshots/manifest.md`, because the host forbids it.

### Summary
From the recorded evidence, the act-anywhere loop shows the ask, Approve, pause and Continue, Stop, step limit, and failure states clearly with no cut-off text, but no live session confirmed it.

### verifier

## Verification Report

| Check     | Command                                                  | Result | Time  |
|-----------|----------------------------------------------------------|--------|-------|
| Build     | `swift build`                                            | PASS   | 8s    |
| Build     | `swift build -Xswiftc -DWIELD_TEST_HOOKS`                | PASS   | 48s   |
| Test      | `make test` (`swift test`)                               | PASS   | 34s   |
| Script    | `python3 -m py_compile scripts/verify/*.py`              | PASS   | 0.3s  |
| Verify    | `make verify-scripts` (`scripts/verify/scripts.py`)      | PASS   | 9s    |
| Verify    | `make verify-site` (`scripts/verify/site.py`, headless)  | PASS   | 17s   |

Revision: 50431e5 (worktree clean except untracked `docs/`). Environment: local Mac, macOS, zsh. Evidence: `build/verify/evidence/20261215T200225Z-50431e5-scripts/report.md` and `build/verify/evidence/20261215T200236Z-50431e5-site/report.md`.

Counts: `make test` 155 tests in 27 suites, all passed. `verify-scripts` 36 passed, 0 failed, 0 blocked. `verify-site` 43 passed, 0 failed, 0 blocked.

### Failures

None.

### Recorded evidence (not run here)

Desktop checks were not run by this verifier, per the dispatch. Results come from the downloaded GitHub Mac reports.

| Check | Report | Result | Revision in report |
|-------|--------|--------|--------------------|
| App verifier | `/private/tmp/claude-501/s/372529086735/scratchpad/proof/run4/desktop-evidence/verify/evidence/20261215T195019Z-3d61faa-app/report.md` | PASS, 394 passed, 0 failed, 0 blocked | 3d61faa, working tree clean |
| End-to-end | `/private/tmp/claude-501/s/372529086735/scratchpad/proof/run4/desktop-evidence/e2e/report.md` | 24 rows, all PASS | none stated; no exit status or verdict line in file |

### Notes

- App report row 1 ("Accessibility is on for the hooked Wield") is marked PASS, but its observed value is "off". Recorded as-is; the row contradicts its own result.
- App report commit is 3d61faa. The dispatch said the run used this HEAD (50431e5) plus a workflow file and a stub-model hunk. The report does not show that; the commit does not match 50431e5.
- The e2e report has no commit, environment line, or verdict. Its 24 PASS rows are the only result.
- During `swift build`, another SwiftPM process (PID 6130) held `.build`. The build waited and then passed. No retry was used.
- No format or lint tool is configured (no SwiftLint, swift-format, Prettier, or ESLint config). Those checks are not detected and are not counted.

### Skipped
- **Format, Lint** — No config files in the worktree.
- **`make verify`, `make verify-app`, `make e2e`** — Not run here per the dispatch. Their results are recorded evidence only (see above).
- **`make run`, `make stop`, `make verify-up`/`verify-down`** — Not run; they take the screen, pointer, or keyboard.

### Verdict: PASS
