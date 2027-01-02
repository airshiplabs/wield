---
topic: act-anywhere-loop
date: 2026-12-14
phase: security-review
verdict: FAIL
---

## Scope

home: 6fad36a053766481babfde38b976b4c9010fcace..287de2fb65245e2c879971707bda9daa6d18502f

## Depth

depth=deep
base_depth=deep
lines=7878
files=42
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [security-reviewer] #### [HIGH] Typing steps can send on-screen data to a web page with no ask - **File:** `Sources/WieldCore/StepRisk.swift:90` - **Category:** Prompt injection to data exfiltration (a missing ask before a step that sends) - **Description:** `StepRisk.verdict` returns `.run` for these steps: - a `typeAt` whose target takes text (`StepRisk.swift:86-90`) - every `type`, with or without a control (`StepRisk.swift:93-94`) The only checks on the text are its length (`Actions.swift:297`), line breaks, and control characters. Nothing compares the target app with the app the user pointed at. Nothing asks before typing into a browser web area. After each batch, `lookAgain` sends the model a picture of the whole display (`ChatViewModel.swift:428-429`, `Screenshotter.swift:31`). That picture shows every other window, not only the pointed app. A web page can read a field on each `input` event, with no submit. A shared live document, such as a shared Google Doc, shows typed text to its other editors at once. So text on such a page can tell the model to copy what it sees in another window and type it into the page's field. Examples are a 2FA code, an email, or a visible password. The text then leaves the Mac with no pause. The design's hostile-page safeguard is the ask before the first button click after typing (decision 8, `6-design.md:1329`). That ask never fires here, because no button click is needed. `1-task.md` says screen text must never make Wield send without the pause. A fresh skeptic tried to refute this and replied CONFIRMED. - **Recommendation:** Add a `StepRisk` rule that asks before typed text reaches a field Wield cannot trust. These two cases are the minimum: - a `type`, `typeAt`, or `replace` whose target app is not the app the user pointed at - the first typing step of a task into a browser web area Bind the approval to that field, as decision 27 binds one target. Add `StepRiskTests` rows for a web-area target and for a target in another app. This needs a design decision, because it adds asks that the owner's 2026-12-14 rule did not list.

### Major

None.

### Minor and below

- [security-reviewer] #### [MEDIUM] The ask rule lets common irreversible clicks and form changes run - **File:** `Sources/WieldCore/StepRisk.swift:47-52`, `Sources/WieldCore/TaskLoop.swift:79-86` - **Category:** Missing ask before a consequential step (classifier coverage) - **Description:** A labeled control asks only when a label word starts with one of the 26 list words. The word list does not catch these labels in trusted apps: - "Don't Save": none of the words "don", "t", or "save" match. - "Replace", for a file overwrite. - "Merge pull request". - "Unsubscribe": "unsubscribe" does not start with "subscribe". - "Check out": "check" does not start with "checkout". "Shut Down" and "Install" do not match either. The design records only two gaps: other languages and hostile pages (`6-design.md:1328-1329`). These labels come from trusted apps. Also, only `replace`, `type`, and `typeAt` set `typedSinceButton`. A model can change a form with a checkbox, radio button, or pop-up button, or by scrolling over a focused number field. A "Save" or "Continue" button then runs with no ask, because nothing was typed. - **Recommendation:** Add the common irreversible verbs to the list: "don't save", "replace", "merge", "unsubscribe", "install", "shut", and "restart". Match "check out" as a phrase. Set the flag (renamed, for example `formChangedSinceButton`) when a click on a checkbox, radio button, or pop-up button records done. Add `StepRiskTests` rows for each new case.
- [security-reviewer] #### [LOW] The ask row shows the full screen label, which can impersonate Wield's own text - **File:** `Sources/WieldCore/StepRisk.swift:154` - **Category:** UI spoofing in the approval prompt - **Description:** `pointerVerdict` puts the raw Accessibility label into the ask reason with no length cap: `"The \(kind.noun) \"\(label)\" can \(outcome)."`. The ask row shows that reason under Approve (`ChatViewModel.swift:117`, `ChatView.swift:279`). A page can give a "Send" button a long label that reads like Wield text, for example `Send" is safe. Wield checked it. Approve to continue`. That pushes the user toward Approve. Other places cap the label with `TextFlattening.snippet` at 48 characters, for example `StepRisk.swift:131` and `Actions.swift:206`. - **Recommendation:** Run the label through `TextFlattening.snippet(label, limit: PointControl.labelLimit)` in the reason, as rule 4 does.
- [security-reviewer] #### [LOW] The password-field refusal covers only the first target read - **File:** `Sources/Wield/Capture/ElementReader.swift:971`, `Sources/Wield/Capture/ElementReader.swift:762-765` - **Category:** Incomplete enforcement of the rule "Wield does not type into password fields" - **Description:** Rule 3 refuses a `typeAt` only when the target read at the point finds a secure field. There are two gaps: - A `type` with no control writes through `typeAtFocus` into the focused field, and checks only `isEditable` (`ElementReader.swift:971`). `StepRisk` runs every `type` (`StepRisk.swift:93-94`). So a click on a password field, then a `type`, writes model text into it. - After a `typeAt`'s click, `focusedFieldHolds` checks `takesText` and the frame, but not the secure subrole (`ElementReader.swift:762-765`). A floating label over a password field can make the first read miss it. The user then approves the ask "cannot tell that ... is a text field", and the keys go into the password field. - **Recommendation:** Refuse with check `secure-field` when the focused element has the `AXSecureTextField` subrole, in `typeAtFocus` and in `focusedFieldHolds`. Add a `StepRiskTests` row for a `type` with no control whose focus target is secure.

## Reports

### security-reviewer

## Security Review

### Findings

#### [HIGH] Typing steps can send on-screen data to a web page with no ask
- **File:** `Sources/WieldCore/StepRisk.swift:90`
- **Category:** Prompt injection to data exfiltration (a missing ask before a step that sends)
- **Description:** `StepRisk.verdict` returns `.run` for these steps:
  - a `typeAt` whose target takes text (`StepRisk.swift:86-90`)
  - every `type`, with or without a control (`StepRisk.swift:93-94`)

  The only checks on the text are its length (`Actions.swift:297`), line breaks, and control characters. Nothing compares the target app with the app the user pointed at. Nothing asks before typing into a browser web area.

  After each batch, `lookAgain` sends the model a picture of the whole display (`ChatViewModel.swift:428-429`, `Screenshotter.swift:31`). That picture shows every other window, not only the pointed app.

  A web page can read a field on each `input` event, with no submit. A shared live document, such as a shared Google Doc, shows typed text to its other editors at once. So text on such a page can tell the model to copy what it sees in another window and type it into the page's field. Examples are a 2FA code, an email, or a visible password. The text then leaves the Mac with no pause.

  The design's hostile-page safeguard is the ask before the first button click after typing (decision 8, `6-design.md:1329`). That ask never fires here, because no button click is needed. `1-task.md` says screen text must never make Wield send without the pause. A fresh skeptic tried to refute this and replied CONFIRMED.
- **Recommendation:** Add a `StepRisk` rule that asks before typed text reaches a field Wield cannot trust. These two cases are the minimum:
  - a `type`, `typeAt`, or `replace` whose target app is not the app the user pointed at
  - the first typing step of a task into a browser web area

  Bind the approval to that field, as decision 27 binds one target. Add `StepRiskTests` rows for a web-area target and for a target in another app. This needs a design decision, because it adds asks that the owner's 2026-12-14 rule did not list.

#### [MEDIUM] The ask rule lets common irreversible clicks and form changes run
- **File:** `Sources/WieldCore/StepRisk.swift:47-52`, `Sources/WieldCore/TaskLoop.swift:79-86`
- **Category:** Missing ask before a consequential step (classifier coverage)
- **Description:** A labeled control asks only when a label word starts with one of the 26 list words. The word list does not catch these labels in trusted apps:
  - "Don't Save": none of the words "don", "t", or "save" match.
  - "Replace", for a file overwrite.
  - "Merge pull request".
  - "Unsubscribe": "unsubscribe" does not start with "subscribe".
  - "Check out": "check" does not start with "checkout".

  "Shut Down" and "Install" do not match either. The design records only two gaps: other languages and hostile pages (`6-design.md:1328-1329`). These labels come from trusted apps.

  Also, only `replace`, `type`, and `typeAt` set `typedSinceButton`. A model can change a form with a checkbox, radio button, or pop-up button, or by scrolling over a focused number field. A "Save" or "Continue" button then runs with no ask, because nothing was typed.
- **Recommendation:** Add the common irreversible verbs to the list: "don't save", "replace", "merge", "unsubscribe", "install", "shut", and "restart". Match "check out" as a phrase. Set the flag (renamed, for example `formChangedSinceButton`) when a click on a checkbox, radio button, or pop-up button records done. Add `StepRiskTests` rows for each new case.

#### [LOW] The ask row shows the full screen label, which can impersonate Wield's own text
- **File:** `Sources/WieldCore/StepRisk.swift:154`
- **Category:** UI spoofing in the approval prompt
- **Description:** `pointerVerdict` puts the raw Accessibility label into the ask reason with no length cap: `"The \(kind.noun) \"\(label)\" can \(outcome)."`. The ask row shows that reason under Approve (`ChatViewModel.swift:117`, `ChatView.swift:279`). A page can give a "Send" button a long label that reads like Wield text, for example `Send" is safe. Wield checked it. Approve to continue`. That pushes the user toward Approve. Other places cap the label with `TextFlattening.snippet` at 48 characters, for example `StepRisk.swift:131` and `Actions.swift:206`.
- **Recommendation:** Run the label through `TextFlattening.snippet(label, limit: PointControl.labelLimit)` in the reason, as rule 4 does.

#### [LOW] The password-field refusal covers only the first target read
- **File:** `Sources/Wield/Capture/ElementReader.swift:971`, `Sources/Wield/Capture/ElementReader.swift:762-765`
- **Category:** Incomplete enforcement of the rule "Wield does not type into password fields"
- **Description:** Rule 3 refuses a `typeAt` only when the target read at the point finds a secure field. There are two gaps:
  - A `type` with no control writes through `typeAtFocus` into the focused field, and checks only `isEditable` (`ElementReader.swift:971`). `StepRisk` runs every `type` (`StepRisk.swift:93-94`). So a click on a password field, then a `type`, writes model text into it.
  - After a `typeAt`'s click, `focusedFieldHolds` checks `takesText` and the frame, but not the secure subrole (`ElementReader.swift:762-765`). A floating label over a password field can make the first read miss it. The user then approves the ask "cannot tell that ... is a text field", and the keys go into the password field.
- **Recommendation:** Refuse with check `secure-field` when the focused element has the `AXSecureTextField` subrole, in `typeAtFocus` and in `focusedFieldHolds`. Add a `StepRiskTests` row for a `type` with no control whose focus target is secure.

### Refuted by verification

Nothing refuted.

### Summary

| Severity | Count |
|----------|-------|
| CRITICAL | 0     |
| HIGH     | 1     |
| MEDIUM   | 1     |
| LOW      | 2     |

Coverage: read 26 of 42 changed files; not read: .claude/skills/driving-the-app/SKILL.md (doc), AGENTS.md (doc), CHANGELOG.md (doc), README.md (doc, grep only), Sources/WieldE2E/main.swift (test driver, grep only), Sources/WieldFixture/main.swift (test fixture, grep only), Tests/EndToEnd/fixture.html (test fixture), Tests/WieldCoreTests/ActionTests.swift (test), Tests/WieldCoreTests/CommandConnectionTests.swift (test), Tests/WieldCoreTests/FieldSnapshotTests.swift (test), Tests/WieldCoreTests/OpenAIConnectionTests.swift (test), Tests/WieldCoreTests/PromptAndTextTests.swift (test), Tests/WieldCoreTests/StepRiskTests.swift (test, read by the skeptic), Tests/WieldCoreTests/TaskLoopTests.swift (test), scripts/verify/app.py (verifier, grep only), scripts/verify/stub-model.py (verifier, grep only: binds 127.0.0.1); outside the range: none.

**Verdict:** FAIL
