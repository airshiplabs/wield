---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..ca76f1863bb96ef98bb06d5e35caf7515e3463f1

## Depth

depth=deep
base_depth=deep
lines=12335
files=48
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** An approved `typeAt` at a target that takes no text treats two different `about:blank` or `about:srcdoc` frames as one page. - `typeAtMayType` rejects only `.web(page: nil)`, then compares `focused.place == place` (`StepRisk.swift:98-100`). - The sibling rule `approvable` says every `about:blank` and `about:srcdoc` frame has the same address, whatever page holds it (`StepRisk.swift:374-379`). `webField` (`:118`) and `pageAsk` (`:357`) use that rule. - `pageAddress` does not normalize these addresses (`ElementReader.swift:1053-1058`). As a result, after the click Wield can type into a focused field in another `about:` frame that holds the point. That breaks the function's own comment ("a page whose address it could not read, never match"). It also breaks the README and CHANGELOG claim "in the same app and web page". The test `anApprovedTypeAtAtATargetThatIsNoTextFieldTypesIntoTheFieldTheClickFocused` has no `about:` row. Commit `0f2af0a` introduced this. Class: a page-identity check that skips `approvable`. I found no other instance in the range. Via codex, via agy. The skeptic confirmed it. file: Sources/WieldCore/StepRisk.swift:99
- [code-reviewer] **issue (blocking):** After a text write call returns success, the step's failure reason still says "Wield changed nothing". - Commit `4bc21ac` names the case: Chrome applies a path 1 write after the call returns, so the `fresh` read differs from `before`. - The step then throws `changedWhileWorking`, which reads "The text in <app> changed while Wield worked, so Wield changed nothing." (`ElementReader.swift:1681`, `:2223`). - `textStepFailed` now sets `acted` for this case, but it keeps that reason (`:1444-1449`). - `summary` and `historyNote` show it unchanged to the user and the model (`Actions.swift:871`, `:896`). A model told that nothing changed can propose the same `type` again. A `type` checks no snapshot (`ElementReader.swift:1473`), so the text can be entered twice. This also misses the commit's own goal, "the card did not show the write". `README.md:104` says such a write "counts as done", but the card says the step failed and changed nothing. Class: a failure reason that claims no change after `note.path` is set. Other instances: the `value-not-string` reason ("so Wield changed nothing", `:1744`) when `readValue` fails right after a successful write at `:1664` and `:1694`. Via agy. The skeptic confirmed it. file: Sources/Wield/Capture/ElementReader.swift:1681

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** For a target that takes no text, `focusTakesTypeAt` checks only that the focused field's frame holds the point, in the same app and place. It does not hit-test the point. A `.native` place names no window (`StepRisk.swift:12`). Example: a click on a label in a floating panel that never becomes key. The focused field in the main window under the panel passes, so Wield types into a field the user cannot see. This matches the design text "a focused element at the point". A hit test that finds the focused field, or the same window, would close this. Via agy. file: Sources/Wield/Capture/ElementReader.swift:1172
- [code-reviewer] **suggestion (non-blocking):** `escaped` matches each close tag exactly and case-sensitively. Screen text such as `</STEP_FAILURE>`, `</conversation >`, or `<WIELD_ACTIONS>` passes through unchanged. The merge base already escaped `</pointed_content>` this way. This range adds `</step_failure>` and `</conversation>` with the same weakness. A case-insensitive match on the tag name, without the `>`, covers every tag in one change. How a model reads these variants is unverified. Via agy. file: Sources/WieldCore/PromptComposer.swift:211
- [code-reviewer] **suggestion (non-blocking):** This round's commits edited locked acceptance tests. Each change traces to a review finding, so the human must confirm them at PR review. - `7958aa0` changed the expected ask text in rows of `theFirstMatchingRuleDecidesEachStep` (`StepRiskTests.swift:95`, `:593`, `:676`). - `6c8dff1` added a case to `act_approval` (`app.py:1332-1352`). file: Tests/WieldCoreTests/StepRiskTests.swift:95
- [code-reviewer] **nitpick (non-blocking):** `theAppNameAndElementRoleAreUntrustedTaggedAndTheRoleIsCut` builds its expected role by calling `TextFlattening.snippet` and then repeating the escape. If `snippet` changes, the expected value changes with it. A literal string would tie the test to the 48-character rule. file: Tests/WieldCoreTests/PromptAndTextTests.swift:64
- [code-reviewer] **nitpick (non-blocking):** Only tests use the new `AttributeRead: Equatable` conformance. Production code matches with `switch`. The conformance could live in the test target. file: Sources/WieldCore/TargetPlace.swift:20
- [ux-reviewer] Could Improve: Each step line shows coordinates, for example `2. Click at 224, 203.` and `1. Click at 168, 95.`. The target name appears only in the ask text below it. After a step has run, the line names the target (`Click the button "Fixture Button"`). A pending step could use the same wording, so the list reads the same before and after.
- [ux-reviewer] Could Improve: `Wield took 0 steps.` sits beside `Waiting for you.` and reads oddly. `Nothing has run yet.` would be plainer. Judged from the pictures only. Not checked in the panel code.
- [ux-reviewer] Could Improve: In `24-interrupt-paused.png` and `25-continue-while-stopping.png`, the round blue Stop square beside the input stays active while the run is paused or stopping. It is the same control as the Stop button in the status row. This may confuse a first-time user.
- [ux-reviewer] Could Improve: The long step-limit panel (`16-step-limit.png`) scrolls inside the panel, and the thin scroll bar is easy to miss. The final summary stays at the bottom, so a user can read it.
- [ux-reviewer] Could Improve: `26-own-window-refused.png` shows the panel header's path cut off (`/Users/runner/work/wi…`). It is a test path, so a real user is unlikely to see it.
- [technical-writer] #### [RECOMMENDED] README step 7 is one paragraph that holds about eight separate rules - **What changed:** `README.md` (the step 7 hunk) adds the click flow, the ask rules, the new-screenshot loop, the other-app ask, the per-page ask, and the no-Screen-Recording fallback to a single numbered step. - **Current docs:** `README.md` step 7. It runs about 25 lines, and several sentences are over the 25-word cap. One example is the "After each batch of steps…" sentence. - **What's needed:** The rule `One idea per sentence` and the 25-word STE-flavored cap are violated. A reader cannot find "when does Wield ask?" in under 30 seconds. Split the step into sub-steps or a short list: what Wield clicks, when it asks, how the loop ends, and the page ask. The "A page whose address Wield cannot read asks before every step" line also needs a sentence of its own. Keep the code and identifiers byte-identical. - **Suggested location:** `README.md`, step 7.
- [technical-writer] #### [RECOMMENDED] CHANGELOG entries narrate history and repeat each other - **What changed:** `CHANGELOG.md` adds about 25 bullets under `## [Unreleased]`. Many describe fixes to features that are also new in the same unreleased section. Examples are "Before, a replace or a type at the focused field ended the task as failed" and "It could start partway along the drag". - **Current docs:** `CHANGELOG.md` `### Added` and `### Fixed`. The form-change rule appears twice in `### Added`, in the "Once Wield takes a step…" bullet and in the ask-word bullets. The same rule is repeated in `README.md` step 8 and in `AGENTS.md`. The rules `Remove incidentals` and `restatement` apply. - **What's needed:** Fold fixes to unreleased features into the Added bullet for that feature. Drop the "before" narration. Break the long bullets, such as the ask-word list, into short sentences. Fix the stray short line wraps, for example the "Text on the screen cannot remove / an ask." break and the "Continue looks at the screen and asks again. The Continue / button…" run-on. - **Suggested location:** `CHANGELOG.md`, Unreleased section.
- [technical-writer] #### [RECOMMENDED] The README lists the user-facing ask word lists nowhere - **What changed:** `CHANGELOG.md` lists the labels that always ask (Don't Save, Sell, Confirm, OK, and so on), the rule that a non-English or symbol-only label asks, and the Sign in and Sign out exemption. `README.md` says only "a step that sends, deletes, buys, or submits". - **Current docs:** `CHANGELOG.md` only. The word list is a decision input for the user, and the changelog is not where a reader looks for current behavior. - **What's needed:** One README sentence that says unknown or non-English labels also ask, and that the word list is in `StepRisk`. The full list does not need to move. - **Suggested location:** `README.md`, near step 7.

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

This review covers `0c2d254a..ca76f18`: 125 commits in 48 files. The 16 commits after round 12 (`c2f347c` through `ca76f18`) got the closest read. They fix all four round-12 Blocking findings. Unit tests pass, and the GitHub Mac run of `make verify-app` and `make e2e` passes. Two Blocking findings remain, and both come from this round's fixes:
- An approved `typeAt` at a point that is not a text field treats any two `about:blank` frames as one page.
- After a text write call returns success, a failed step still tells the user and the model "Wield changed nothing".

### Findings

**issue (blocking):** An approved `typeAt` at a target that takes no text treats two different `about:blank` or `about:srcdoc` frames as one page.
- `typeAtMayType` rejects only `.web(page: nil)`, then compares `focused.place == place` (`StepRisk.swift:98-100`).
- The sibling rule `approvable` says every `about:blank` and `about:srcdoc` frame has the same address, whatever page holds it (`StepRisk.swift:374-379`). `webField` (`:118`) and `pageAsk` (`:357`) use that rule.
- `pageAddress` does not normalize these addresses (`ElementReader.swift:1053-1058`).

As a result, after the click Wield can type into a focused field in another `about:` frame that holds the point. That breaks the function's own comment ("a page whose address it could not read, never match"). It also breaks the README and CHANGELOG claim "in the same app and web page".

The test `anApprovedTypeAtAtATargetThatIsNoTextFieldTypesIntoTheFieldTheClickFocused` has no `about:` row. Commit `0f2af0a` introduced this. Class: a page-identity check that skips `approvable`. I found no other instance in the range. Via codex, via agy. The skeptic confirmed it.
file: Sources/WieldCore/StepRisk.swift:99

**issue (blocking):** After a text write call returns success, the step's failure reason still says "Wield changed nothing".
- Commit `4bc21ac` names the case: Chrome applies a path 1 write after the call returns, so the `fresh` read differs from `before`.
- The step then throws `changedWhileWorking`, which reads "The text in <app> changed while Wield worked, so Wield changed nothing." (`ElementReader.swift:1681`, `:2223`).
- `textStepFailed` now sets `acted` for this case, but it keeps that reason (`:1444-1449`).
- `summary` and `historyNote` show it unchanged to the user and the model (`Actions.swift:871`, `:896`).

A model told that nothing changed can propose the same `type` again. A `type` checks no snapshot (`ElementReader.swift:1473`), so the text can be entered twice.

This also misses the commit's own goal, "the card did not show the write". `README.md:104` says such a write "counts as done", but the card says the step failed and changed nothing.

Class: a failure reason that claims no change after `note.path` is set. Other instances: the `value-not-string` reason ("so Wield changed nothing", `:1744`) when `readValue` fails right after a successful write at `:1664` and `:1694`. Via agy. The skeptic confirmed it.
file: Sources/Wield/Capture/ElementReader.swift:1681

**suggestion (non-blocking):** For a target that takes no text, `focusTakesTypeAt` checks only that the focused field's frame holds the point, in the same app and place. It does not hit-test the point. A `.native` place names no window (`StepRisk.swift:12`).

Example: a click on a label in a floating panel that never becomes key. The focused field in the main window under the panel passes, so Wield types into a field the user cannot see. This matches the design text "a focused element at the point". A hit test that finds the focused field, or the same window, would close this. Via agy.
file: Sources/Wield/Capture/ElementReader.swift:1172

**suggestion (non-blocking):** `escaped` matches each close tag exactly and case-sensitively. Screen text such as `</STEP_FAILURE>`, `</conversation >`, or `<WIELD_ACTIONS>` passes through unchanged. The merge base already escaped `</pointed_content>` this way. This range adds `</step_failure>` and `</conversation>` with the same weakness. A case-insensitive match on the tag name, without the `>`, covers every tag in one change. How a model reads these variants is unverified. Via agy.
file: Sources/WieldCore/PromptComposer.swift:211

**suggestion (non-blocking):** This round's commits edited locked acceptance tests. Each change traces to a review finding, so the human must confirm them at PR review.
- `7958aa0` changed the expected ask text in rows of `theFirstMatchingRuleDecidesEachStep` (`StepRiskTests.swift:95`, `:593`, `:676`).
- `6c8dff1` added a case to `act_approval` (`app.py:1332-1352`).

file: Tests/WieldCoreTests/StepRiskTests.swift:95

**nitpick (non-blocking):** `theAppNameAndElementRoleAreUntrustedTaggedAndTheRoleIsCut` builds its expected role by calling `TextFlattening.snippet` and then repeating the escape. If `snippet` changes, the expected value changes with it. A literal string would tie the test to the 48-character rule.
file: Tests/WieldCoreTests/PromptAndTextTests.swift:64

**nitpick (non-blocking):** Only tests use the new `AttributeRead: Equatable` conformance. Production code matches with `switch`. The conformance could live in the test target.
file: Sources/WieldCore/TargetPlace.swift:20

### Checks

- **"All acceptance tests for every slice pass": met.**
  - I ran `make test`: 175 tests in 29 suites passed, exit 0.
  - App report `20261215T220053Z-ed8801d-app/report.md` shows PASS: 430 passed, 0 failed, 0 blocked.
  - It includes `act_label_asks` (rows 184-202), the click-to-edit `typeAt` case (rows 171-172), and both `act_stale_edit` cases paused through `stale-text` and `focus-changed` (rows 334, 339).
- **"No regressions in existing tests": met.** The e2e report shows 24 PASS rows and no FAIL.
- **"`make test` and `make verify-app` pass, `make e2e` passes": met for GitHub run 49657874000.** Its commit ed8801d is HEAD plus a proof commit, per the dispatch. The hand runs on `Tests/EndToEnd/act.html` in Chrome and Safari for slices 1, 7, and 8 are unverified. The range holds no record of them, and the host limits stop me from running them.
- **"Docs agree with the behavior": not met for two items.**
  - `README.md:104` says a write the app took "counts as done", but the card reports a failure that says nothing changed (finding 2).
  - README and CHANGELOG say "the same app and web page", which `about:` frames break (finding 1).
  - The AGENTS.md form-change rule matches `TaskLoop.changesNoFormValue` (`TaskLoop.swift:109`).
- **"No hook code outside `#if WIELD_TEST_HOOKS`, no new `NSApp.activate`": met.**
  - `stepStartWaits`, `pausedChecks`, and the `actionRun` state key sit inside the guards (`ElementReader.swift:143-157`, `:341-343`, `:455-462`, `AppDelegate.swift:246-390`).
  - `shipped_build` rows 427-430 pass.
- **Round-12 Blocking findings: all four fixed.**
  - `c2f347c`: a failed child-text read now makes the control unread.
  - `154e768`: the role, the app name, and failure reasons are tagged as untrusted.
  - `0f2af0a` and `cfa4def`: a `typeAt` at a non-field point can type after Approve.
  - `3c9fdf5`: the fixed `time.sleep(1)` waits are gone.
- **Locked tests:** the lock source is the `8-plan.md` acceptance list. Two locked tests changed this round (see the third suggestion).
- **Tree check after the vendor pass:** `git status` shows only the untracked `docs/`, and HEAD is still `ca76f18`. No vendor mutation.

Coverage: read 19 of 48 changed files; not read: Sources/Wield/Act/InputPoster.swift (unchanged since round 12), Sources/Wield/Act/InputWatcher.swift (unchanged since round 12), Sources/Wield/Capture/Screenshotter.swift (unchanged since round 12), Sources/Wield/Panel/ChatPanel.swift (unchanged since round 12), Sources/Wield/Panel/ChatView.swift (unchanged since round 12), Sources/Wield/Panel/ChatViewModel.swift (unchanged since round 12), Sources/Wield/Permissions.swift (unchanged since round 12), Sources/Wield/PointMode/HotKey.swift (unchanged since round 12), Sources/Wield/PointMode/OverlayWindow.swift (unchanged since round 12), Sources/Wield/PointMode/PointModeController.swift (unchanged since round 12), Sources/Wield/Settings/SettingsView.swift (unchanged since round 12), Sources/WieldCore/Connections/CommandConnection.swift (unchanged since round 12), Sources/WieldCore/Connections/ConnectionConfig.swift (unchanged since round 12), Sources/WieldCore/Connections/OpenAICompatibleConnection.swift (unchanged since round 12), Sources/WieldCore/Models.swift (unchanged since round 12), Sources/WieldCore/OwnWindows.swift (unchanged since round 12), Sources/WieldCore/Reread.swift (unchanged since round 12), Sources/WieldCore/ScreenPicture.swift (unchanged since round 12), Sources/WieldE2E/main.swift (unchanged since round 12), Tests/EndToEnd/act.html (fixture, unchanged since round 12), Tests/EndToEnd/fixture.html (fixture, unchanged since round 12), Tests/WieldCoreTests/CommandConnectionTests.swift (covered by the test run), Tests/WieldCoreTests/FieldSnapshotTests.swift (covered by the test run), Tests/WieldCoreTests/OpenAIConnectionTests.swift (covered by the test run), Tests/WieldCoreTests/RereadTests.swift (covered by the test run), Tests/WieldCoreTests/TargetPlaceTests.swift (covered by the test run), Tests/WieldCoreTests/TaskLoopTests.swift (covered by the test run), scripts/verify/harness.py (unchanged since round 12), scripts/verify/stub-model.py (unchanged since round 12); outside the range: none.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 13. Both prompts were capped.
- **codex prompt:** the round-12 diff of `Sources/`, `Tests/`, and `scripts/`, plus the full-range diff of `StepRisk.swift` and `PromptComposer.swift`.
- **agy prompt:** the round-12 diff of `Sources/` only.

Docs were dropped from both.

#### codex

- **Adopted, Blocking:** the non-field `typeAt` page check accepts `about:blank` and `about:srcdoc` frames as one page (finding 1). Agy reports the same defect.

#### agy

- **Adopted, Blocking:** the `about:` frame match (finding 1). This corroborates codex.
- **Adopted, Blocking:** the "changed nothing" reason after a successful write (finding 2).
- **Adopted, suggestion:** no hit test for the field focused after a non-field `typeAt` click.
- **Adopted, suggestion:** escaping is exact-match and case-sensitive.
- **Refuted:** a claim that the non-field ask hides the web-field ask, so Approve types into a web page without warning. One reason per ask is the design (`StepRisk.swift:240-246`). This ask grants nothing, so later text into that field asks again (`StepRisk.swift:327-332`).
- **Refuted:** a claim that `read` turning fatal Accessibility errors into `unread-control` is a defect. The step still fails before it acts (`ElementReader.swift:1531`). Only the message differs.
- **Unverifiable:**
  - a claim that a model reply quoting `</conversation>` closes the transcript tag. Model output is not screen text (`PromptComposer.swift:217-225`).
  - a claim that the app name, the title, and the address need a length cap and one-line flattening. They sit inside tags and are escaped (`PromptComposer.swift:125-131`).
  - a claim that the gate must judge every child's text, not only the first. The first child is the documented label source (`StepRisk.swift:26-27`).
  - a claim that `firstChildText` must reuse the children list that `readFields` already read. This is a speed and snapshot change with no measured cost (`ElementReader.swift:1329`, `:1989-1996`).
  - a claim that a press must read the page address again for a single-page-app route change (`ElementReader.swift:1062-1085`).

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] README step 7 is one paragraph that holds about eight separate rules
- **What changed:** `README.md` (the step 7 hunk) adds the click flow, the ask rules, the new-screenshot loop, the other-app ask, the per-page ask, and the no-Screen-Recording fallback to a single numbered step.
- **Current docs:** `README.md` step 7. It runs about 25 lines, and several sentences are over the 25-word cap. One example is the "After each batch of steps…" sentence.
- **What's needed:** The rule `One idea per sentence` and the 25-word STE-flavored cap are violated. A reader cannot find "when does Wield ask?" in under 30 seconds. Split the step into sub-steps or a short list: what Wield clicks, when it asks, how the loop ends, and the page ask. The "A page whose address Wield cannot read asks before every step" line also needs a sentence of its own. Keep the code and identifiers byte-identical.
- **Suggested location:** `README.md`, step 7.

#### [RECOMMENDED] CHANGELOG entries narrate history and repeat each other
- **What changed:** `CHANGELOG.md` adds about 25 bullets under `## [Unreleased]`. Many describe fixes to features that are also new in the same unreleased section. Examples are "Before, a replace or a type at the focused field ended the task as failed" and "It could start partway along the drag".
- **Current docs:** `CHANGELOG.md` `### Added` and `### Fixed`. The form-change rule appears twice in `### Added`, in the "Once Wield takes a step…" bullet and in the ask-word bullets. The same rule is repeated in `README.md` step 8 and in `AGENTS.md`. The rules `Remove incidentals` and `restatement` apply.
- **What's needed:** Fold fixes to unreleased features into the Added bullet for that feature. Drop the "before" narration. Break the long bullets, such as the ask-word list, into short sentences. Fix the stray short line wraps, for example the "Text on the screen cannot remove / an ask." break and the "Continue looks at the screen and asks again. The Continue / button…" run-on.
- **Suggested location:** `CHANGELOG.md`, Unreleased section.

#### [RECOMMENDED] The README lists the user-facing ask word lists nowhere
- **What changed:** `CHANGELOG.md` lists the labels that always ask (Don't Save, Sell, Confirm, OK, and so on), the rule that a non-English or symbol-only label asks, and the Sign in and Sign out exemption. `README.md` says only "a step that sends, deletes, buys, or submits".
- **Current docs:** `CHANGELOG.md` only. The word list is a decision input for the user, and the changelog is not where a reader looks for current behavior.
- **What's needed:** One README sentence that says unknown or non-English labels also ask, and that the word list is in `StepRisk`. The full list does not need to move.
- **Suggested location:** `README.md`, near step 7.

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 3     |

### Documentation that is still accurate
- `AGENTS.md` (lines 168-189 and the new `Sources/Wield/Act` layout line) matches the code. `TaskLoop.changesNoFormValue` at `Sources/WieldCore/TaskLoop.swift:109` returns true for look, scroll, Tab with Shift only, a click into a text field, and a click or press on a button or a link. This matches the form-change rule, and `stepLimit` is 20 as documented.
- `README.md` steps 8 and 9, and the design notes on page, field, and other-app asks, match the `AGENTS.md` rules and the changelog. I found no conflict between them.
- `.claude/skills/driving-the-app/SKILL.md` adds the new fixture elements, the stub-script connections, and the `panel.loop`, `panel.runs`, `panel.buttons`, and `inputPosting` state fields. They are consistent with the `AGENTS.md` verify rules.
- `CHANGELOG.md` has an `[Unreleased]` entry for the user-visible changes, as `AGENTS.md` requires.

### ux-reviewer

## UX Review

This round reviewed recorded evidence from a GitHub Mac run. No live session was run. Run: https://github.com/airshiplabs/wield/actions/runs/49657874000, app report commit ed8801d, which is GitHub's merge of the proof commit into main. The merge adds a workflow file and a stub-model hunk to this HEAD, ca76f18.

Not checked:
- Real-model behavior. Every reply came from a stub model or stub command.
- Real browser pages. The web checks used a fixture window.
- Real VoiceOver or large-text use.
- Timing and feel on the user's own Mac.
- Panel layout in other apps, other screen sizes, and a second display.
- Any state with no picture.

### Project Type
UI (native macOS menu-bar app)

### Environment
- Start command: none run. Evidence came from `make verify-app` and `make e2e` on a GitHub Mac, macOS 26.7.3.
- Evidence read: `/private/tmp/claude-501/s/372529086735/scratchpad/run5-49657874000/desktop-evidence/verify/evidence/20261215T220053Z-ed8801d-app/` (`report.md`, 34 pictures in `screens/`, app logs) and `/private/tmp/claude-501/s/372529086735/scratchpad/run5-49657874000/desktop-evidence/e2e/report.md`.
- Startup time: not measured.
- I wrote no screenshot manifest, because this round had no live session.

### Results

#### Working
- The app report passes: 430 passed, 0 failed, 0 blocked. The `make e2e` report passes all 23 checks. The app logs hold no error or crash lines beyond the stub's deliberate failures.
- The ask for a symbol label (`21-ask-symbol-label.png`) reads `The label of the button "→" has no letter or digit, so Wield cannot tell what it does.` The Stop and Approve buttons are visible and the text is not cut off. Stop left the button unclicked (0 clicks).
- The ask for a non-English label (`22-ask-foreign-label.png`) reads `The label of the button "Löschen" has letters outside English, so Wield cannot tell what it does.` The wording is plain. Stop left the button unclicked.
- The ask after a form change (`23-ask-form-changed.png`) shows the Down Arrow step as done with a green check. The next step then asks, with the wording `An earlier step in this task can change a form, so clicking this button can submit it.` Stop left the button unclicked.
- Ask wording elsewhere is concrete:
  - The Send ask reads `The button "Send" can send or submit something.`
  - The web-page ask names the page, `one.wield.test`, and says what Approve covers: `Approve lets Wield click, scroll, and press keys on this page until the task ends.`
  - The web-field ask shows the text to be typed (`4.2`) and says `Approve also covers later text into this field until the task ends.`
  - The other-app ask reads `WieldFixture is not the app you pointed at. That window is not in the screenshot the model saw.`
- Pause and Continue work:
  - The paused panel (`24-interrupt-paused.png`) says `Paused because you moved the pointer.` and offers Stop and Continue.
  - While the step is still finishing (`25-continue-while-stopping.png`), the panel says `Stopping after the current step.` and Continue is greyed out. The checks confirm that Continue starts no turn at that point and works once the step ends.
  - A key press or a click under the panel also pauses the run. Moving to the panel and typing in it does not.
- End states are readable:
  - A finished run reads `Done. Ran 1 of 1 step.`
  - The step limit reads `Stopped at the limit. Ran 2 of 3 steps.` and `Wield stopped at its limit of 20 steps.`, with the unrun step marked `Not run`.
  - Stop reads `Stopped. Ran 0 of 1 step.`
  - An HTTP 500 on turn 2 ends the run as failed and shows the error in the panel.
- Wield never touches its own windows. `26-own-window-refused.png` shows red text: `Wield cannot use replace, press, or type with a control here: Wield does not act on its own windows.`
- The status line while Wield thinks warns about secure keyboard entry and says what to do: `Move the pointer to pause, or press Esc to stop.` (`15-secure-input-status.png`).
- Approve works. In the `act_approval` checks, Approve clicks Send once and the loop goes on to turn 2. Approve after Send was renamed clicks nothing and fails the step. Stop and Esc at an ask click nothing.

#### Broken
- None found in the recorded evidence.

#### Could Improve
- Each step line shows coordinates, for example `2. Click at 224, 203.` and `1. Click at 168, 95.`. The target name appears only in the ask text below it. After a step has run, the line names the target (`Click the button "Fixture Button"`). A pending step could use the same wording, so the list reads the same before and after.
- `Wield took 0 steps.` sits beside `Waiting for you.` and reads oddly. `Nothing has run yet.` would be plainer. Judged from the pictures only. Not checked in the panel code.
- In `24-interrupt-paused.png` and `25-continue-while-stopping.png`, the round blue Stop square beside the input stays active while the run is paused or stopping. It is the same control as the Stop button in the status row. This may confuse a first-time user.
- The long step-limit panel (`16-step-limit.png`) scrolls inside the panel, and the thin scroll bar is easy to miss. The final summary stays at the bottom, so a user can read it.
- `26-own-window-refused.png` shows the panel header's path cut off (`/Users/runner/work/wi…`). It is a test path, so a real user is unlikely to see it.

### Summary
The recorded evidence shows the act-anywhere loop behaving as a user would expect: clear asks, working Approve, Stop, and Pause/Continue, and readable end states. The three new asks (symbol label, non-English label, click after a form change) are correct and not cut off. I found no defect from the evidence. The unchecked items above are limits of this round.

### verifier

## Verification Report

Revision: ca76f1863bb96ef98bb06d5e35caf7515e3463f1 (review range end). Worktree: /Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788. Logs: /private/tmp/claude-501/s/372529086735/scratchpad/verify-r13/

| Check     | Command                                         | Result | Time  |
|-----------|-------------------------------------------------|--------|-------|
| Format    | none configured                                 | SKIP   | -     |
| Lint      | none configured                                 | SKIP   | -     |
| Compile   | `python3 -m py_compile scripts/verify/*.py`     | PASS   | 0s    |
| Build     | `swift build`                                   | PASS   | 10s   |
| Build (hooks) | `swift build -Xswiftc -DWIELD_TEST_HOOKS`   | PASS   | 11s   |
| Scripts   | `make verify-scripts`                           | PASS   | 6s    |
| Site      | `make verify-site`                              | PASS   | 21s   |
| Test      | `make test`                                     | PASS   | 14s   |

### Failures

None.

### Skipped
- **Format** — no formatter config in repo (no `.swiftformat`, no formatter script).
- **Lint** — no linter config in repo (no `.swiftlint.yml`).

### Notes
- `swift build` waited on another SwiftPM instance (PID 93360) before building. Exit 0.
- `make test`: 175 tests in 29 suites passed. Exit 0.
- `make verify-scripts`: 36 passed, 0 failed, 0 blocked. Report: /Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T221146Z-ca76f18-scripts/report.md
- `make verify-site`: 43 passed, 0 failed, 0 blocked. Report: /Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T221154Z-ca76f18-site/report.md
- Recorded evidence, not run here (desktop checks barred by the dispatcher):
  - `make verify-app` at ed8801d: **PASS**, 430 passed, 0 failed, 0 blocked. Report: /private/tmp/claude-501/s/372529086735/scratchpad/run5-49657874000/desktop-evidence/verify/evidence/20261215T220053Z-ed8801d-app/report.md
  - `make e2e` at ed8801d: 24 PASS rows, 0 FAIL rows. The report has no verdict line; the pass count is from table rows. Report: /private/tmp/claude-501/s/372529086735/scratchpad/run5-49657874000/desktop-evidence/e2e/report.md
- The UI surface (pointing, overlay, captured text) was not exercised at ca76f18. Those claims rest on the recorded evidence above, which ran at ed8801d (GitHub's merge of the proof commit). Treat them as unverified at this HEAD.
- `make test` ran although the verifier definition excludes the playbook's test entry. The dispatcher listed it as a project check, so it ran.

### Verdict: PASS
