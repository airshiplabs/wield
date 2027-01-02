---
topic: act-anywhere-loop
date: 2026-12-14
phase: security-review
verdict: PASS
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

None.

### Major

None.

### Minor and below

- [security-reviewer] #### [LOW] A web page's role description goes into the system prompt as a plain line, outside the untrusted tags - **File:** `Sources/WieldCore/PromptComposer.swift:128-130`, `Sources/Wield/Capture/ElementReader.swift:187` - **Category:** Prompt injection through untrusted screen text. This is the round 7 class, and one instance is still open. - **Description:** - Commit 18f56a0 put the window title and the document address inside `<pointed_window>`. - `describe` still writes `Element: \(role)` as a plain system prompt line, outside every untrusted tag. The value is not escaped and has no length limit. - `capture` fills `role` from `kAXRoleDescriptionAttribute` first (`ElementReader.swift:187`). In Chrome and Safari, the page sets that attribute through `aria-roledescription`, which can hold line breaks. - A page can therefore write lines that look like Wield's own instructions or a closed tag. The instructions at `PromptComposer.swift:13-14` call only tagged text and the screenshot untrusted. - **Second instance, lower confidence:** `App: \(context.appName)` (`PromptComposer.swift:118`) comes from `NSRunningApplication.localizedName`. For an installed Chrome web app, the site's manifest sets that name. - **Why the range owns it:** The same lines exist at the merge base (`0c2d254`, lines 26 and 34 and line 92). There they could only shape an answer. In this range, steps run with no Run click, so this text can steer every step that needs no ask. - **Limit:** `StepRisk` still decides every ask. The attacker gains only steps that run with no ask. - **Confidence:** high for where the line goes and where its value comes from. Moderate that browsers map `aria-roledescription` to `AXRoleDescription`. That comes from the Core-AAM mapping, not from a tree print in this range. - **Recommendation:** 1. Move the `Element:` line, and the `App:` line, inside `<pointed_window>`, through `escaped(_:)`. 2. Cut the role to `PointControl.labelLimit` characters. 3. Add a `PromptAndTextTests` row with a role that holds a line break and `</pointed_window>`.
- [security-reviewer] #### [LOW] A text write that Chrome applies late can become a hidden pause, so the form-changed ask stays off - **File:** `Sources/Wield/Capture/ElementReader.swift:1600-1623`, `Sources/Wield/Capture/ElementReader.swift:324-332`, `Sources/WieldCore/Actions.swift:578` - **Category:** A step that acted is recorded as one that did not act, so a later ask is skipped. - **Description:** - In `writeText`, path 1 writes the selected text. When the read right after shows `.unchanged`, path 2 reads the field again. If that read now differs from `before`, it throws `changedWhileWorking` (`:1623`). - Chrome sends AX writes to the page process and returns before the page applies them. So the path 1 write can land between the two reads. The field changed, but the step reports `changed-while-working` with `acted == false`. - Commit 5964fd0 lists `changed-while-working` in `FailedStep.changeChecks`. When the user's input cancelled the run during that step, `record` turns the failure into the pause (`:324-332`). - `report` never runs, so `ChatViewModel.report` never calls `stepTaken` (`ChatViewModel.swift:596-597`), and `formChangedThisTask` stays false. The card and `historyNote` do not show the write. - After Continue, a click on a button or link with no list word, such as "Continue", runs with no form-changed ask. On a web page, that is true only after the user approved the page. - Before this range, that failure ended the task, so no later click could run. - **Confidence:** high for the code path. Moderate that Chrome applies the write between the two reads. The window is a few milliseconds, and the user's input must land in it. - **Recommendation:** 1. Set `acted = true` on any outcome once path 1's `AXUIElementSetAttributeValue` returns `.success`. One way: `writeText` records the write on `note`, and `replace` and `typeText` copy it to the outcome. 2. Add a test where `record` gets a `changed-while-working` failure that acted, in a cancelled run, and the failure still shows.

## Reports

### security-reviewer

## Security Review

### Findings

#### [LOW] A web page's role description goes into the system prompt as a plain line, outside the untrusted tags
- **File:** `Sources/WieldCore/PromptComposer.swift:128-130`, `Sources/Wield/Capture/ElementReader.swift:187`
- **Category:** Prompt injection through untrusted screen text. This is the round 7 class, and one instance is still open.
- **Description:**
  - Commit 18f56a0 put the window title and the document address inside `<pointed_window>`.
  - `describe` still writes `Element: \(role)` as a plain system prompt line, outside every untrusted tag. The value is not escaped and has no length limit.
  - `capture` fills `role` from `kAXRoleDescriptionAttribute` first (`ElementReader.swift:187`). In Chrome and Safari, the page sets that attribute through `aria-roledescription`, which can hold line breaks.
  - A page can therefore write lines that look like Wield's own instructions or a closed tag. The instructions at `PromptComposer.swift:13-14` call only tagged text and the screenshot untrusted.
- **Second instance, lower confidence:** `App: \(context.appName)` (`PromptComposer.swift:118`) comes from `NSRunningApplication.localizedName`. For an installed Chrome web app, the site's manifest sets that name.
- **Why the range owns it:** The same lines exist at the merge base (`0c2d254`, lines 26 and 34 and line 92). There they could only shape an answer. In this range, steps run with no Run click, so this text can steer every step that needs no ask.
- **Limit:** `StepRisk` still decides every ask. The attacker gains only steps that run with no ask.
- **Confidence:** high for where the line goes and where its value comes from. Moderate that browsers map `aria-roledescription` to `AXRoleDescription`. That comes from the Core-AAM mapping, not from a tree print in this range.
- **Recommendation:**
  1. Move the `Element:` line, and the `App:` line, inside `<pointed_window>`, through `escaped(_:)`.
  2. Cut the role to `PointControl.labelLimit` characters.
  3. Add a `PromptAndTextTests` row with a role that holds a line break and `</pointed_window>`.

#### [LOW] A text write that Chrome applies late can become a hidden pause, so the form-changed ask stays off
- **File:** `Sources/Wield/Capture/ElementReader.swift:1600-1623`, `Sources/Wield/Capture/ElementReader.swift:324-332`, `Sources/WieldCore/Actions.swift:578`
- **Category:** A step that acted is recorded as one that did not act, so a later ask is skipped.
- **Description:**
  - In `writeText`, path 1 writes the selected text. When the read right after shows `.unchanged`, path 2 reads the field again. If that read now differs from `before`, it throws `changedWhileWorking` (`:1623`).
  - Chrome sends AX writes to the page process and returns before the page applies them. So the path 1 write can land between the two reads. The field changed, but the step reports `changed-while-working` with `acted == false`.
  - Commit 5964fd0 lists `changed-while-working` in `FailedStep.changeChecks`. When the user's input cancelled the run during that step, `record` turns the failure into the pause (`:324-332`).
  - `report` never runs, so `ChatViewModel.report` never calls `stepTaken` (`ChatViewModel.swift:596-597`), and `formChangedThisTask` stays false. The card and `historyNote` do not show the write.
  - After Continue, a click on a button or link with no list word, such as "Continue", runs with no form-changed ask. On a web page, that is true only after the user approved the page.
  - Before this range, that failure ended the task, so no later click could run.
- **Confidence:** high for the code path. Moderate that Chrome applies the write between the two reads. The window is a few milliseconds, and the user's input must land in it.
- **Recommendation:**
  1. Set `acted = true` on any outcome once path 1's `AXUIElementSetAttributeValue` returns `.success`. One way: `writeText` records the write on `note`, and `replace` and `typeText` copy it to the outcome.
  2. Add a test where `record` gets a `changed-while-working` failure that acted, in a cancelled run, and the failure still shows.

### Refuted by verification

Not run: no CRITICAL or HIGH findings.

### Summary

| Severity | Count |
|----------|-------|
| CRITICAL | 0     |
| HIGH     | 0     |
| MEDIUM   | 0     |
| LOW      | 2     |

Coverage: read 28 of 46 changed files; not read: .claude/skills/driving-the-app/SKILL.md (doc), CHANGELOG.md (changelog), Sources/Wield/Panel/ChatPanel.swift (grep for activate only), Sources/Wield/Panel/ChatView.swift (view), Sources/WieldE2E/main.swift (test driver), Sources/WieldFixture/main.swift (test fixture), Tests/EndToEnd/act.html (test fixture), Tests/EndToEnd/fixture.html (test fixture), Tests/WieldCoreTests/ActionTests.swift (test), Tests/WieldCoreTests/CommandConnectionTests.swift (test), Tests/WieldCoreTests/FieldSnapshotTests.swift (test), Tests/WieldCoreTests/OpenAIConnectionTests.swift (test), Tests/WieldCoreTests/PromptAndTextTests.swift (test), Tests/WieldCoreTests/RereadTests.swift (test), Tests/WieldCoreTests/StepRiskTests.swift (test), Tests/WieldCoreTests/TargetPlaceTests.swift (test), Tests/WieldCoreTests/TaskLoopTests.swift (test), scripts/verify/app.py (grep of the diff since round 7 only); outside the range: none.

Checked with no defect found:
- **Round 7 fixes.**
  - `pointerAsk` now judges every label source.
  - "re" and "un" forms now match.
  - A label with no letter or digit asks.
  - `formChangedThisTask` stays set until the task ends.
  - Each of these adds asks and removes none.
  - The native-typing risk is now stated in `README.md` Limits.
- **typeAt focus check** (`focusIsJudgedField`). Text goes only to the same element, or to a read equal in every field. A field that turned into a password field fails `takesText`.
- **Password-field read before writes.** `replace` now reads the subrole again. `type` with a control, `type` at the focus, and typeAt each read it again before they write.
- **The pause path** (`FailedStep.isPause`). Each change check other than `changed-while-working` comes before any input or write. typeAt marks `acted` after its click.
- **Other checks.**
  - Scroll, mouse, and key events set explicit flags.
  - The `stepStartDelay` hook is inside `#if WIELD_TEST_HOOKS`.
  - The stub model binds to 127.0.0.1.
  - `make test` passed: 161 tests in 28 suites.

**Verdict:** PASS
