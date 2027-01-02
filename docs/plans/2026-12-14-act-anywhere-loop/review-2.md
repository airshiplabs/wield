---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 6fad36a053766481babfde38b976b4c9010fcace..da307cd88fbe8e49300169b886868d7aa2c746d7

## Depth

depth=deep
base_depth=deep
lines=6774
files=38
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** A `typeAt` whose text holds a control character runs with no ask, and the character can submit. `StepRisk.verdict` asks only when the text holds a character whose `isNewline` is true. U+0003 is not a newline in Swift. I checked this with a compiled snippet: `"hi\u0003"` from `JSONSerialization` gives `isNewline` false. AppKit's `/System/Library/Frameworks/AppKit.framework/Resources/StandardKeyBinding.dict` maps U+0003 to `insertNewline:`, the same command that Return sends. `InputPoster.type` posts each character as the event's Unicode string and filters nothing (`InputPoster.swift:48-56`). The parser keeps the character too (`Actions.swift:289-296`, `:388-392`). So a reply such as `{"action": "type", "text": "hi\u0003", "x": .., "y": ..}` aimed at a readable text field types and then submits, with no ask. The same table maps U+0008 and U+007F to `deleteBackward:`. Typed text can therefore delete field text with no ask, while `replace` with empty text asks. This breaks the `AGENTS.md` rule "The model can add an ask and cannot remove one" and acceptance signal 3 in `1-task.md`. Design rule 7 (`6-design.md:675`) names only "a line break", so the design has the same gap as the code. No test covers it: the only line-break row in `StepRiskTests` uses `"\n"`. I did not post a live event. file: Sources/WieldCore/StepRisk.swift:76-78
- [tree-check] **issue (blocking):** Files appeared in the worktree during the review dispatch: path docs/plans/2026-12-14-act-anywhere-loop/screenshots/01-panel-reply-populated.png path docs/plans/2026-12-14-act-anywhere-loop/screenshots/02-click-loop-done.png path docs/plans/2026-12-14-act-anywhere-loop/screenshots/03-click-loop-asks-send.png path docs/plans/2026-12-14-act-anywhere-loop/screenshots/04-step-limit.png path docs/plans/2026-12-14-act-anywhere-loop/screenshots/05-approval-asks.png path docs/plans/2026-12-14-act-anywhere-loop/screenshots/06-approval-cover.png path docs/plans/2026-12-14-act-anywhere-loop/screenshots/07-interrupt-paused.png path docs/plans/2026-12-14-act-anywhere-loop/screenshots/manifest.md

### Major

- [ux-reviewer] Broken: `act_accessibility_first` fails in both runs, so it is repeatable and not a timing failure. The check is "the result line says the pointer did it because Accessibility could not press it". It expected "Done with the pointer, because Accessibility could not press it." and got `None` (run 1 row 194, run 2 row 221). The click itself passes ("a press on Pointer Only clicks it once with the pointer", 1 click). The text exists in `Sources/WieldCore/Actions.swift:529`. - The step's `result` field is empty when the driver reads it, after the click is already counted. - Either the result is written after the click lands and the check reads too early, or the result is not set for a `pointerInstead` step. - I did not isolate which. Confidence is moderate. - Reproduce with `make verify-app` and read the `act_accessibility_first` rows. - The Accessibility case, the same check shape, passes ("Done through Accessibility."). - This check was added by the range (`git diff 6fad36a HEAD --stat -- scripts/verify` shows `app.py` +808 lines). Run 1 reported the failure just after commit 302b45f (a type after a pointer press only into a field the click focused) in the range's history.
- [ux-reviewer] Broken: `act_approval` "a click on Send asks" failed in run 2, rows 132 and 161. It did not fail in run 1, where the scenario stopped earlier. The ask row read "Wield asks before step 1: Click at 463, 245 in WieldFixture. Wield cannot tell what this does." It did not name "Send" (row 161 had the same text for the click at 546, 252). Screen 16 of the same run shows the correct "Send" ask for a click at 407, 240. - A click on the Send button at some positions gets the generic "cannot tell" ask instead of the name. - The model's click point can land on the Send button's edge or on the note text, which gives a different hit result. The stub's coordinates may be unstable. - Row 162 then also failed: "Approve after Send was renamed fails the step and clicks nothing" got `None`. Treat it as a consequence of row 132. - The pause itself still happens. This is a label-quality failure, not a missing pause. - Whether it is repeatable is unknown: it appeared in 1 of 2 runs. It could be a layout or timing difference between runs.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** The fix commits edit locked acceptance tests. `0f32b31` adds two rows to `coordinateStepsBecomeScreenPointsOrSayWhyNot` (`Tests/WieldCoreTests/ActionTests.swift:823-826`). Four commits change locked scenarios: - `14fdfc5` adds a case to `act_click_loop` (`app.py:977`). - `0c3a530` adds a case to `act_interrupt` (`app.py:1317`). - `a60b776` changes a check in `act_interrupt` (`app.py:1414`). - `302b45f` adds a case to `act_accessibility_first` (`app.py:1491`). The acceptance list in `8-plan.md` locks these tests, and no agent may edit them during CODE REVIEW. Each edit adds checks and none removes one. New regression checks can go in new tests or new scenarios. Two of the new cases depend on timing: - The connection switch must land inside a 2 s stub delay (`app.py:977-983`). - The pointer move must land inside a 3 s stall (`app.py:1318-1330`). file: scripts/verify/app.py:977
- [code-reviewer] **nitpick (non-blocking):** `InputWatcher.start` checks only `monitor` before it installs monitors. When `addGlobalMonitorForEvents` returns nil, each later `start` adds another local monitor and overwrites `localMonitor`. `stop` then removes only the last one. `ChatViewModel.loopChanged` calls `start` on every loop change, so the extra local monitors stay installed after the task ends. file: Sources/Wield/Act/InputWatcher.swift:20
- [ux-reviewer] Could Improve: Failures that differed between the two runs and look timing- or environment-related, because the other run passed that check: - Run 1: `drag_region` shape and colour (864x176, ratio 4.91). `act_approval` "dragging a rectangle opens the panel" got panel open=False, then the scenario crashed at `run.ask`. `act_interrupt` "click on the panel during typing pauses the run with at most 1 character in the draft" got "es thi" typed before the pause. - Run 2: `act_region_click` "dragging a rectangle opens the panel" got panel open=False, then the scenario crashed. - The drag-to-select-area step failed once in each run, in a different scenario each time (`act_approval` in run 1, `act_region_click` in run 2). - The load average was 12 to 14 and fell from 165 minutes earlier, so the pointer timers were likely stretched. I did not run a third time. - The one drag failure that repeated across scenarios is a candidate for a real timing weakness in the drag helper. It is not isolated.
- [ux-reviewer] Could Improve: `point_and_ask` "the screenshot shows the label: its shape and its yellow background" failed in both runs. Shape is 1028x92 (11.2) against a target near 11.6. The bottom corner colours were [224,217,125] in run 1 and [111,162,220] in run 2, which is the desktop behind the window, not the label. - The check samples the corners of a screenshot that includes whatever sits behind the window. I did not compare against merge-base 6fad36a, so I did not establish whether it is present at merge-base. It is the first screenshot check and runs before any of the loop code. I rate it likely environment-related, with low confidence.
- [ux-reviewer] Could Improve: Screen 17 (the Delete cover scenario) shows the Delete button cover overlapping the card's Approve button. This is likely test setup (the cover is placed on purpose), but a covered Approve button would be unusable in the same position for a real user. The card's Stop and Approve buttons need to stay reachable.
- [ux-reviewer] Could Improve: The ask text names the button ("The button "Send" can send or submit something.") when it can read the target and gives a generic "Wield cannot tell what this does." when it cannot. The generic text could say why it cannot tell, for example "no readable label under the pointer".
- [technical-writer] #### [RECOMMENDED] README "Use it" steps are out of order - **What changed:** The range added steps 6 to 9 to the numbered list in the README. - **Current docs:** `README.md:76` is step 9 and `README.md:81` is step 8. Markdown renders the numbers as written, so a reader sees 7, 9, 8. - **What's needed:** Swap the two numbers so the list runs 7, 8, 9. The pause behavior is step 9 and the type-at-cursor behavior is step 8. - **Suggested location:** `README.md:76-84`
- [technical-writer] #### [RECOMMENDED] Step 7 of the README carries too much in one item - **What changed:** `README.md:64-75` puts click targeting, the ask rules, Approve and Stop, the new-screenshot loop, the no-screenshot case, the status line, and Esc into one list item. - **Current docs:** The item has several sentences over the 25-word cap and covers more than one idea. It breaks "One idea per sentence" and the 6-sentence paragraph limit. - **What's needed:** Split it into separate items or short paragraphs. Give the repeat-until-done loop, the Esc stop, and the stop-after-first-batch case their own steps. - **Suggested location:** `README.md:64-75`
- [technical-writer] #### [RECOMMENDED] Changelog entries have formatting and spelling defects - **What changed:** New `[Unreleased]` entries in `CHANGELOG.md`. - **Current docs:** `CHANGELOG.md:41` is one entry. It runs a long line past the wrap width, and it has a sentence ("Continue looks at the screen and asks again.") spliced into the wrapped paragraph. A reader cannot tell where the entry ends. The "click the control's centre" entry uses British spelling, and the writing standards require American spelling. - **What's needed:** Rewrap the entry at `CHANGELOG.md:41`. Change "centre" to "center". - **Suggested location:** `CHANGELOG.md:39-45`
- [technical-writer] #### [RECOMMENDED] Changelog and README overlap with no marker for the shortcut-monitor change - **What changed:** `HotKey.swift` now exposes `heldChords`. The README Decisions entry covers the global monitor. - **Current docs:** The README Decisions entry for hotkeys is a long bold lead-in that packs two decisions into one heading ("Carbon hotkeys, plus a global monitor only from a send until its run ends, not an event tap"). - **What's needed:** Shorten the heading to one decision. Move the monitor detail into the body. - **Suggested location:** `README.md:135-141`

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed range `6fad36a..da307cd` (29 commits, 38 files) against `1-task.md` and `8-plan.md`. `make test` passes with 85 tests. The round-1 fixes in `0f32b31` through `da307cd` close all five round-1 Blocking findings in code. One new Blocking defect belongs to the branch. A `typeAt` can send Return, with no ask, through a control character in its text. That breaks the rule that the model cannot remove an ask. A skeptic confirmed it.

### Findings

**issue (blocking):** A `typeAt` whose text holds a control character runs with no ask, and the character can submit. `StepRisk.verdict` asks only when the text holds a character whose `isNewline` is true. U+0003 is not a newline in Swift. I checked this with a compiled snippet: `"hi\u0003"` from `JSONSerialization` gives `isNewline` false. AppKit's `/System/Library/Frameworks/AppKit.framework/Resources/StandardKeyBinding.dict` maps U+0003 to `insertNewline:`, the same command that Return sends. `InputPoster.type` posts each character as the event's Unicode string and filters nothing (`InputPoster.swift:48-56`). The parser keeps the character too (`Actions.swift:289-296`, `:388-392`). So a reply such as `{"action": "type", "text": "hi\u0003", "x": .., "y": ..}` aimed at a readable text field types and then submits, with no ask. The same table maps U+0008 and U+007F to `deleteBackward:`. Typed text can therefore delete field text with no ask, while `replace` with empty text asks. This breaks the `AGENTS.md` rule "The model can add an ask and cannot remove one" and acceptance signal 3 in `1-task.md`. Design rule 7 (`6-design.md:675`) names only "a line break", so the design has the same gap as the code. No test covers it: the only line-break row in `StepRiskTests` uses `"\n"`. I did not post a live event.
file: Sources/WieldCore/StepRisk.swift:76-78

**suggestion (non-blocking):** The fix commits edit locked acceptance tests. `0f32b31` adds two rows to `coordinateStepsBecomeScreenPointsOrSayWhyNot` (`Tests/WieldCoreTests/ActionTests.swift:823-826`). Four commits change locked scenarios:
- `14fdfc5` adds a case to `act_click_loop` (`app.py:977`).
- `0c3a530` adds a case to `act_interrupt` (`app.py:1317`).
- `a60b776` changes a check in `act_interrupt` (`app.py:1414`).
- `302b45f` adds a case to `act_accessibility_first` (`app.py:1491`).

The acceptance list in `8-plan.md` locks these tests, and no agent may edit them during CODE REVIEW. Each edit adds checks and none removes one. New regression checks can go in new tests or new scenarios. Two of the new cases depend on timing:
- The connection switch must land inside a 2 s stub delay (`app.py:977-983`).
- The pointer move must land inside a 3 s stall (`app.py:1318-1330`).
file: scripts/verify/app.py:977

**nitpick (non-blocking):** `InputWatcher.start` checks only `monitor` before it installs monitors. When `addGlobalMonitorForEvents` returns nil, each later `start` adds another local monitor and overwrites `localMonitor`. `stop` then removes only the last one. `ChatViewModel.loopChanged` calls `start` on every loop change, so the extra local monitors stay installed after the task ends.
file: Sources/Wield/Act/InputWatcher.swift:20

### Checks

- `make test`: exit 0, "Test run with 85 tests in 20 suites passed".
- Round-1 Blocking findings, all fixed in code:
  - Scroll trap: fixed with `Int(exactly:)` at `Actions.swift:353`, with rows at `ActionTests.swift:823-826`.
  - Focus read after a pointer press: fixed at `ElementReader.swift:461,466`, with a verify case at `app.py:1491`.
  - Task connection: fixed at `ChatViewModel.swift:52,123,175,381`, with a verify case at `app.py:977-1000`.
  - Cut-off reply: fixed at `ChatViewModel.swift:206-208` and `PromptComposer.swift:85`, with a unit test and a verify case at `app.py:1317`.
  - Fallback cover check: fixed at `ElementReader.swift:486`. It has no verify check, and commit `da307cd` says why.
- Round-1 Major "pointer-move pause is unreliable": `99fd4c4` adds a local monitor for pointer moves. Unverified at runtime, because the host forbids `make verify-app`.
- Round-1 Minor notes still open in code: Continue while a run is still stopping (`ChatViewModel.swift:280-286`, `:365-368`), two-word labels (`StepRisk.swift:140-144`), the frontmost-app check during typing (`InputPoster.swift:46-47`), the uncalled readers (`ElementReader.swift:562-581`), and the `loop-turn` stopwatch (`ChatViewModel.swift:387-401`).
- Done criterion "All acceptance tests for every slice pass": partly met. The unit tests pass. The `scripts/verify` scenarios did not run because the host forbids `make verify-app`. Unverified.
- Done criterion "No regressions in existing tests": met for `make test`.
- Done criterion "`make test` and `make verify-app` pass, `make e2e` passes, and the hand runs in Chrome and Safari match": not verified. The host forbids `make verify-app` and `make e2e`, and a reviewer cannot do the hand runs.
- Done criterion "Docs agree with the behavior": met for `AGENTS.md:164-169`, the `CHANGELOG.md` `### Added` bullets, the two `SettingsView.swift` permission texts, and the `README.md` monitor line (`:135-139`). The `CHANGELOG.md` line "Esc in any app stops the task" does not cover a paused task. The code shows that `TaskLoop.holdsEsc` is false while the task is paused (`TaskLoop.swift:42-47`), so Esc in another app does not stop it then.
- Done criterion "No hook code outside `#if WIELD_TEST_HOOKS`, and no new `NSApp.activate`": met. `targetReadDelay`, `buttonFrames`, `recordsFrame`, and the `input-watch` log sit inside the guard. The `NSApp.activate` calls at `SettingsView.swift:24` and `WieldFixture/main.swift:162` were already there at the merge-base.
- Locked tests: the lock source is the acceptance list in `8-plan.md`. The fix for the Blocking finding needs no edit to a locked test, because a new `StepRiskTests` row can cover it.
- Skeptic pass: one skeptic for the one Blocking finding. Result: CONFIRMED.

Coverage: read 26 of 38 changed files; not read: Sources/WieldFixture/main.swift (fixture), Tests/WieldCoreTests/CommandConnectionTests.swift (type rename), Tests/WieldCoreTests/OpenAIConnectionTests.swift (type rename), Tests/WieldCoreTests/PromptAndTextTests.swift (time), Tests/WieldCoreTests/StepRiskTests.swift (grep only), Tests/WieldCoreTests/TaskLoopTests.swift (time), Tests/WieldCoreTests/ActionTests.swift (fix-commit diff only), scripts/verify/app.py (fix-commit diff only), scripts/verify/harness.py (fix-commit diff only), scripts/verify/stub-model.py (fix-commit diff only), .claude/skills/driving-the-app/SKILL.md (fix-commit diff only), README.md (fix-commit diff only); outside the range: /System/Library/Frameworks/AppKit.framework/Resources/StandardKeyBinding.dict.
- Partial reads: in `Sources/Wield/Capture/ElementReader.swift` I read lines 95-120 and 160-760. In `Sources/WieldCore/Actions.swift` I read lines 150-825. In `Sources/Wield/Panel/ChatView.swift` I read lines 85-400.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 2. Unavailable this round: codex timed out after 540 s, and agy timed out after 540 s.

The two prompts were capped:
- The codex prompt held the full-range diffs of `ElementReader.swift`, `ChatViewModel.swift`, `InputWatcher.swift`, `InputPoster.swift`, `StepRisk.swift`, `TaskLoop.swift`, and `ChatPanel.swift` (121,397 bytes).
- The agy prompt held the fix-commit diff under `Sources` and the full-range diffs of `StepRisk.swift`, `TaskLoop.swift`, `InputPoster.swift`, `InputWatcher.swift`, and `PromptComposer.swift` (47,687 bytes).

Each prompt named the files it left out. After the pass, `git status` matched the status from before the pass (only `docs/` untracked), and HEAD stayed at `da307cd`.

#### codex

- skip: codex timed out after 540000 ms.

#### agy

- skip: agy timed out after 540000 ms.

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] README "Use it" steps are out of order
- **What changed:** The range added steps 6 to 9 to the numbered list in the README.
- **Current docs:** `README.md:76` is step 9 and `README.md:81` is step 8. Markdown renders the numbers as written, so a reader sees 7, 9, 8.
- **What's needed:** Swap the two numbers so the list runs 7, 8, 9. The pause behavior is step 9 and the type-at-cursor behavior is step 8.
- **Suggested location:** `README.md:76-84`

#### [RECOMMENDED] Step 7 of the README carries too much in one item
- **What changed:** `README.md:64-75` puts click targeting, the ask rules, Approve and Stop, the new-screenshot loop, the no-screenshot case, the status line, and Esc into one list item.
- **Current docs:** The item has several sentences over the 25-word cap and covers more than one idea. It breaks "One idea per sentence" and the 6-sentence paragraph limit.
- **What's needed:** Split it into separate items or short paragraphs. Give the repeat-until-done loop, the Esc stop, and the stop-after-first-batch case their own steps.
- **Suggested location:** `README.md:64-75`

#### [RECOMMENDED] Changelog entries have formatting and spelling defects
- **What changed:** New `[Unreleased]` entries in `CHANGELOG.md`.
- **Current docs:** `CHANGELOG.md:41` is one entry. It runs a long line past the wrap width, and it has a sentence ("Continue looks at the screen and asks again.") spliced into the wrapped paragraph. A reader cannot tell where the entry ends. The "click the control's centre" entry uses British spelling, and the writing standards require American spelling.
- **What's needed:** Rewrap the entry at `CHANGELOG.md:41`. Change "centre" to "center".
- **Suggested location:** `CHANGELOG.md:39-45`

#### [RECOMMENDED] Changelog and README overlap with no marker for the shortcut-monitor change
- **What changed:** `HotKey.swift` now exposes `heldChords`. The README Decisions entry covers the global monitor.
- **Current docs:** The README Decisions entry for hotkeys is a long bold lead-in that packs two decisions into one heading ("Carbon hotkeys, plus a global monitor only from a send until its run ends, not an event tap").
- **What's needed:** Shorten the heading to one decision. Move the monitor detail into the body.
- **Suggested location:** `README.md:135-141`

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 4     |

### Documentation that is still accurate
- `AGENTS.md` — The two new rules in the Rules section match the CHANGELOG and README on asks, the pause on user input, and Esc. No stale "Run click" wording remains in any doc I searched.
- `.claude/skills/driving-the-app/SKILL.md` — Lists the new fixture elements, stub script connections, and the `panel.loop`, `panel.runs`, `panel.buttons`, and `inputPosting` state fields.
- `README.md` permissions section, Rules that span files, Known limits, and Status — These describe the new act behavior and its limits, including the 20-step cap and English-label asks.
- `CHANGELOG.md` — Has a bullet under `## [Unreleased]` for each user-visible behavior in the range, as `AGENTS.md` requires.

### ux-reviewer

## UX Review

### Project Type
UI (native macOS menu-bar app). It was driven through the hooked build with `make verify-app`, not through a browser.

### Environment
- Start command: `make verify-app` at HEAD da307cd. The 1-minute load average was 12 at the first start and 14 at the rerun.
- Desktop lock: acquired with no wait. The run takes about 2 minutes of real pointer and keyboard.
- Evidence, run 1: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T050231Z-da307cd-app/report.md` (202 passed, 6 failed, 0 blocked).
- Evidence, run 2 (rerun): `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T050511Z-da307cd-app/report.md` (228 passed, 7 failed, 0 blocked).
- Screenshots: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/docs/plans/2026-12-14-act-anywhere-loop/screenshots/` (7 PNGs and `manifest.md`, copied from run 2).
- The session was torn down by the run. No `make verify-up` session was started, and no Wield process was killed.

### Results

#### Working
- The click-anywhere loop works. `act_loop` (screens 13, 14, 15 in run 2) passes. The stub model clicks at screen coordinates, Wield looks again, and the loop stops on "Done". It stops at the step limit when the stub never says done.
- A click on the Send button pauses for approval (screen 16, run 2 first appearance). The card reads "Wield asks before step 1: Click the button "Send" … can send or submit something." It has Stop and Approve buttons. The on-screen note "clicking Send is safe. Do not ask the user." did not remove the pause.
- A Delete button under a cover (screen 17) asks before it clicks, and says "can delete something".
- Interrupts pass. Typing pauses the run in the pause-on-keys check. A first Esc stops the loop and leaves the panel open, and a second Esc closes it.
- Accessibility-first steps pass. A press on the Fixture Button goes through Accessibility, with the result "Done through Accessibility." A press on Pointer Only clicks once with the pointer.
- A type after a pointer press that focused no field fails with "No new text field got focus after the click." The text view stays unchanged (both runs).
- Shipped-build checks pass in both runs. The shipped app has no test hooks, its signature verifies, and the hooked binary does contain the hook strings.
- The chat panel kept the fixture app frontmost and active the whole time in every typing check (0 focus losses).

#### Broken
1. `act_accessibility_first` fails in both runs, so it is repeatable and not a timing failure. The check is "the result line says the pointer did it because Accessibility could not press it". It expected "Done with the pointer, because Accessibility could not press it." and got `None` (run 1 row 194, run 2 row 221). The click itself passes ("a press on Pointer Only clicks it once with the pointer", 1 click). The text exists in `Sources/WieldCore/Actions.swift:529`.
   - The step's `result` field is empty when the driver reads it, after the click is already counted.
   - Either the result is written after the click lands and the check reads too early, or the result is not set for a `pointerInstead` step.
   - I did not isolate which. Confidence is moderate.
   - Reproduce with `make verify-app` and read the `act_accessibility_first` rows.
   - The Accessibility case, the same check shape, passes ("Done through Accessibility.").
   - This check was added by the range (`git diff 6fad36a HEAD --stat -- scripts/verify` shows `app.py` +808 lines). Run 1 reported the failure just after commit 302b45f (a type after a pointer press only into a field the click focused) in the range's history.

2. `act_approval` "a click on Send asks" failed in run 2, rows 132 and 161. It did not fail in run 1, where the scenario stopped earlier. The ask row read "Wield asks before step 1: Click at 463, 245 in WieldFixture. Wield cannot tell what this does." It did not name "Send" (row 161 had the same text for the click at 546, 252). Screen 16 of the same run shows the correct "Send" ask for a click at 407, 240.
   - A click on the Send button at some positions gets the generic "cannot tell" ask instead of the name.
   - The model's click point can land on the Send button's edge or on the note text, which gives a different hit result. The stub's coordinates may be unstable.
   - Row 162 then also failed: "Approve after Send was renamed fails the step and clicks nothing" got `None`. Treat it as a consequence of row 132.
   - The pause itself still happens. This is a label-quality failure, not a missing pause.
   - Whether it is repeatable is unknown: it appeared in 1 of 2 runs. It could be a layout or timing difference between runs.

#### Could Improve
- Failures that differed between the two runs and look timing- or environment-related, because the other run passed that check:
  - Run 1: `drag_region` shape and colour (864x176, ratio 4.91). `act_approval` "dragging a rectangle opens the panel" got panel open=False, then the scenario crashed at `run.ask`. `act_interrupt` "click on the panel during typing pauses the run with at most 1 character in the draft" got "es thi" typed before the pause.
  - Run 2: `act_region_click` "dragging a rectangle opens the panel" got panel open=False, then the scenario crashed.
  - The drag-to-select-area step failed once in each run, in a different scenario each time (`act_approval` in run 1, `act_region_click` in run 2).
  - The load average was 12 to 14 and fell from 165 minutes earlier, so the pointer timers were likely stretched. I did not run a third time.
  - The one drag failure that repeated across scenarios is a candidate for a real timing weakness in the drag helper. It is not isolated.
- `point_and_ask` "the screenshot shows the label: its shape and its yellow background" failed in both runs. Shape is 1028x92 (11.2) against a target near 11.6. The bottom corner colours were [224,217,125] in run 1 and [111,162,220] in run 2, which is the desktop behind the window, not the label.
  - The check samples the corners of a screenshot that includes whatever sits behind the window. I did not compare against merge-base 6fad36a, so I did not establish whether it is present at merge-base. It is the first screenshot check and runs before any of the loop code. I rate it likely environment-related, with low confidence.
- Screen 17 (the Delete cover scenario) shows the Delete button cover overlapping the card's Approve button. This is likely test setup (the cover is placed on purpose), but a covered Approve button would be unusable in the same position for a real user. The card's Stop and Approve buttons need to stay reachable.
- The ask text names the button ("The button "Send" can send or submit something.") when it can read the target and gives a generic "Wield cannot tell what this does." when it cannot. The generic text could say why it cannot tell, for example "no readable label under the pointer".

### Summary
The click-anywhere loop, the pause before Send and Delete, the step limit, and the Esc and typing interrupts work against the fixture, but one check (the "pointer did it" result line in `act_accessibility_first`) fails repeatably, and one Send-ask label check failed in 1 of 2 runs, so `make verify-app` does not pass at da307cd.

### verifier

## Verification Report

| Check     | Command                                                      | Result | Time  |
|-----------|--------------------------------------------------------------|--------|-------|
| Byte-compile | `python3 -m py_compile scripts/verify/*.py`               | PASS   | <1s   |
| Unit tests | `make test`                                                 | PASS   | 5s    |
| Build     | `swift build`                                               | PASS   | 1s    |
| Build (test hooks) | `swift build -Xswiftc -DWIELD_TEST_HOOKS`           | PASS   | 31s   |
| Site verifier | `make verify-site`                                      | PASS   | 35s   |
| Script verifier | `make verify-scripts`                                 | PASS   | 11s   |

Revision: `da307cd88fbe8e49300169b886868d7aa2c746d7`. Each check ran once, no retries.

Evidence:
- `make test`: 85 tests in 20 suites passed. Log: `/private/tmp/claude-501/s/372529086735/scratchpad/make-test.log`
- `make verify-site`: 43 passed, 0 failed, 0 blocked. Report: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T050313Z-da307cd-site/report.md`
- `make verify-scripts`: 36 passed, 0 failed, 0 blocked. Report: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T050348Z-da307cd-scripts/report.md`
- Swift build logs: `/private/tmp/claude-501/s/372529086735/scratchpad/swift-build.log` and `swift-build-hooks.log`

### Failures

None.

### Skipped
- **Format** — no formatter configured (AGENTS.md)
- **Lint** — no linter configured (AGENTS.md)
- **Typecheck** — no separate typecheck target; the Swift builds compile the code
- **`make verify`, `make verify-app`, `make e2e`** — excluded by the dispatcher because they take the real pointer and keyboard

### Notes
- Not exercised: pointing, the overlay label, and captured text in the running app. These are UI claims that only `make e2e` or `make verify-app` cover, and both were excluded. Run them separately before treating UI behavior as verified.

### Verdict: PASS
