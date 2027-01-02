---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..048111e4869d95b3c651358be93ce15f621c7265

## Depth

depth=deep
base_depth=deep
lines=11873
files=46
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** When the read of a control's child text fails, Wield drops that label source and still treats the control as read. Since `3628193`, the gate checks the first child text as a label (`StepRisk.swift:432-434`). But `controlLabels` calls `firstChildText`, which returns nil when the children read or a child's attribute read fails (`ElementReader.swift:1931-1946`). `compactMap` then discards that nil (`:1252`). `NodeFields.gateUnread` does not cover children, and its own comment says the gate never reads them (`:2104-2112`). Result: a button whose title is "Next" runs with no ask even when its unread child text is "Delete". AGENTS.md says Wield asks before a step whose target it cannot read. Class: a failed read of an attribute the gate uses is treated as absent. Instances: `describeTarget` (`ElementReader.swift:996`) and `controlTarget` (`ElementReader.swift:1052`). Via codex, via agy. The skeptic confirmed it. file: Sources/Wield/Capture/ElementReader.swift:1251
- [code-reviewer] **issue (blocking):** The `Element: <role>` line goes into the system prompt unescaped, with no length cap, and outside the `<pointed_window>`, `<pointed_content>`, and `<pointed_controls>` tags. Its value is `kAXRoleDescriptionAttribute` (`ElementReader.swift:187`). Chrome and Safari expose `aria-roledescription` as that attribute, so a web page can set it to any text. Commit `18f56a0` tagged and escaped the window title and document address for the same reason: a page sets them. Class: screen-sourced text in the prompt outside the untrusted tags. A second instance has a 48-character limit: a step's failure reason quotes the control label (`cardName`, `ElementReader.swift:1454-1456`), and `historyNote` puts that reason into the assistant message with no tag (`Actions.swift:896`). Confidence is high for the code path and moderate for the browser mapping, which nobody ran. Via agy. The skeptic confirmed it. file: Sources/WieldCore/PromptComposer.swift:128
- [code-reviewer] **issue (blocking):** Since `a75455a`, an approved `typeAt` at a target with `takesText == false` and no editable element within 3 parents always fails after it posts the click. Examples are a click-to-edit label and a Chrome web area whose Accessibility tree is not built yet. The steps: 1. `StepRisk` asks "Wield cannot tell that x, y is a text field" (`StepRisk.swift:267-270`). 2. After Approve, `focusIsJudgedField` finds `sameElement` false, because `editableElement(from:)` of the read element is nil (`ElementReader.swift:1141-1142`). 3. `describeTarget(focused)` reads `takesText == true`, so it never equals the judged target (`StepRisk.swift:83-85`). 4. Each poll fails, and the step ends with `no-field-focus` (`ElementReader.swift:516-524`). This contradicts `6-design.md:1334` ("fails with `no-field-focus` unless Chrome reports a focused element at the point that takes text") and decision 33, step 3. The ask offers an Approve that clicks and can never type. Via agy. The skeptic confirmed it. file: Sources/Wield/Capture/ElementReader.swift:1139
- [code-reviewer] **issue (blocking):** Two `act_stale_edit` cases wait a fixed `time.sleep(1)` after the run shows `running`. They assume the target read and the gate finish within that second. On a slow or loaded Mac, the click lands before the last cancel check (`ElementReader.swift:416-418`). The run then pauses through that check, and the case passes without testing the `FailedStep.isPause` rule that `629da98` added it for. The assertions cannot tell the two paths apart. Nothing reports that the run has reached the `stepStartDelay` wait (`ElementReader.swift:440-444`), so the test has no condition to wait on. This breaks the testing rule "Replace every fixed `sleep(N)` with a wait-for-condition primitive" and the CPU-speed flaky-test red flag. Both fixed sleeps that the range adds are in this commit. The skeptic confirmed it. file: scripts/verify/app.py:2014

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** `checkedFields` compares only the first label (`controlLabel`) with the scan's `fullLabel`. The gate now judges every label source. For a `press`, the gate reads all labels (`ElementReader.swift:1052`), but the check right before `AXPress` (`:1334`) compares only the first one. A description or child text that changes between the gate and the press does not fail the step. The click path compares `labels` after the pointer arrives (`StepRisk.swift:77`). Via agy. file: Sources/Wield/Capture/ElementReader.swift:1477
- [code-reviewer] **suggestion (non-blocking):** Commits in the CODE REVIEW loop edited locked acceptance tests: - `5c52d9c` flipped the row "after typing and then a button click, the next click on Next still asks" in `theFirstMatchingRuleDecidesEachStep`. That reverses the button-click reset of design decision 8, which the slice 1 acceptance text names. - `048111e` edited `act_accessibility_first` (`app.py:1752-1769`). The behavior changes trace to security findings. The human must confirm the design change at PR review. file: Tests/WieldCoreTests/StepRiskTests.swift:143
- [code-reviewer] **nitpick (non-blocking):** `"no-field-focus"` in `FailedStep.changeChecks` can never produce a pause. Its only emitter sets `acted = true` (`ElementReader.swift:521-522`). `waitForFieldFocus` returns `.cancelled`, not `.timedOut`, when the run is cancelled (`:1110`). Via agy. file: Sources/WieldCore/Actions.swift:576
- [ux-reviewer] Could Improve: **Three new asks have no recorded run.** The evidence has no row that shows these on screen: - the symbol-only label ("has no letter or digit, so Wield cannot tell what it does", `StepRisk.swift:442`) - the after-a-form-change ask (`StepRisk.swift:445`) - the non-English label ask (`StepRisk.swift:437`) A grep of `report.md` for those phrases finds none. Only the child-text ask has a row.
- [ux-reviewer] Could Improve: **Form-change wording.** The text is "It clicks a button after an earlier step in this task that can change a form, so the click can submit it." It follows the ask lead-in "Click the button …", so "It" is vague and the sentence repeats the lead-in. For example: "An earlier step in this task can change a form, so clicking this button can submit it."
- [ux-reviewer] Could Improve: **Same name for two windows (screen 29).** The ask says "WieldFixture is not the app you pointed at", but the header also says WieldFixture. The fixture's second window uses the same app name, so a real user could read this as a contradiction. This is probably a fixture artifact. Check how the app names the pointed-at app against the other window's app.
- [ux-reviewer] Could Improve: **Coordinates before the ask.** Before the ask text, the step title reads "1. Click at 380, 203." (screen 14). The ask line names the button, but the title does not.
- [ux-reviewer] Could Improve: **Done step under a pause (screen 20).** The card says "Done. Ran 1 of 1 step." while Stop and Continue show under "Paused because you moved the pointer." A user may wonder what Continue does after the step is done. The pause is real, and Continue starts a new look.
- [technical-writer] #### [RECOMMENDED] CHANGELOG label list omits the words added in 0ef0e38 - **What changed:** `StepRisk.swift` (the "confirm something" group) now asks before a click on a control labeled Execute or Finalize, and on Executes or Finalized, because each word is a prefix. Proceed is in the same group. - **Current docs:** `CHANGELOG.md` lists the labels that ask, from Don't Save through Uninstall, and from Sell through Public. It names neither Execute nor Finalize. The two entries cover different words, so the reader gets no single list. - **What's needed:** Add Execute and Finalize to the list in one of those two entries. Name the "confirm something" group, or add a short entry for it. The README makes no claim about the individual words, so it needs no edit. - **Suggested location:** `CHANGELOG.md`, under `## [Unreleased]`, "Added".
- [technical-writer] #### [RECOMMENDED] CHANGELOG has no entry for tagging the window title and document address as untrusted - **What changed:** 18f56a0 and `PromptComposer.describe` (`Sources/WieldCore/PromptComposer.swift:119`) now escape the window title and the document address as untrusted text before they go to the model. - **Current docs:** `README.md:175` says "Text read from the screen is untrusted". That sentence still holds. `CHANGELOG.md` has no entry for this fix. The rule in `AGENTS.md` says a change a user would notice gets a bullet. - **What's needed:** One "Fixed" or "Changed" bullet, such as the model now treats a page's title and address as untrusted data, or a note that the change is not user-visible. Skip this if the project does not count a prompt-injection hardening change as user-visible. - **Suggested location:** `CHANGELOG.md`, under `## [Unreleased]`.
- [technical-writer] #### [RECOMMENDED] AGENTS.md rules omit the form-changed ask - **What changed:** `TaskLoop.formChangedThisTask` and `StepRisk.pointerAsk` make every button or link click ask once an earlier step in the task can change a form. A button click no longer clears this (5c52d9c, 50431e5 and later). - **Current docs:** `README.md:86-97` and `CHANGELOG.md` describe the rule. `AGENTS.md` `## Rules` lists the other ask triggers: typing into a web field, other apps, page approval, and unreadable targets. It does not list this one. A contributor who changes `TaskLoop.stepTaken` or `changesNoFormValue` gets no rule that says the flag must stay set for the rest of the task. - **What's needed:** One bullet saying a click on a button or link asks for the rest of the task after any step not known to change no form value, and that a button click does not clear it. - **Suggested location:** `AGENTS.md`, `## Rules`, next to the other ask bullets.

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

This review covers the range `0c2d254a..048111e`: 109 commits in 46 files. The 11 commits after round 11 (`bf604ef` through `048111e`) got the closest read. Unit tests pass, and the GitHub Mac run of `make verify-app` and `make e2e` passes. Four Blocking findings remain, and three of them come from this round's fixes:
- A failed read of a control's child label leaves that control as read.
- A page-set role string goes into the system prompt outside the untrusted tags.
- An approved `typeAt` at a target that is not a text field can never type.
- A verify case depends on a fixed 1 s sleep.

### Findings

**issue (blocking):** When the read of a control's child text fails, Wield drops that label source and still treats the control as read. Since `3628193`, the gate checks the first child text as a label (`StepRisk.swift:432-434`). But `controlLabels` calls `firstChildText`, which returns nil when the children read or a child's attribute read fails (`ElementReader.swift:1931-1946`). `compactMap` then discards that nil (`:1252`). `NodeFields.gateUnread` does not cover children, and its own comment says the gate never reads them (`:2104-2112`). Result: a button whose title is "Next" runs with no ask even when its unread child text is "Delete". AGENTS.md says Wield asks before a step whose target it cannot read. Class: a failed read of an attribute the gate uses is treated as absent. Instances: `describeTarget` (`ElementReader.swift:996`) and `controlTarget` (`ElementReader.swift:1052`). Via codex, via agy. The skeptic confirmed it.
file: Sources/Wield/Capture/ElementReader.swift:1251

**issue (blocking):** The `Element: <role>` line goes into the system prompt unescaped, with no length cap, and outside the `<pointed_window>`, `<pointed_content>`, and `<pointed_controls>` tags. Its value is `kAXRoleDescriptionAttribute` (`ElementReader.swift:187`). Chrome and Safari expose `aria-roledescription` as that attribute, so a web page can set it to any text. Commit `18f56a0` tagged and escaped the window title and document address for the same reason: a page sets them. Class: screen-sourced text in the prompt outside the untrusted tags. A second instance has a 48-character limit: a step's failure reason quotes the control label (`cardName`, `ElementReader.swift:1454-1456`), and `historyNote` puts that reason into the assistant message with no tag (`Actions.swift:896`). Confidence is high for the code path and moderate for the browser mapping, which nobody ran. Via agy. The skeptic confirmed it.
file: Sources/WieldCore/PromptComposer.swift:128

**issue (blocking):** Since `a75455a`, an approved `typeAt` at a target with `takesText == false` and no editable element within 3 parents always fails after it posts the click. Examples are a click-to-edit label and a Chrome web area whose Accessibility tree is not built yet. The steps:
1. `StepRisk` asks "Wield cannot tell that x, y is a text field" (`StepRisk.swift:267-270`).
2. After Approve, `focusIsJudgedField` finds `sameElement` false, because `editableElement(from:)` of the read element is nil (`ElementReader.swift:1141-1142`).
3. `describeTarget(focused)` reads `takesText == true`, so it never equals the judged target (`StepRisk.swift:83-85`).
4. Each poll fails, and the step ends with `no-field-focus` (`ElementReader.swift:516-524`).

This contradicts `6-design.md:1334` ("fails with `no-field-focus` unless Chrome reports a focused element at the point that takes text") and decision 33, step 3. The ask offers an Approve that clicks and can never type. Via agy. The skeptic confirmed it.
file: Sources/Wield/Capture/ElementReader.swift:1139

**issue (blocking):** Two `act_stale_edit` cases wait a fixed `time.sleep(1)` after the run shows `running`. They assume the target read and the gate finish within that second. On a slow or loaded Mac, the click lands before the last cancel check (`ElementReader.swift:416-418`). The run then pauses through that check, and the case passes without testing the `FailedStep.isPause` rule that `629da98` added it for. The assertions cannot tell the two paths apart. Nothing reports that the run has reached the `stepStartDelay` wait (`ElementReader.swift:440-444`), so the test has no condition to wait on. This breaks the testing rule "Replace every fixed `sleep(N)` with a wait-for-condition primitive" and the CPU-speed flaky-test red flag. Both fixed sleeps that the range adds are in this commit. The skeptic confirmed it.
file: scripts/verify/app.py:2014

**suggestion (non-blocking):** `checkedFields` compares only the first label (`controlLabel`) with the scan's `fullLabel`. The gate now judges every label source. For a `press`, the gate reads all labels (`ElementReader.swift:1052`), but the check right before `AXPress` (`:1334`) compares only the first one. A description or child text that changes between the gate and the press does not fail the step. The click path compares `labels` after the pointer arrives (`StepRisk.swift:77`). Via agy.
file: Sources/Wield/Capture/ElementReader.swift:1477

**suggestion (non-blocking):** Commits in the CODE REVIEW loop edited locked acceptance tests:
- `5c52d9c` flipped the row "after typing and then a button click, the next click on Next still asks" in `theFirstMatchingRuleDecidesEachStep`. That reverses the button-click reset of design decision 8, which the slice 1 acceptance text names.
- `048111e` edited `act_accessibility_first` (`app.py:1752-1769`).

The behavior changes trace to security findings. The human must confirm the design change at PR review.
file: Tests/WieldCoreTests/StepRiskTests.swift:143

**nitpick (non-blocking):** `"no-field-focus"` in `FailedStep.changeChecks` can never produce a pause. Its only emitter sets `acted = true` (`ElementReader.swift:521-522`). `waitForFieldFocus` returns `.cancelled`, not `.timedOut`, when the run is cancelled (`:1110`). Via agy.
file: Sources/WieldCore/Actions.swift:576

### Checks

- Done criterion "All acceptance tests for every slice pass": met. I ran `make test`: 161 tests in 28 suites passed, exit 0. The app report `20261215T205043Z-501b942-app/report.md` shows PASS with 406 passed, 0 failed, 0 blocked. It holds `act_click_loop`, `act_step_limit`, `act_region_click`, `act_approval`, `act_interrupt`, and `act_accessibility_first`.
- Done criterion "No regressions in existing tests": met. The e2e report shows 24 PASS rows and no FAIL.
- Done criterion "`make test` and `make verify-app` pass, `make e2e` passes": met for the GitHub run 49644002921 (commit 501b942 = HEAD plus a proof commit). The hand runs on `Tests/EndToEnd/act.html` in Chrome and Safari for slices 1, 7, and 8 are unverified. The range holds no record of them, and the host limits stop me from running them.
- Done criterion "Docs agree with the behavior": not met, for one item. `6-design.md:1334` disagrees with the code in `ElementReader.swift:1139-1145` (finding 3). README lines 219-226 describe the new focus rule. The README and CHANGELOG entries for the round-11 rules match `StepRisk.swift` and `TaskLoop.swift`.
- Done criterion "No hook code outside `#if WIELD_TEST_HOOKS`, no new `NSApp.activate`": met. `shipped_build` rows 403-406 pass. The range adds no `NSApp.activate` call, only a comment line that names it.
- Locked tests: the source is the 8-plan.md acceptance list. Two locked tests changed in this loop (see the second suggestion).
- Tree check after the vendor pass: `git status` outside `docs/plans/` is clean, and HEAD is still `048111e`. `security-review-8.md` (14:05) is an orchestrator record, not a vendor write.

Coverage: read 15 of 46 changed files; not read: .claude/skills/driving-the-app/SKILL.md (docs outside round-11 fixes), Sources/Wield/Capture/Screenshotter.swift (unchanged since round 11), Sources/Wield/Panel/ChatPanel.swift (unchanged since round 11), Sources/Wield/Panel/ChatView.swift (unchanged since round 11), Sources/Wield/Permissions.swift (unchanged since round 11), Sources/Wield/PointMode/HotKey.swift (unchanged since round 11), Sources/Wield/PointMode/OverlayWindow.swift (unchanged since round 11), Sources/Wield/PointMode/PointModeController.swift (unchanged since round 11), Sources/Wield/Settings/SettingsView.swift (unchanged since round 11), Sources/WieldCore/Connections/CommandConnection.swift (unchanged since round 11), Sources/WieldCore/Connections/ConnectionConfig.swift (unchanged since round 11), Sources/WieldCore/Connections/OpenAICompatibleConnection.swift (unchanged since round 11), Sources/WieldCore/Models.swift (grep only), Sources/WieldCore/OwnWindows.swift (unchanged since round 11), Sources/WieldCore/Reread.swift (unchanged since round 11), Sources/WieldCore/ScreenPicture.swift (unchanged since round 11), Sources/WieldCore/TargetPlace.swift (unchanged since round 11), Sources/WieldCore/TextFlattening.swift (unchanged since round 11), Sources/WieldE2E/main.swift (unchanged since round 11), Sources/WieldFixture/main.swift (unchanged since round 11), Tests/EndToEnd/act.html (fixture, unchanged since round 11), Tests/EndToEnd/fixture.html (fixture, unchanged since round 11), Tests/WieldCoreTests/ActionTests.swift (covered by the test run), Tests/WieldCoreTests/CommandConnectionTests.swift (covered by the test run), Tests/WieldCoreTests/FieldSnapshotTests.swift (covered by the test run), Tests/WieldCoreTests/OpenAIConnectionTests.swift (covered by the test run), Tests/WieldCoreTests/PromptAndTextTests.swift (covered by the test run), Tests/WieldCoreTests/RereadTests.swift (covered by the test run), Tests/WieldCoreTests/TargetPlaceTests.swift (covered by the test run), Tests/WieldCoreTests/TaskLoopTests.swift (covered by the test run), scripts/verify/stub-model.py (unchanged since round 11); outside the range: none.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 12. Both prompts were capped. The codex prompt held the round-11 diff of `Sources/` and `scripts/`, plus the full-range diff of `StepRisk.swift`, `TaskLoop.swift`, `InputPoster.swift`, and `InputWatcher.swift`. The agy prompt held the round-11 diff of `Sources/` only. Tests and docs were dropped from both.

#### codex

- Adopted, Blocking: a failed child-text read drops the label source and the gate runs (finding 1). Agy reports the same defect.
- Unverifiable: a claim that typing in Wield's own Settings window during a reply does not pause the run. The path for opening Settings without crossing another app's window is not shown (`InputWatcher.swift:33-48`).

#### agy

- Adopted, Blocking: an approved `typeAt` at a target that is not a text field always fails after the click (finding 3).
- Adopted, Blocking: the role-description line sits outside the untrusted tags (finding 2).
- Adopted, Blocking: the failed child-text read (finding 1). This corroborates codex.
- Adopted, suggestion: `checkedFields` compares only the first label.
- Adopted, nitpick: `no-field-focus` in `changeChecks` is unreachable.
- Refuted: a claim that the `re`/`un` prefix rule adds wrong asks. It only adds asks, which is the safe direction. "Ordered list" already asked through the `order` prefix before `3628193` (`StepRisk.swift:189`).
- Refuted: a claim that the secure-field check in `replace` mislabels a failed read. The message names a field Wield cannot tell is not a password field (`ElementReader.swift:1548-1550`).
- Refuted: a claim that a click on a password field or a `replace` of one goes around the gate. A click into a text field only places the cursor (`StepRisk.swift:429`), and `replace` fails before it writes (`ElementReader.swift:1548`).
- Unverifiable: a claim that `record` reads `Task.isCancelled` before the input watcher's main-thread handler cancels the run. The event order on the main thread is not shown (`ElementReader.swift:324-336`).
- Unverifiable: a claim that the same user click either pauses or fails a `typeAt`, depending on whether the frontmost app changes first (`InputPoster.swift:102-104`).
- Unverifiable: a claim that a scroll changes slider or number-field values and so must set the form flag (`TaskLoop.swift:111`).
- Unverifiable: claims about a second child's text, repeated child reads costing time, and an editable element under a control ancestor (`ElementReader.swift:1141`, `:1935`).
- Unverifiable: a claim that `ax-element-gone` belongs in `changeChecks` (`Actions.swift:574-581`).

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] CHANGELOG label list omits the words added in 0ef0e38
- **What changed:** `StepRisk.swift` (the "confirm something" group) now asks before a click on a control labeled Execute or Finalize, and on Executes or Finalized, because each word is a prefix. Proceed is in the same group.
- **Current docs:** `CHANGELOG.md` lists the labels that ask, from Don't Save through Uninstall, and from Sell through Public. It names neither Execute nor Finalize. The two entries cover different words, so the reader gets no single list.
- **What's needed:** Add Execute and Finalize to the list in one of those two entries. Name the "confirm something" group, or add a short entry for it. The README makes no claim about the individual words, so it needs no edit.
- **Suggested location:** `CHANGELOG.md`, under `## [Unreleased]`, "Added".

#### [RECOMMENDED] CHANGELOG has no entry for tagging the window title and document address as untrusted
- **What changed:** 18f56a0 and `PromptComposer.describe` (`Sources/WieldCore/PromptComposer.swift:119`) now escape the window title and the document address as untrusted text before they go to the model.
- **Current docs:** `README.md:175` says "Text read from the screen is untrusted". That sentence still holds. `CHANGELOG.md` has no entry for this fix. The rule in `AGENTS.md` says a change a user would notice gets a bullet.
- **What's needed:** One "Fixed" or "Changed" bullet, such as the model now treats a page's title and address as untrusted data, or a note that the change is not user-visible. Skip this if the project does not count a prompt-injection hardening change as user-visible.
- **Suggested location:** `CHANGELOG.md`, under `## [Unreleased]`.

#### [RECOMMENDED] AGENTS.md rules omit the form-changed ask
- **What changed:** `TaskLoop.formChangedThisTask` and `StepRisk.pointerAsk` make every button or link click ask once an earlier step in the task can change a form. A button click no longer clears this (5c52d9c, 50431e5 and later).
- **Current docs:** `README.md:86-97` and `CHANGELOG.md` describe the rule. `AGENTS.md` `## Rules` lists the other ask triggers: typing into a web field, other apps, page approval, and unreadable targets. It does not list this one. A contributor who changes `TaskLoop.stepTaken` or `changesNoFormValue` gets no rule that says the flag must stay set for the rest of the task.
- **What's needed:** One bullet saying a click on a button or link asks for the rest of the task after any step not known to change no form value, and that a button click does not clear it.
- **Suggested location:** `AGENTS.md`, `## Rules`, next to the other ask bullets.

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 3     |

### Documentation that is still accurate
- `README.md:86-107` (Use steps 8 and 9) — matches `TaskLoop.changesNoFormValue`, the permanent flag, and the pause rule in `FailedStep.isPause`. Only a step that did nothing, in a cancelled run, pauses. Any other failed step ends the task.
- `README.md:227-245` (Stop or pause before each input event, key-app check, `FailedStep`) — matches `Actions.swift` and the `changeChecks` set.
- `README.md:328-336` (word list limit) — matches `StepRisk`. It covers the "re" and "un" prefix rule, judging every label source, a letter outside English, and a label with no letter or digit. Those two asks apply to any control that takes no text.
- `README.md:221-226` (typing at a point only into the field the gate judged) — matches `isJudgedField`.
- `CHANGELOG.md:46-49, 71-76, 107-126` (pause, form change, label, and fixed entries) — consistent with the code.
- `.claude/skills/driving-the-app/SKILL.md:95` (`panel.loop` fields) — no change in this range makes it stale.
- `AGENTS.md` Layout and the rules for pages, fields, pictures, and "only what Wield reads decides an ask" — still match.

### ux-reviewer

## UX Review

This round reviewed recorded evidence only, with no live session. The host rule bars launching the app or taking the screen, pointer, or keyboard, so I booted nothing, ran no `curl`, and captured no screenshots. I did not create `screenshots/` or a manifest. I read `report.md` and `report.json` for the app run and `report.md` for the e2e run, and opened the pictures cited below. I read `StepRisk.swift` for the ask wording.

### Project Type
UI (native macOS menu-bar app, AppKit and SwiftUI). Reviewed from recorded evidence only.

### Environment
- Evidence: GitHub Actions run 49644002921 on a GitHub Mac. The report names commit 501b942, GitHub's merge of the proof commit into main. The proof commit is HEAD 048111e plus a workflow file and a stub-model hunk.
- Evidence folders:
  - `/private/tmp/claude-501/s/372529086735/scratchpad/run2-49644002921/desktop-evidence/verify/evidence/20261215T205043Z-501b942-app/`
  - `/private/tmp/claude-501/s/372529086735/scratchpad/run2-49644002921/desktop-evidence/e2e/`
- Start command and server URL: none, because I launched nothing.

### Results

#### Working
- **Totals.** The app run shows 406 passed, 0 failed, 0 blocked. The e2e run passes all 23 rows.
- **Display quirk.** Row 1, "Accessibility is on", prints the "turn on Accessibility" text in Observed while its result is PASS. This is the known display quirk.
- **Running status.** The status line moves through "Thinking. Wield took 1 step.", "Working. Wield took 0 steps.", and "Waiting for you. Wield took 0 steps." (screen 14).
- **Steps shown.** Each step card shows a state icon, the step text, and a result such as "Done with the pointer." or "Not run" (screens 14, 16, 20). The summary line reads "Done. Ran 1 of 1 step." or "Stopped at the limit. Ran 2 of 3 steps."
- **Ask and Approve.**
  - The ask names the step, the control, and the reason. Example from screen 14: `Wield asks before step 1: Click the button "Send" in WieldFixture. The button "Send" can send or submit something.`
  - Stop and Approve sit inside the visible transcript (row 362).
  - Approve runs the step and the task ends done (row 144).
  - Stop and Esc leave the control untouched: 0 clicks on Send, no slider change, and no click on the cover or Under Cover.
- **Child text.** Row 263 shows the new child-text wording on a button that holds a Delete child. The ask reads `Click the button "Item 5". The button "Delete" can delete something.` Neither button got a click.
- **Web asks.** The page ask (screen 25) is readable and not cut off. It reads "The web page at one.wield.test can see each click, scroll, and key. Approve lets Wield click, scroll, and press keys on this page until the task ends." The web-field ask also states that Approve covers later text into the same field until the task ends (row 343).
- **Other-app ask (screen 29).** It says "That window is not in the screenshot the model saw."
- **Pause and Continue.**
  - A pointer move, a key press, or a click under the panel pauses the run. Each pause has its own plain message: "Paused because you moved the pointer.", "Paused because you pressed a key.", and "A Wield window covers the spot Wield needs. Move it, then click Continue."
  - Continue is disabled while a paused step is still running, and a Continue pressed then starts no turn (rows 238 and 239).
  - Continue then sends a new look (row 192) and runs the rest of the task to done (row 244).
  - Typing or moving in the panel does not pause the run (row 207).
- **Cut-off reply.** After a pause mid-reply, the next request tells the model "Wield stopped this reply before it ended, so none of its steps ran." (row 198).
- **End states.**
  - Done, Stopped, and the 20-step limit each show their own status text.
  - The Send button is greyed after the limit (screen 16).
  - A stale edit fails with "The text changed after you pointed at it. Point at it again." and keeps the user's text (rows 303 and 304).
- **Failures.** A command failure shows "Command exited with status 3: stub command failed on purpose". An API failure shows "HTTP 500: …". Secure keyboard entry adds an explanation to the status and removes it once the other app lets go (rows 116 and 118).
- **e2e.** Pointing, label, outline, captured text, prompt, reply, and the Chrome and Safari selection checks all pass.

#### Broken
- None found in the recorded evidence.

#### Could Improve
- **Three new asks have no recorded run.** The evidence has no row that shows these on screen:
  - the symbol-only label ("has no letter or digit, so Wield cannot tell what it does", `StepRisk.swift:442`)
  - the after-a-form-change ask (`StepRisk.swift:445`)
  - the non-English label ask (`StepRisk.swift:437`)

  A grep of `report.md` for those phrases finds none. Only the child-text ask has a row.
- **Form-change wording.** The text is "It clicks a button after an earlier step in this task that can change a form, so the click can submit it." It follows the ask lead-in "Click the button …", so "It" is vague and the sentence repeats the lead-in. For example: "An earlier step in this task can change a form, so clicking this button can submit it."
- **Same name for two windows (screen 29).** The ask says "WieldFixture is not the app you pointed at", but the header also says WieldFixture. The fixture's second window uses the same app name, so a real user could read this as a contradiction. This is probably a fixture artifact. Check how the app names the pointed-at app against the other window's app.
- **Coordinates before the ask.** Before the ask text, the step title reads "1. Click at 380, 203." (screen 14). The ask line names the button, but the title does not.
- **Done step under a pause (screen 20).** The card says "Done. Ran 1 of 1 step." while Stop and Continue show under "Paused because you moved the pointer." A user may wonder what Continue does after the step is done. The pause is real, and Continue starts a new look.

### Summary
Recorded evidence on a GitHub Mac shows the act-anywhere loop working as a user would expect: 406 of 406 app checks and 23 of 23 e2e checks pass, and every state I opened is readable and not cut off. This review had no live session, so it did not check the following:
- real-hardware behavior on the user's Mac
- macOS permission prompts
- text clipping at other window sizes or display scales
- voice input
- the visual look of the symbol-label and after-a-form-change asks, which the run never showed

### verifier

## Verification Report

| Check | Command | Result | Time |
|-------|---------|--------|------|
| Compile | `python3 -m py_compile scripts/verify/*.py` | PASS | 1s |
| Build | `swift build` | PASS | 53s |
| Build (test hooks) | `swift build -Xswiftc -DWIELD_TEST_HOOKS` | PASS | 53s |
| Test | `make test` (runs `swift test`) | PASS | 31s |
| Site | `make verify-site` | PASS | 25s |
| Scripts | `make verify-scripts` | PASS | 7s |

Each check ran once. No check was retried.

### Failures

None.

### Skipped
- **Format** and **Lint**: No format or lint config in the repo (no linter or formatter config, no Makefile or package script target).
- **Typecheck**: No separate typecheck target. `swift build` compiles the Swift sources and covers that step.

### Notes
- Results for this run cover HEAD `048111e`. The worktree has an untracked `docs/` directory, which I did not touch.
- The first `swift build` waited on another SwiftPM process holding this worktree's `.build` (PID 62944), then completed. Its exit was 0.
- `make test` ran because the dispatcher lists it as a project check. The verify playbook's test step is otherwise excluded for this agent.
- Evidence written by the two verifiers: `build/verify/evidence/20261215T210326Z-048111e-site/report.md` and `build/verify/evidence/20261215T210356Z-048111e-scripts/report.md`.
- Desktop-driving checks were not run here. Recorded evidence only, from a GitHub Mac run against commit 501b942 (not 048111e):
  - App: `/private/tmp/claude-501/s/372529086735/scratchpad/run2-49644002921/desktop-evidence/verify/evidence/20261215T205043Z-501b942-app/report.md` reports PASS, 406 passed, 0 failed, 0 blocked.
  - E2E: `/private/tmp/claude-501/s/372529086735/scratchpad/run2-49644002921/desktop-evidence/e2e/report.md` has 24 PASS rows and no FAIL or BLOCKED rows. The file has no overall total line.

### Verdict: PASS
