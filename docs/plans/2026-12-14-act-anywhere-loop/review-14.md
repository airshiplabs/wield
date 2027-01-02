---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: PASS
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..6b512ae421dbaf073e28f8a818e29b8cc6ac9bae

## Depth

depth=deep
base_depth=deep
lines=12570
files=48
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

None.

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** The tag escape does not skip Unicode format characters. Screen text such as `<` U+200B `/pointed_content>` therefore reaches the prompt unescaped. Commit 2f095ba says it breaks tags "in any case or spacing", and `StepRisk.outcome(of:)` already drops format characters for the same reason. Asks stay Wield's own decision, so this weakens only the prompt-injection defense. Via agy, confirmed at the cited lines. file: Sources/WieldCore/PromptComposer.swift:229-235
- [code-reviewer] **suggestion (non-blocking):** Ask reasons and card lines insert the app name with no length cap and no line flattening. `PromptComposer.swift:123-124` says a web app sets its own name, so an installed web app can put long text into an ask. Labels, hosts, and typed text go through `TextFlattening.snippet` or `shownHost`. Via agy, confirmed. file: Sources/WieldCore/StepRisk.swift:318
- [code-reviewer] **suggestion (non-blocking):** A `typeAt` at a target whose place is `unread` always asks "Wield cannot tell that X is a text field", because `stepAsk` comes before `placeAsk`. What Approve then does depends on `takesText`: - With `takesText` true, Wield types into the judged field. That field can be in a web page, and the ask never says the page can read the text. - With `takesText` false, Approve posts a real click, but `typeAtMayType` returns false for an unread place (line 98). The step always ends `no-field-focus` after the focus wait. Name the unread place in the reason, or refuse the second case before the click. Partly via agy. file: Sources/WieldCore/StepRisk.swift:283-286
- [code-reviewer] **suggestion (non-blocking):** A `type` at a password field is not refused at the gate, because `typeAtRefusal` checks `isSecure` for `typeAt` only (line 246, line 426). - A native `type` at the focus passes the gate, then fails with "No text field has focus" at `ElementReader.swift:1441-1442`. - A `type` with a control fails with "changed since you pointed at it" at `ElementReader.swift:1553`. - On a web page, the field ask shows first, and Approve stores a field grant for a password field before the step fails. Nothing is typed in any of these cases. Refuse every text step at a secure target before any ask. Via agy, confirmed. file: Sources/WieldCore/StepRisk.swift:246
- [code-reviewer] **suggestion (non-blocking):** The word list has no entry for several labels that send or destroy data: "Upload", "Overwrite", "Reset", "Revert", "Report", and "Log out". Each one runs with no ask on a native button in the pointed app when no step changed a form. For example, "Upload" splits to `["upload"]`, matches no entry, is ASCII with letters, and reaches `return nil` at line 463. file: Sources/WieldCore/StepRisk.swift:202-220
- [code-reviewer] **nitpick (non-blocking):** `controlID` reads JSON `true` as control 1. `number()` (`Actions.swift:396-399`) rejects Booleans for `x`, `y`, and `amount`, and `isMarked` rejects them for `consequential`. A swiftc check printed `Optional(1)` for `true as? Int` on `JSONSerialization` output. The gate still judges control 1, so the only effect is that a malformed step parses. Via codex, confirmed. file: Sources/WieldCore/Actions.swift:419
- [code-reviewer] **nitpick (non-blocking):** `lookNote` says "Wield took the steps above. A new screenshot is attached." after every assistant turn that no user turn follows. After Continue, it comes right after a cut-short note or "ran 0 of N". A command connection gets the picture as a file path, not an attachment. Via agy, confirmed. file: Sources/WieldCore/PromptComposer.swift:80-83
- [code-reviewer] **suggestion (non-blocking):** When the run's Esc hotkey fails to register, Wield only logs it. Esc then still pauses the task through the global monitor. While secure keyboard entry hides key presses, Esc does nothing, but the status line (`TaskLoop.swift:71-72`) still says "press Esc to stop". Via codex, confirmed. file: Sources/Wield/Panel/ChatViewModel.swift:617-624
- [code-reviewer] **nitpick (non-blocking):** The docs and the code disagree here. - The docs: `AGENTS.md:188` says "User input outside the panel pauses a run". `CHANGELOG.md:64` and `README.md:105` say the same. - The code: clicks and keys in Wield's Settings window never pause a task. The global monitor sees only other apps. The local monitor takes pointer moves only and drops moves over Wield windows. Steps stay safe, because a key or typing step pauses with `wieldHasKeys`. Partly via codex. file: Sources/Wield/Act/InputWatcher.swift:42-49
- [code-reviewer] **nitpick (non-blocking):** Some test bodies hold loops or branches, which `testing.md` Test shape forbids. file: Tests/WieldCoreTests/StepRiskTests.swift:811
- [ux-reviewer] Could Improve: The failure rows are long and use "Wield" three times in one sentence ("found no text field there that has the keyboard and that Wield may type into, so Wield did not type"). It is accurate but heavy for a user to read.
- [ux-reviewer] Could Improve: When paused, the step card still reads "Done. Ran 1 of 1 step." beside "Paused because you moved the pointer." (screens/24). A user may not see that the task is still open.
- [ux-reviewer] Could Improve: Coordinates such as "Click at 872, 229." show for a step whose ask names the target ("text field Search"). The step line gives no name until the ask text.
- [ux-reviewer] Could Improve: The step list in screens/16 scrolls, and the earlier turns are cut off at the top of the view. This is expected for a long transcript.

## Reports

### code-reviewer

**Verdict: 💬 COMMENT**

### Summary

I reviewed `0c2d254a..6b512ae`, which is 134 commits across 48 files: the act-anywhere loop, the step-risk gate, input posting and watching, prompt tagging, the fixture, and the verify scenarios. I judged it against `1-task.md` (including the two owner decisions of 2026-12-15) and `8-plan.md`. `make test` passes. The CI proof run passes every app and e2e check, and every locked acceptance test exists and runs. I found no Blocking defect. Ten non-blocking findings follow, mostly ask wording, gate edge cases, and prompt hardening.

### Findings

**suggestion (non-blocking):** The tag escape does not skip Unicode format characters. Screen text such as `<` U+200B `/pointed_content>` therefore reaches the prompt unescaped. Commit 2f095ba says it breaks tags "in any case or spacing", and `StepRisk.outcome(of:)` already drops format characters for the same reason. Asks stay Wield's own decision, so this weakens only the prompt-injection defense. Via agy, confirmed at the cited lines.
file: Sources/WieldCore/PromptComposer.swift:229-235
Class: an invisible character inside a matched token. Other instances in the range: none. `StepRisk.swift:469-470` already handles its own case.

**suggestion (non-blocking):** Ask reasons and card lines insert the app name with no length cap and no line flattening. `PromptComposer.swift:123-124` says a web app sets its own name, so an installed web app can put long text into an ask. Labels, hosts, and typed text go through `TextFlattening.snippet` or `shownHost`. Via agy, confirmed.
file: Sources/WieldCore/StepRisk.swift:318
Class: a screen-set string shown in an ask without `snippet`. Other instances: `StepRisk.swift:285`, `:299`, `:393`, `:395`, `:430`, and `Actions.swift:188`, `:194`, `:204`, `:213-214`.

**suggestion (non-blocking):** A `typeAt` at a target whose place is `unread` always asks "Wield cannot tell that X is a text field", because `stepAsk` comes before `placeAsk`. What Approve then does depends on `takesText`:
- With `takesText` true, Wield types into the judged field. That field can be in a web page, and the ask never says the page can read the text.
- With `takesText` false, Approve posts a real click, but `typeAtMayType` returns false for an unread place (line 98). The step always ends `no-field-focus` after the focus wait.

Name the unread place in the reason, or refuse the second case before the click. Partly via agy.
file: Sources/WieldCore/StepRisk.swift:283-286

**suggestion (non-blocking):** A `type` at a password field is not refused at the gate, because `typeAtRefusal` checks `isSecure` for `typeAt` only (line 246, line 426).
- A native `type` at the focus passes the gate, then fails with "No text field has focus" at `ElementReader.swift:1441-1442`.
- A `type` with a control fails with "changed since you pointed at it" at `ElementReader.swift:1553`.
- On a web page, the field ask shows first, and Approve stores a field grant for a password field before the step fails.

Nothing is typed in any of these cases. Refuse every text step at a secure target before any ask. Via agy, confirmed.
file: Sources/WieldCore/StepRisk.swift:246

**suggestion (non-blocking):** The word list has no entry for several labels that send or destroy data: "Upload", "Overwrite", "Reset", "Revert", "Report", and "Log out". Each one runs with no ask on a native button in the pointed app when no step changed a form. For example, "Upload" splits to `["upload"]`, matches no entry, is ASCII with letters, and reaches `return nil` at line 463.
file: Sources/WieldCore/StepRisk.swift:202-220

**nitpick (non-blocking):** `controlID` reads JSON `true` as control 1. `number()` (`Actions.swift:396-399`) rejects Booleans for `x`, `y`, and `amount`, and `isMarked` rejects them for `consequential`. A swiftc check printed `Optional(1)` for `true as? Int` on `JSONSerialization` output. The gate still judges control 1, so the only effect is that a malformed step parses. Via codex, confirmed.
file: Sources/WieldCore/Actions.swift:419
Class: a Boolean read as a number. Other instances in the range: none.

**nitpick (non-blocking):** `lookNote` says "Wield took the steps above. A new screenshot is attached." after every assistant turn that no user turn follows. After Continue, it comes right after a cut-short note or "ran 0 of N". A command connection gets the picture as a file path, not an attachment. Via agy, confirmed.
file: Sources/WieldCore/PromptComposer.swift:80-83

**suggestion (non-blocking):** When the run's Esc hotkey fails to register, Wield only logs it. Esc then still pauses the task through the global monitor. While secure keyboard entry hides key presses, Esc does nothing, but the status line (`TaskLoop.swift:71-72`) still says "press Esc to stop". Via codex, confirmed.
file: Sources/Wield/Panel/ChatViewModel.swift:617-624

**nitpick (non-blocking):** The docs and the code disagree here.
- The docs: `AGENTS.md:188` says "User input outside the panel pauses a run". `CHANGELOG.md:64` and `README.md:105` say the same.
- The code: clicks and keys in Wield's Settings window never pause a task. The global monitor sees only other apps. The local monitor takes pointer moves only and drops moves over Wield windows.

Steps stay safe, because a key or typing step pauses with `wieldHasKeys`. Partly via codex.
file: Sources/Wield/Act/InputWatcher.swift:42-49

**nitpick (non-blocking):** Some test bodies hold loops or branches, which `testing.md` Test shape forbids.
file: Tests/WieldCoreTests/StepRiskTests.swift:811
Class: logic in a test body. Other instances: `StepRiskTests.swift:1020`, `PromptAndTextTests.swift:82-84`, `TaskLoopTests.swift:59`, `TaskLoopTests.swift:270`.

### Checks

- **Done criterion "All acceptance tests for every slice pass": met.**
  - `make test` exit 0: "Test run with 184 tests in 30 suites passed".
  - Every locked unit test exists and ran: `coordinateStepsBecomeScreenPointsOrSayWhyNot`, `theFirstMatchingRuleDecidesEachStep`, `eachEventMovesEachPhaseToThePhaseInTheTable`, `eachPhaseShowsItsStatusLineAndInputFlags`, `anApprovalCoversOneStepAndTheTargetWieldShowed`, `eachKeyPostsItsMacOSKeyCode`.
  - The app report shows these scenarios passing: `act_click_loop`, `act_step_limit`, `act_region_click`, `act_approval`, `act_interrupt`, `act_accessibility_first`.
- **Done criterion "No regressions in existing tests": met.**
  - The app report reads "PASS (430 passed, 0 failed, 0 blocked)".
  - The e2e report has no FAIL row.
- **Done criterion "`make test` and `make verify-app` pass, `make e2e` passes": met.**
  - The proof run is GitHub run 49666279650, head `5113f4b`, one commit ahead of `6b512ae`.
  - That commit adds `.github/workflows/desktop-checks.yml`. Its only change to `stub-model.py` swaps the stub's server class (`ThreadingTCPServer`, which skips a host-name lookup). No scenario logic changes.
- **Same criterion, hand runs on `act.html` in Chrome and Safari: unverified.**
  - No record exists in commit bodies, `evidence/`, or `screenshots/`, and no PR exists yet.
  - Host limits bar an agent run on this Mac, so a person must do them. `1-task.md` asks for them in the PR's hand-run test plan.
  - I do not report this as unmet, because nothing shows it failed.
- **Done criterion "Docs agree": met, with one exception.** `AGENTS.md`, `README.md` (lines 160-260), `CHANGELOG.md`, and `SettingsView.swift` match `StepRisk`, `TaskLoop`, and `Screenshotter`. The exception is the Settings-window conflict in Findings.
- **Done criterion "No hook code outside `#if WIELD_TEST_HOOKS`, no new `NSApp.activate`": met.**
  - The `shipped_build` checks pass in the app report.
  - `NSApp.activate` appears only at `SettingsView.swift:24`.
- **Locked tests:** the source is the acceptance lists in `8-plan.md`. Rows changed after slice 10 follow later owner decisions (per-page ask, form-change flag). I found no weakened row.
- **Commits:** all 134 in the range show signature status `G`.
- **App report quirk (not this branch's):** setup check 1 and the "request received" rows print their failure text in Observed even on PASS (`app.py:2863`). Merge-base `0c2d254a` has the same pattern at `app.py:800` and `:396`, so the branch did not introduce it.
- **Tree check after the vendor pass:**
  - Nothing changed outside `docs/plans/`.
  - `docs/plans/2026-12-14-act-anywhere-loop/security-review-10.md` appeared at 16:03:11, during the pass. It is the next number in the security-review family. I did not read it, because reviewers never read records.
  - I did not make it, and vendors were not asked to write it. The dispatcher should confirm its source.

Coverage: read 36 of 48 changed files; not read: .claude/skills/driving-the-app/SKILL.md (doc, budget), Sources/WieldE2E/main.swift (driver, budget), Sources/WieldFixture/main.swift (fixture, budget), Tests/WieldCoreTests/ActionTests.swift (grep only), Tests/WieldCoreTests/ChildTextTests.swift (budget), Tests/WieldCoreTests/CommandConnectionTests.swift (budget), Tests/WieldCoreTests/FieldSnapshotTests.swift (budget), Tests/WieldCoreTests/OpenAIConnectionTests.swift (budget), Tests/WieldCoreTests/PromptAndTextTests.swift (grep only), Tests/WieldCoreTests/RereadTests.swift (budget), Tests/WieldCoreTests/TaskLoopTests.swift (grep only), scripts/verify/stub-model.py (proof hunk only); outside the range: none.

### Refuted by verification

Not run: no Blocking findings.

### Cross-model disposition

**codex** (capped prompt: diffs of StepRisk, TaskLoop, ChatViewModel, PromptComposer, InputPoster, InputWatcher, TargetPlace, Reread, ChildText, and ScreenPicture. Every other file was dropped.)
- Adopted, suggestion: a failed Esc registration is only logged. Confirmed at `ChatViewModel.swift:617-624`. My own check adds that Esc still pauses the task through the monitor, except under secure input.
- Adopted, nitpick: control `true` parses as control 1. Confirmed at `Actions.swift:419` and by a swiftc run.
- Refuted as a safety defect: input in the Settings window does not stop Accessibility steps. Those steps never use the keyboard, and key and typing steps pause with `wieldHasKeys` (`InputPoster.swift:84-89`, `ElementReader.swift:1137`). Kept only as the doc-conflict nitpick against `AGENTS.md:188`.

**agy** (capped prompt: diffs of StepRisk and PromptComposer only.)
- Adopted, suggestion: text steps at a password field are not refused at the gate. Confirmed at `StepRisk.swift:246`, `ElementReader.swift:1441`, and `:1553`.
- Adopted, suggestion, merged with my own finding: a `typeAt` at an unread or unnamed place asks, and after Approve it clicks but never types. Confirmed at `StepRisk.swift:97-99` and `:283-286`.
- Adopted, suggestion: zero-width format characters get past the tag escape. Confirmed at `PromptComposer.swift:229-235`.
- Adopted, suggestion: the app name in asks has no cap. Confirmed at `StepRisk.swift:318` and its siblings.
- Adopted, nitpick: the look note's wording after Continue and for command connections. Confirmed at `PromptComposer.swift:80-83` and `:103-105`.
- Refuted: newline and control-character asks for `replace`. A replace writes through Accessibility attributes (`ElementReader.swift:1680`, `:1704`) and posts no key events.
- Refuted as a gate bypass: invisible or control characters inside a label. The app or page that sets the label also sets what the control does, so it gains nothing over choosing a harmless word.
- Refuted: a coordinate `type` followed by `replace` in one batch. The replace checks its snapshot first and fails with `stale-text` on a changed field (`ElementReader.swift:1633`).
- Refuted, not a defect: the per-call cost of the tag scan. Commit 2f095ba measured about 0.01 ms per label.
- Unverifiable, not reported: `data:` and `javascript:` frame addresses sharing page approvals across sites. I could not confirm what address WebKit reports for those frames.
- Merged into the unread-`typeAt` finding: the order of asks hides the place ask for a `typeAt`.

No skips. Both CLIs were ready and returned output.

### technical-writer

## Documentation Review

### Gaps Found

No REQUIRED or RECOMMENDED gaps. I checked README step 7 as rewritten in 67d0c61 against the text at ca76f18 and against the code. I made no checkout or build.

Rules that survived the split into bullets (`/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/README.md:66-93`):
- **Asks for send, delete, buy, submit, and unreadable targets:** Approve runs one step, Stop drops it, and a changed target is not run.
- **Other-app ask:** unchanged.
- **Page approval:** a first click, scroll, or key asks, and Approve lasts until the task ends. Another page or another address asks again. An unreadable address asks every step.
- **Each batch:** a new screenshot shows only the pointed-at app. The task ends on a reply with no steps or when that app has no window.
- **Without Screen Recording:** Wield stops after the first batch.
- **Status line:** it shows what Wield is doing and how many steps it took. Esc in any app stops the task.

One bullet is new. README `:74-76` adds that a control with no label, a label with a letter outside English, and a label with no letter or digit all ask. The code agrees (`Sources/WieldCore/StepRisk.swift:453-458`). A control with no label reaches the `unknownEffect` ask. README Limits (`:343-352`) and the changelog say the same.

README steps 8 and 9 and the AGENTS.md rules match the code:
- **`TaskLoop.changesNoFormValue`:** the README step 8 list (look, scroll, Tab, a click or press on a button or link, a click into a text field) equals `TaskLoop.swift:109-124`.
- **Step limit:** `stepLimit = 20` in `TaskLoop.swift:9` matches the README Limits text and the changelog.
- **Pause rule:** the README step 9 wording "A text step whose write the app accepted does not pause the task" matches `Actions.isPause`, which needs `!acted`.
- **"May have changed the text" message:** it matches `Actions.textReason`.

Changelog entries folded in 67d0c61 all appear under `## [Unreleased]` in the new bullets:
- The 3-read pointer check.
- Posting stops after a Stop or a pause.
- Typing only after the read field has the keyboard.
- Untrusted-text tags.
- Settings window protection.
- The app-only screenshot.
- Drag start.
- Panel focus.
- Secure keyboard entry.
- Scroll bar.
- The no-hidden-failure rule.
- The "Approve also covers later text" wording.

One fix entry has no matching new bullet: the 4,000-character edit with an emoji (`CHANGELOG.md`, removed in 67d0c61). It fixes a bug in a feature that has not shipped, so a user of a release never sees the old behavior. I do not count this as a gap.

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 0     |

### Documentation that is still accurate
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/README.md` steps 7 to 9 and the Limits section match the code and lose no rule from ca76f18.
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/AGENTS.md` has the new `Sources/Wield/Act` layout line and the new rules. They match `TaskLoop` and `StepRisk`.
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/CHANGELOG.md` `[Unreleased]` carries the user-visible behavior, so the AGENTS.md changelog rule is met.

### ux-reviewer

## UX Review

This round reviewed recorded evidence only. No live session ran, per the host limit. I read the app verifier report (430 passed, 0 failed, 0 blocked), the e2e report (24 PASS, 0 FAIL), 14 of the 34 verifier pictures, the new message code in `ElementReader.swift` and `Actions.swift`, and the app logs.

### Project Type
UI (native macOS menu-bar app)

### Environment
- Evidence: GitHub Mac run 49666279650, commit 9b1520b (merge of the proof commit into main), `verify/evidence/20261215T224524Z-9b1520b-app/` and `e2e/`.
- Start command: not run here. The recorded run used the hooked app from `make verify-app`.
- Startup time: not measured.
- Accessibility row 1 shows PASS with a stale "off" in the Observed column. This is the known display quirk.

### Results

#### Working
- Running status: "Thinking. Wield took 1 step." appears with a spinner (screens/15). The secure-input notice tells the user to move the pointer to pause or press Esc to stop.
- Steps: each shows a number, a plain description, and a result ("Done with the pointer.", "Done with the keyboard.", "Not run"). The end line reads "Done. Ran N of N step." or "Stopped at the limit. Ran 2 of 3 steps." (screens/13, 16, 23).
- Asks: each is a boxed row with Stop and Approve, followed by "Waiting for you. Wield took N steps." The wording is specific.
  - Send: "The button "Send" can send or submit something." (screens/18)
  - Web page: names the page and says what Approve grants (screens/29)
  - Another app: "WieldFixture is not the app you pointed at. That window is not in the screenshot the model saw." (screens/33)
  - Form change: "An earlier step in this task can change a form, so clicking this button can submit it." (screens/23)
  - Symbol label, non-English label, and typeAt on a non-field: each asks (checks pass).
- Approve and Stop: Approve runs one step, and Stop leaves the target untouched. Esc at an ask stops the task. Both are covered by passing rows in act_approval, act_label_asks, act_web_field, and act_web_page.
- Pause and Continue: "Paused because you moved the pointer." shows Stop and Continue (screens/24). Continue is greyed out while the step is in flight, with "Stopping after the current step." (screens/25). The resume checks pass.
- Own-window refusal: "Wield cannot use replace, press, or type with a control here: Wield does not act on its own windows." is readable (screens/26).
- New typeAt failure text, recorded in the report: "Step 1 of 1 failed: Wield clicked 400, 599 in WieldFixture, but found no text field there that has the keyboard and that Wield may type into, so Wield did not type." The text view stays unchanged. The wording makes no claim the evidence cannot support.
- Related failures also pass: `Step 1 of 1 failed: … is the button "Send", not a text field, so Wield did not type there.` and `No new text field got focus after the click.`
- Panel focus: it does not take focus from the fixture, in all the checks.
- e2e: all 24 checks pass.

#### Broken
- Nothing found in the recorded evidence.

#### Could Improve
- The failure rows are long and use "Wield" three times in one sentence ("found no text field there that has the keyboard and that Wield may type into, so Wield did not type"). It is accurate but heavy for a user to read.
- When paused, the step card still reads "Done. Ran 1 of 1 step." beside "Paused because you moved the pointer." (screens/24). A user may not see that the task is still open.
- Coordinates such as "Click at 872, 229." show for a step whose ask names the target ("text field Search"). The step line gives no name until the ask text.
- The step list in screens/16 scrolls, and the earlier turns are cut off at the top of the view. This is expected for a long transcript.

### Summary
The recorded evidence shows the loop working as a user would expect: clear running status, specific asks, Approve and Stop that behave, pause and Continue, and failure messages that claim only what Wield found. This round had no live session, so the following stay unchecked.
- The new unconfirmed-write message, "… Wield may have changed the text in <app>. Look at the field.": "Look at the field" appears in neither the report nor the app logs, and no picture shows it, so I read only the code (`FailedStep.textReason`).
- The panel's rendering of that message and of the new typeAt failure: no picture shows either one.
- Text cut-off at other panel sizes or display scales.
- Real-app behavior in Chrome, Safari, and other apps beyond the fixture and stub models.
- Hearing or voice use, and the feel of timing.

### verifier

## Verification Report

| Check | Command | Result | Time |
|-------|---------|--------|------|
| Unit tests | `make test` | PASS (184 tests, 30 suites) | 175s |
| Build | `swift build` | PASS | 17s |
| Build with test hooks | `swift build -Xswiftc -DWIELD_TEST_HOOKS` | PASS | 50s |
| Verify scripts | `make verify-scripts` | PASS (36 passed, 0 failed, 0 blocked) | 9s |
| Verify site (headless Chrome) | `make verify-site` | PASS (43 passed, 0 failed, 0 blocked) | 26s |
| Python compile | `python3 -m py_compile scripts/verify/*.py` | PASS | <1s |
| Format | none configured | SKIP | - |
| Lint | none configured | SKIP | - |

Revision for all live checks: 6b512ae, clean apart from untracked `docs/`.

### Recorded evidence (not run here)

The desktop checks ran on a GitHub Mac. They are not live results for 6b512ae. The app report's commit is 9b1520b, which is GitHub's merge of the proof commit into main.

| Check | Recorded result | Evidence |
|-------|-----------------|----------|
| App verify (`make verify-app`) | PASS (430 passed, 0 failed, 0 blocked) | `/private/tmp/claude-501/s/372529086735/scratchpad/run6-49666279650/desktop-evidence/verify/evidence/20261215T224524Z-9b1520b-app/report.md` |
| End to end (`make e2e`) | PASS (24 of 24 rows PASS, 0 failed) | `/private/tmp/claude-501/s/372529086735/scratchpad/run6-49666279650/desktop-evidence/e2e/report.md` |

The app report lists uncovered areas: speech input, Settings window controls, the menu-bar icon, the connection menu, second displays, and real model providers.

### Failures

None.

### Skipped
- **Format** — No format target or config in Makefile or repo.
- **Lint** — No lint target or config in Makefile or repo.

### Verdict: PASS
