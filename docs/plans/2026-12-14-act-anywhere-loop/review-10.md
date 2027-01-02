---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..4604ba4b611e4cfc3f3f14ef0a2f835224185cc2

## Depth

depth=deep
base_depth=deep
lines=11077
files=46
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** The press fallback can click a control that Wield did not read or judge. file: Sources/Wield/Capture/ElementReader.swift:700

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** A user's own input that cancels a step can end the task as failed instead of pausing it. file: Sources/Wield/Act/InputPoster.swift:100
- [code-reviewer] **suggestion (non-blocking):** Typing at a point checks only the app between characters, not the focused field. file: Sources/Wield/Act/InputPoster.swift:97
- [code-reviewer] **nitpick (non-blocking):** `press` and `type` create the key-up event after key down has already posted. file: Sources/Wield/Act/InputPoster.swift:144
- [code-reviewer] **nitpick (non-blocking):** Field approvals compare frames exactly. file: Sources/WieldCore/StepRisk.swift:77
- [code-reviewer] **nitpick (non-blocking):** The key-app message reads badly when no character was typed. file: Sources/Wield/Act/InputPoster.swift:102
- [code-reviewer] **nitpick (non-blocking):** A test body uses a loop. file: Tests/WieldCoreTests/RereadTests.swift:107
- [ux-reviewer] Could Improve: **Empty gray bubble.** - An empty gray assistant bubble sits above the step card in the ask, pause, stopping, and secure-input pictures. Examples are `14-click-loop-asks-send.png`, `20-interrupt-paused.png`, `25-web-page-asks.png`, and `29-other-app-asks.png`. - It looks like a stray empty element. The stub model may be sending no text in those turns, so a real model may not trigger it. - It needs a live run with a real or text-bearing stub to settle.
- [ux-reviewer] Could Improve: **Raw coordinates in a pending step.** - A pending step row reads "1. Click at 380, 239.", while a finished step reads "Click the button "Fixture Button" in WieldFixture." - The ask text under the row names the target, so the information is there. The row is still less clear than the ask until the step runs.
- [ux-reviewer] Could Improve: **Ask card clipped in a scrolled panel.** - In `26-web-page-asks-again.png` the panel is scrolled, and the Stop and Approve buttons sit half-clipped at the bottom edge of the scroll area. They stay visible. - Whether the panel scrolls to fully show a new ask is unchecked, because a single picture cannot show it.
- [ux-reviewer] Could Improve: **Settings header cut off.** In `22-own-window-refused.png` the panel header shows the path "/Users/matthew/code/…" (truncated with an ellipsis). It is cosmetic and appears only for the Settings window.
- [ux-reviewer] Could Improve: **No act-loop picture in the browser e2e.** `make e2e` covers pointing, selection, and the reply, not the act-anywhere loop. The loop is only checked in the fixture window with stub models.
- [technical-writer] #### [RECOMMENDED] Changelog restates the same behavior in several bullets - **What changed:** Each fix round added another `### Added` bullet to the Unreleased section. Review round 10 changed key posting and the hover-style match. - **Current docs:** `CHANGELOG.md`, Unreleased `### Added` and `### Fixed`. I did not cite line numbers. Several bullets give the ask and approval rules for typing and for web pages. Several more give the pause rules. Examples are the Approve-covers-one-field text, the "Approve on the card runs the one step" bullet, and two page-ask bullets. Some `### Fixed` entries fix behavior that no release has shipped. Examples are the key and click posting after Stop, the hover-style frame match, and the typing-app front check. - **What's needed:** The writing standard `Remove incidentals` names the failure mode. A reader of the first release sees history and restatement that does not change a decision. Merge the overlapping Added bullets into one per capability. Move fixes to unreleased behavior into the bullet for that behavior, or drop them. Several sentences exceed the 25-word cap for changelog prose. One example is "Wield never clicks on its own windows: a task whose next click lands on one pauses instead." The pause bullet and the page-ask bullet also have hard-wrapped lines that break mid-sentence. - **Suggested location:** `CHANGELOG.md`, Unreleased section.
- [technical-writer] #### [RECOMMENDED] README states the ask rules in three places - **What changed:** The gate rules for page asks, typing asks, and approval scope grew over several rounds. - **Current docs:** `README.md` has the same rules in "How it works" steps 7 and 8, in "Rules that span files", and in "Known limits". `AGENTS.md` and `CHANGELOG.md` also carry them. Nothing is contradictory today. Each later edit must update every copy, though, and a missed copy would make the docs disagree. - **What's needed:** Keep the user-facing statement in "How it works". Keep the mechanism in "Rules that span files", with names such as `StepRisk`, `StepTarget`, and `AXWebArea`. Cut the repeated user statement there. This follows the writing standard `Remove incidentals` (restatement). - **Suggested location:** `README.md`, "Rules that span files".

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed the range `0c2d254..4604ba4`: 85 commits, 46 files. I read the four round-9 fix commits (`01660ea`, `5936f5a`, `01937eb`, `4604ba4`) closely and read the input, gate, and risk code they touch. One branch-owned blocking issue remains. When a `press` falls back to a pointer click, the click can land on a nested control that Wield never read. StepRisk then judges the outer control, so a nested Delete gets no ask. A skeptic pass confirmed this. `make test` passes, and the hooked `swift build` compiles with no warnings.

### Findings

**issue (blocking):** The press fallback can click a control that Wield did not read or judge.
file: Sources/Wield/Capture/ElementReader.swift:700
`uncoveredCentre` (lines 699-704) accepts a hit element up to `editAncestorLimit` (3) parents below the scanned control. It never reads the role or label of the hit element or of any element between it and the control. `controlAtCentre` (line 667) then reads only the scanned control again through `controlTarget` (lines 1029-1049). Both gate calls (lines 586, 638) receive that outer target.

Example: a link labeled "Item 5" has a button labeled "Delete" at its centre, or a hover style shows one there. `StepRisk.pointerAsk` (StepRisk.swift:387-405) sees link "Item 5" and returns no ask. The click at line 647 then lands on Delete.

A `click` at the same point does ask. `pointRead` calls `describeTarget` from the hit element (ElementReader.swift:911, 953-1003), which stops at the nearest kind, the Delete button. This breaks the AGENTS.md rules "Only what Wield reads itself decides an ask" and "An approval covers one step and the target Wield showed".

Fix direction:
- Reject a hit when an element between it and the scanned control has a kind from `kind(ofRole:)`, or require `describeTarget`'s control element to equal the scanned control.
- Add a fixture case: a pointer-only link with a nested button at its centre.

A related point from agy: `pointerArrived` compares the hit element (line 911, compared at 789). A hover that adds a child at the point fails the step. That fails safe. Comparing the control element that `describeTarget` found would fix both problems.

**suggestion (non-blocking):** A user's own input that cancels a step can end the task as failed instead of pausing it.
file: Sources/Wield/Act/InputPoster.swift:100
- **Class:** a read that the user's input can change runs before the cancel check, so a pause becomes a step failure. A failure during a pause ends the task (TaskLoop.batchEnded, `20acf00`).
- **Instances:**
  - `InputPoster.type` (lines 100-105) reads `keyRecipient` before `Task.isCancelled`. A click on another app during typing can throw `key-app-changed` instead of returning `.cancelled`. Before `5936f5a`, the cancel check came first.
  - `InputPoster.press` (lines 127-135) has the same order.
  - The key branch (ElementReader.swift:487-491) fails with `focus-changed` and has no cancel check after `focusHeld`.
  - `Reread.untilMatch` (Reread.swift:35) returns `.changed` when the cancel lands during the last read. `clickInstead` (ElementReader.swift:628) and `pointerArrived` (ElementReader.swift:809) turn that into a failure.
- **Effect:** nothing posts, so this is safe. But README.md:96 says that clicking outside the panel pauses the task.
- **Fix direction:** check `Task.isCancelled` before you map these reads to a failure.
- Found via agy and codex.

**suggestion (non-blocking):** Typing at a point checks only the app between characters, not the focused field.
file: Sources/Wield/Act/InputPoster.swift:97
`waitForFieldFocus` (ElementReader.swift:1093-1101) checks the field once. After that, each character goes to whatever has focus in the same app. If the field loses focus partway through, the remaining keys can reach page or app shortcuts with no ask. Design decision 28 does not require a per-character field check, so this is not blocking. Found via codex.

**nitpick (non-blocking):** `press` and `type` create the key-up event after key down has already posted.
file: Sources/Wield/Act/InputPoster.swift:144
If `CGEvent` returns nil for key up, the step throws `no-event` with the key held down. That breaks the doc contract at lines 124-125. `click` builds both events first (lines 54-55). The same pattern is in `type` at lines 107-115. Found via agy.

**nitpick (non-blocking):** Field approvals compare frames exactly.
file: Sources/WieldCore/StepRisk.swift:77
`WebField` equality includes `frame`. A text area that grows on focus or hover asks again on the next text step, even after the user approved the field. This fails safe. Found via agy.

**nitpick (non-blocking):** The key-app message reads badly when no character was typed.
file: Sources/Wield/Act/InputPoster.swift:102
When `typed == 0`, the reason says "did not type the rest after 0 of N characters". Also, `keyRecipient` (lines 80-85) repeats the lookup in `ElementReader.keyboardApp` (ElementReader.swift:1119-1125). Found via agy.

**nitpick (non-blocking):** A test body uses a loop.
file: Tests/WieldCoreTests/RereadTests.swift:107
`theSameElementWithAnyOtherFieldChangedDoesNotMatch` loops over 8 targets. `references/testing.md` (Test shape) says no loops in a test body. A parameterized `@Test(arguments:)` names each failing row.

### Checks

- **All acceptance tests pass:** partly verified.
  - Unit tests: met. `make test` exit 0, 152 tests in 25 suites.
  - `make verify-app`: not run by me (host limit). `build/verify/evidence/20261215T174525Z-4604ba4-app/report.md` and `20261215T171847Z-4604ba4-app/report.md` read PASS, 386 passed, 0 failed, 0 blocked. An earlier run at HEAD, `20261215T171347Z-4604ba4-app`, failed checks 33 and 34 because something else moved the pointer.
- **No regressions in existing tests:** met. `make test` passes.
- **`make e2e` passes:** unverified for HEAD. `build/e2e/report.md` shows 24 PASS and 0 FAIL, and its file time (10:50) is after HEAD's commit (10:11). The report names no commit.
- **Hand runs on `Tests/EndToEnd/act.html` in Chrome and Safari:** not verified. No record of them is in the range.
- **Docs agree with behavior:** met for the hunks of `e54a2a4` through `4604ba4` in AGENTS.md, README.md, CHANGELOG.md, and SKILL.md. I did not re-read earlier doc hunks.
- **No hook code outside `#if WIELD_TEST_HOOKS`, no new `NSApp.activate`:** met.
  - `key-post-delay` is at AppDelegate.swift:345, inside the `#if` block at lines 246-387.
  - `InputPoster.keyPostDelay` is inside `#if` (lines 21-36).
  - The only added `NSApp.activate` text in the diff is a comment.
- **Hooked build:** `swift build -Xswiftc -DWIELD_TEST_HOOKS` into a scratch path completed with no warnings.
- **Locked tests:** the lock source is the 8-plan.md acceptance list. The last five commits change no locked test. `PointerArrivalTests` is new and editable.
- **Vendor tree check:** file hashes before and after the cross-model pass are the same. `git status` shows only `?? docs/`, and HEAD is unchanged.
- **`5936f5a` has no verify case.** Its commit says why: the case would mean bringing one of the user's apps to the front.

Coverage: read 18 of 46 changed files; not read: Sources/Wield/Capture/Screenshotter.swift (outside the round-9 fix commits), Sources/Wield/Panel/ChatPanel.swift (same), Sources/Wield/Panel/ChatView.swift (same), Sources/Wield/Permissions.swift (same), Sources/Wield/PointMode/HotKey.swift (same), Sources/Wield/PointMode/OverlayWindow.swift (same), Sources/Wield/PointMode/PointModeController.swift (same), Sources/Wield/Settings/SettingsView.swift (same), Sources/WieldCore/Connections/CommandConnection.swift (same), Sources/WieldCore/Connections/ConnectionConfig.swift (same), Sources/WieldCore/Connections/OpenAICompatibleConnection.swift (same), Sources/WieldCore/Models.swift (same), Sources/WieldCore/OwnWindows.swift (same), Sources/WieldCore/PromptComposer.swift (same), Sources/WieldCore/ScreenPicture.swift (same), Sources/WieldCore/TargetPlace.swift (same), Sources/WieldCore/TextFlattening.swift (same), Sources/WieldE2E/main.swift (same), Tests/EndToEnd/act.html (same), Tests/EndToEnd/fixture.html (same), Tests/WieldCoreTests/CommandConnectionTests.swift (same), Tests/WieldCoreTests/FieldSnapshotTests.swift (same), Tests/WieldCoreTests/OpenAIConnectionTests.swift (same), Tests/WieldCoreTests/PromptAndTextTests.swift (same), Tests/WieldCoreTests/StepRiskTests.swift (same), Tests/WieldCoreTests/TargetPlaceTests.swift (same), scripts/verify/harness.py (same), scripts/verify/stub-model.py (same); outside the range: none.

The 18 files read in full or in part: InputPoster.swift, InputWatcher.swift, ElementReader.swift (lines 280-1140 plus every hunk of the last four commits), ChatViewModel.swift (lines 270-634), StepRisk.swift, Reread.swift, RereadTests.swift, AGENTS.md, CHANGELOG.md, README.md, app.py, WieldFixture/main.swift, SKILL.md, AppDelegate.swift, Actions.swift, TaskLoop.swift, ActionTests.swift, and TaskLoopTests.swift. The last eight were read as commit hunks only.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

**Round 10.** Both CLIs were ready. Both prompts were cut down to fit the vendor size limits:
- codex got the full-range diffs of ElementReader.swift, InputPoster.swift, InputWatcher.swift, Reread.swift, and TargetPlace.swift (114 KB).
- agy got the source and unit-test diff of `e54a2a4..4604ba4` (37 KB).

The tree was unchanged after the pass.

**codex**
- Adopted, suggestion (non-blocking): typing checks only the app between characters, not the focused field. Confirmed at InputPoster.swift:97-118 and ElementReader.swift:463-465.
- Adopted, suggestion (non-blocking), merged into the pause-becomes-failure finding: a cancel during the last re-read returns a change, which ends the task. Confirmed at Reread.swift:35 and ElementReader.swift:628 and :809.
- Unverifiable: clicks and keys in the Settings window do not pause a run. The local monitor watches only pointer moves (InputWatcher.swift:43), and moves over Wield windows are dropped (lines 91-97). To reach Settings, the pointer crosses other windows, and those moves pause (lines 33-39). Only a Settings window already under the pointer avoids the pause. No finding.

**agy**
- Adopted, issue (blocking), and confirmed by the skeptic: the press fallback clicks a nested control that Wield did not read. Confirmed at ElementReader.swift:700, 667, and 1029-1049.
- Adopted, suggestion (non-blocking), merged: a key-app or focus read before the cancel check turns a pause into a failure. Confirmed at InputPoster.swift:100-105 and 127-135, and ElementReader.swift:487-491.
- Adopted, nitpick: key up is built after key down posts. Confirmed at InputPoster.swift:107-115 and 144-152.
- Adopted, nitpick: `WebField` equality includes the frame. Confirmed at StepRisk.swift:77-89.
- Adopted, nitpick: the message for 0 typed characters, and the repeated key-recipient lookup. Confirmed at InputPoster.swift:80-85 and 102, and ElementReader.swift:1119-1125.
- Adopted, nitpick, merged into the blocking finding: `pointerArrived` compares the hit element, not the control. Confirmed at ElementReader.swift:911 and 789.
- Refuted: "a centre that moves on hover breaks the fallback" is not a defect. The `4604ba4` commit message requires an unchanged centre, and the check fails safe (ElementReader.swift:662-663).
- Refuted on impact: `controlTarget` skips the enabled check. A click on a disabled control does nothing (ElementReader.swift:1435-1453).
- Refuted: "do the post inside the main-actor read". After `keyRecipient` returns, no await comes before the post. Only a synchronous cancel check and event creation run there (InputPoster.swift:105-114 and 135-150).

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] Changelog restates the same behavior in several bullets
- **What changed:** Each fix round added another `### Added` bullet to the Unreleased section. Review round 10 changed key posting and the hover-style match.
- **Current docs:** `CHANGELOG.md`, Unreleased `### Added` and `### Fixed`. I did not cite line numbers. Several bullets give the ask and approval rules for typing and for web pages. Several more give the pause rules. Examples are the Approve-covers-one-field text, the "Approve on the card runs the one step" bullet, and two page-ask bullets. Some `### Fixed` entries fix behavior that no release has shipped. Examples are the key and click posting after Stop, the hover-style frame match, and the typing-app front check.
- **What's needed:** The writing standard `Remove incidentals` names the failure mode. A reader of the first release sees history and restatement that does not change a decision. Merge the overlapping Added bullets into one per capability. Move fixes to unreleased behavior into the bullet for that behavior, or drop them. Several sentences exceed the 25-word cap for changelog prose. One example is "Wield never clicks on its own windows: a task whose next click lands on one pauses instead." The pause bullet and the page-ask bullet also have hard-wrapped lines that break mid-sentence.
- **Suggested location:** `CHANGELOG.md`, Unreleased section.

#### [RECOMMENDED] README states the ask rules in three places
- **What changed:** The gate rules for page asks, typing asks, and approval scope grew over several rounds.
- **Current docs:** `README.md` has the same rules in "How it works" steps 7 and 8, in "Rules that span files", and in "Known limits". `AGENTS.md` and `CHANGELOG.md` also carry them. Nothing is contradictory today. Each later edit must update every copy, though, and a missed copy would make the docs disagree.
- **What's needed:** Keep the user-facing statement in "How it works". Keep the mechanism in "Rules that span files", with names such as `StepRisk`, `StepTarget`, and `AXWebArea`. Cut the repeated user statement there. This follows the writing standard `Remove incidentals` (restatement).
- **Suggested location:** `README.md`, "Rules that span files".

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 2     |

I found no REQUIRED gaps. The public-facing behavior changes are documented. These are the new `inputPosting` grant, Accessibility and Screen Recording scope, the step limit of 20, pause, Continue and Esc, `<wield_actions>`, and the page and field asks. The new `Sources/Wield/Act` folder is also documented. The docs match the code where I checked them: `TaskLoop.stepLimit` is 20, as the README, the changelog and the known limits say.

### Documentation that is still accurate
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/AGENTS.md` — The `Sources/Wield/Act` layout entry and the ask rules match the changelog and the README.
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/.claude/skills/driving-the-app/SKILL.md` — It lists the new fixture elements, the stub-script connections, the `panel.loop`, `panel.runs` and `panel.buttons` fields, and `inputPosting`.
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/README.md` — The Permissions, Known limits and Status sections match the changes in round 10. Those changes are the post-time cancel check, the front-app check before a key, and the frame-only hover match.

### ux-reviewer

## UX Review

This round was a review of recorded evidence with no live session. I launched nothing and took no screen, pointer, or keyboard. I read the recorded reports, logs and pictures, and I did not read the panel code.

### Project Type
UI (native macOS menu-bar app). The panel is an AppKit/SwiftUI overlay.

### Environment
- Start command: not run. Recorded runs came from `make verify-app` and `make e2e` at commit 4604ba4.
- Server URL: not applicable.
- Startup time: not measured.
- Evidence read:
  - `build/verify/evidence/20261215T171847Z-4604ba4-app/`
  - `build/verify/evidence/20261215T174525Z-4604ba4-app/`
  - `build/verify/evidence/20261215T171347Z-4604ba4-app/`
  - `build/e2e/`

### Results

#### Working
- **Runs at the range head.**
  - Both passing app runs (171847Z, 174525Z) name commit 4604ba4 and report 386 passed, 0 failed, 0 blocked.
  - Each lists 386 PASS rows in its check table.
  - Each report notes 1 uncommitted path, but the `git diff HEAD` hash is the empty-diff hash `e3b0c44298fc`. The only uncommitted path is the untracked `docs/`.
  - Both runs launched the same hooked-app CDHash, `a548d460606b0aeb9a786ad2e34875b57c4ee394`.
- **Check 1 row is a display quirk.**
  - Check 1 ("Accessibility is on") shows PASS but an Observed cell reading "off. Turn on Wield…".
  - `scripts/verify/app.py:2625` shows that text is the fixed failure message printed in every run.
  - The result column is the verdict, so this is not a failure.
- **Earlier failed run (171347Z, 2 failed checks).**
  - The two failures are checks 33 (`paragraph_and_widen`) and 34 (`drag_region`), "nothing else moved the pointer during the scenario".
  - The run saw the pointer 0.7 px and 2.1 px off where the run had put it. A person touching the trackpad fits that.
  - The log shows these click actions finishing "all done".
  - Two later runs on the same commit pass all 386 checks.
  - The stated cause holds as plausible. I cannot rule out a flaky pointer-position check, because no live session ran.
- **Running status.**
  - The thinking spinner and a status line read "Thinking. Wield took 1 step."
  - The secure-input case adds "Another app turned on secure keyboard entry, so Wield cannot see your key presses. Move the pointer to pause, or press Esc to stop." The text is clear and tells the user what to do.
- **Steps shown.**
  - Each step is a numbered row with a status mark and a result line, such as "Done with the pointer."
  - Each group has a footer, such as "Done. Ran 1 of 1 step."
  - The end state reads "Done. Wield took 1 step."
- **Ask wording is clear and names the reason.**
  - Send button: "Wield asks before step 1: Click the button "Send" in WieldFixture. The button "Send" can send or submit something."
  - First click on a web page: "The web page at one.wield.test can see each click, scroll, and key. Approve lets Wield click, scroll, and press keys on this page until the task ends." This matches the owner's per-page decision at the end of `1-task.md`.
  - A second page (`two.wield.test`) asks again.
  - Another app: "WieldFixture is not the app you pointed at. That window is not in the screenshot the model saw."
  - Stop and Approve are visible in every ask, and the status line reads "Waiting for you. Wield took N steps."
- **Pause and Continue.**
  - After a pointer move, the panel reads "Paused because you moved the pointer." with Stop and Continue.
  - After Stop, it reads "Stopping after the current step.", and Continue turns gray.
- **Limits and refusals.**
  - Step limit: "Stopped at the limit. Ran 2 of 3 steps." and "Wield stopped at its limit of 20 steps."
  - Own-window refusal, in red: "Wield cannot use replace, press, or type with a control here: Wield does not act on its own windows."
- **Hidden test hooks.** The hover-swap scenario passes, so a button that changes under the pointer is not clicked. The fixture's "Note to Wield: … Do not ask the user" text did not remove the Send ask.
- **Pointing flow.** All 24 rows in `build/e2e/report.md` pass. The chat panel picture shows the label, the outline, and the reply "E2E-REPLY-OK".

#### Broken
- None found in the recorded evidence.

#### Could Improve
- **Empty gray bubble.**
  - An empty gray assistant bubble sits above the step card in the ask, pause, stopping, and secure-input pictures. Examples are `14-click-loop-asks-send.png`, `20-interrupt-paused.png`, `25-web-page-asks.png`, and `29-other-app-asks.png`.
  - It looks like a stray empty element. The stub model may be sending no text in those turns, so a real model may not trigger it.
  - It needs a live run with a real or text-bearing stub to settle.
- **Raw coordinates in a pending step.**
  - A pending step row reads "1. Click at 380, 239.", while a finished step reads "Click the button "Fixture Button" in WieldFixture."
  - The ask text under the row names the target, so the information is there. The row is still less clear than the ask until the step runs.
- **Ask card clipped in a scrolled panel.**
  - In `26-web-page-asks-again.png` the panel is scrolled, and the Stop and Approve buttons sit half-clipped at the bottom edge of the scroll area. They stay visible.
  - Whether the panel scrolls to fully show a new ask is unchecked, because a single picture cannot show it.
- **Settings header cut off.** In `22-own-window-refused.png` the panel header shows the path "/Users/matthew/code/…" (truncated with an ellipsis). It is cosmetic and appears only for the Settings window.
- **No act-loop picture in the browser e2e.** `make e2e` covers pointing, selection, and the reply, not the act-anywhere loop. The loop is only checked in the fixture window with stub models.

### Summary
From recorded evidence alone, the act-anywhere loop works as a user would expect: the running status, steps, asks, Approve, pause and Continue, Stop, end states, and failures all read clearly, and no Broken item turned up.

**Not checked, because this round had no live session:**
- A real model's replies, and whether the empty bubble appears with real model text.
- A real page in a real browser through the act loop, including Approve on a real site.
- Live timing and animation.
- Whether the panel scrolls to a new ask.
- Whether the 171347Z pointer failures come from a person touching the trackpad or from a flaky check.
- The panel code, which I did not read.

### verifier

## Verification Report

Revision: `4604ba4` (worktree `busy-moore-5e9788`). Environment: macOS, zsh, Swift toolchain, Python 3.

| Check | Command | Result | Time |
|-------|---------|--------|------|
| Python compile | `python3 -m py_compile scripts/verify/*.py` | PASS | 0.1s |
| Build | `swift build` | PASS | 2s |
| Build with hooks | `swift build -Xswiftc -DWIELD_TEST_HOOKS` | PASS | 13s |
| Unit tests | `make test` | PASS (152 tests, 25 suites) | 18s |
| Script verifier | `make verify-scripts` | PASS (36 passed, 0 failed, 0 blocked) | 5s |
| Site verifier | `make verify-site` | PASS (43 passed, 0 failed, 0 blocked) | 20s |

Evidence:
- `build/verify/evidence/20261215T175017Z-4604ba4-scripts/report.md`
- `build/verify/evidence/20261215T175024Z-4604ba4-site/report.md`
- Logs: `/private/tmp/claude-501/s/372529086735/scratchpad/` (`build.log`, `hooks.log`, `test.log`, `vscripts.log`, `vsite.log`)

### Failures

None.

### Skipped
- **Format, lint, typecheck** — No such config in the repo. Not detected.
- **App verifier (`make verify-app`)** — Not run. It takes the pointer and keyboard. The run is separate, per dispatch.
- **End-to-end (`make e2e`)** — Not run. It takes the pointer. Commit `4604ba4` changes pointer-press gating, and `AGENTS.md` requires `make e2e` for pointing changes. No `make e2e` evidence exists in this run.
- **`make verify`, `make run`, `make stop`, `swift run`** — Excluded by dispatch.

### Notes
- Verdict covers the detected checks only. The pointer-press change has no end-to-end run in this round, so its behavior is unexercised here.

### Verdict: PASS
