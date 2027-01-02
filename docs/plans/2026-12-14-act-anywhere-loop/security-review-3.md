---
topic: act-anywhere-loop
date: 2026-12-14
phase: security-review
verdict: FAIL
---

## Scope

home: 6fad36a053766481babfde38b976b4c9010fcace..3b9e959d532a6d4bc8c3486172cd00f720edde06

## Depth

depth=deep
base_depth=deep
lines=8713
files=42
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [security-reviewer] #### [HIGH] The look picture shows every window of the pointed app, so a page can still steer clicks and scrolls to leak another window's content with no ask - **File:** `Sources/Wield/Capture/Screenshotter.swift:51-57`, `Sources/WieldCore/StepRisk.swift:138-139`, `Sources/WieldCore/StepRisk.swift:106-111` - **Category:** Prompt injection to data exfiltration (a step that sends runs with no ask). This is the round-2 HIGH, still open within one app. - **Description:** The round-2 fix (`3b9e959`) limits the look picture to the pointed app. It does not limit it to the pointed window. The `Screenshotter` filter keeps any window that has `pointedPID`, is pointable, and intersects the display (`Screenshotter.swift:51-54`). `lookAgain` takes the picture with `.wholeDisplay` coverage (`ChatViewModel.swift:430-431`). A browser is one process. So the model sees every browser window on that display. That includes windows that other apps cover, because `SCContentFilter(display:including:)` draws only the windows in its list (moderate confidence: from how the ScreenCaptureKit API works, not a test run). Rule 5b asks only when `target.appPID != pointedPID` (`StepRisk.swift:139`). In the pointed app, two kinds of step run with no ask: - every `scroll` (`StepRisk.swift:110-111`) - a click on a button with no list word, such as "4" on an on-page keypad, when nothing was typed since the last button click (`StepRisk.swift:204-205`) Text on a hostile page in one browser window can tell the model to read a code from another browser window, such as webmail or a bank page. The model can then enter the code with keypad clicks or scroll amounts, and the page records it. Two older gaps widen this: - A web-field approval covers later text into that field (MEDIUM below). - The model now sees windows the user cannot see. `1-task.md` says screen text must never make Wield send without the pause. A fresh skeptic tried to refute this and replied CONFIRMED. It cited `StepRiskTests.swift:347-349,367`: a digit-key click asks only in another app, and a scroll in the pointed app runs. - **Recommendation:** Limit every picture to the window the user pointed at. Record its `CGWindowID` at point time, and list only that window (plus its child sheets and pop-ups) in `SCContentFilter`. Make rule 5b ask for a target outside that window. The other option keeps the current scope and adds a `StepRisk` ask before the first click or scroll per web area in a task. In `scripts/verify/app.py`, run `act_other_app` again with a second window of the fixture process as the decoy. The check passes only when the look picture leaves that window out and no click reaches it before an ask.

### Major

None.

### Minor and below

- [security-reviewer] #### [MEDIUM] Approving one web-field step lets any later text into that field run, but the ask does not say so (open from round 2) - **File:** `Sources/WieldCore/StepRisk.swift:127-128`, `Sources/WieldCore/TaskLoop.swift:81-83` - **Category:** Approval scope wider than the prompt shown (consent bypass) - **Description:** The ask still reads `The field is in a web page, and the page can read "<text>" as soon as Wield enters it.` After the user approves, `stepTaken` adds the field to `approvedWebFields`. Every later `type`, `typeAt`, or `replace` into an equal `StepTarget` then runs with any text and no ask. `AGENTS.md` and `README.md` now state this scope. The ask row the user acts on does not. The binding compares the app, kind, label, flags, and frame, but not the page. So a field at the same frame on a look-alike page also counts as approved. - **Recommendation:** Say in the ask that Approve covers later text into this field for the rest of the task. Add the web area's `AXURL` to the binding. Add `StepRiskTests` rows for both.
- [security-reviewer] #### [MEDIUM] The ask word list misses common irreversible labels, and only typing sets the button ask (open from rounds 1 and 2) - **File:** `Sources/WieldCore/StepRisk.swift:52-57`, `Sources/WieldCore/TaskLoop.swift:84-88` - **Category:** Missing ask before a consequential step (classifier coverage) - **Description:** No change since round 2. These labels run with no ask: "Don't Save", "Replace", "Merge pull request", "Unsubscribe", "Check out", "Shut Down", and "Install". Only `replace`, `type`, and `typeAt` set `typedSinceButton`. So a form changed through a checkbox, radio button, or pop-up button, then "Save" or "Continue", runs with no ask. - **Recommendation:** Add those verbs and the phrase "check out". Set the flag after a click on a checkbox, radio button, or pop-up button. Add `StepRiskTests` rows for each case.
- [security-reviewer] #### [LOW] A web-area walk that fails a parent read counts the field as outside a web page (open from round 2) - **File:** `Sources/Wield/Capture/ElementReader.swift:689` - **Category:** Fail-open check (rule 5a) - **Description:** `isInWebArea` returns `false` when `kAXParentAttribute` cannot be read. The doc comment at `ElementReader.swift:680-682` says a field counts as inside when Wield cannot tell. A typing step into that web field then runs with no ask. - **Recommendation:** Return `true` when the parent read fails before the walk reaches a window or application role.
- [security-reviewer] #### [LOW] The ask row shows the full screen label, which can imitate Wield's own text (open from rounds 1 and 2) - **File:** `Sources/WieldCore/StepRisk.swift:202` - **Category:** UI spoofing in the approval prompt - **Description:** `"The \(kind.noun) \"\(label)\" can \(outcome)."` puts the raw Accessibility label into the ask with no length cap. The rule 5a ask and `typeAtRefusal` cut their text with `TextFlattening.snippet` (`StepRisk.swift:123`, `179`). - **Recommendation:** Pass the label through `TextFlattening.snippet(label, limit: PointControl.labelLimit)`.
- [security-reviewer] #### [LOW] The password-field refusal covers only a typeAt's first target read (open from rounds 1 and 2) - **File:** `Sources/Wield/Capture/ElementReader.swift:1001`, `Sources/Wield/Capture/ElementReader.swift:792-795` - **Category:** Incomplete enforcement of "Wield does not type into password fields" - **Description:** `typeAtFocus` checks only `isEditable` on the focused field. `StepRisk` refuses a secure target only for `typeAt` (`StepRisk.swift:177`). `focusedFieldHolds` does not check the secure subrole after a typeAt's click. - **Recommendation:** In `typeAtFocus` and `focusedFieldHolds`, refuse with check `secure-field` when the focused element has `kAXSecureTextFieldSubrole`. In `StepRisk`, refuse every step with `enteredText` whose target `isSecure`.
- [security-reviewer] #### [LOW] A click's target is read before the pointer moves, so a page can swap the element under it - **File:** `Sources/Wield/Capture/ElementReader.swift:268-302`, `Sources/Wield/Act/InputPoster.swift:20-31` - **Category:** Time-of-check to time-of-use gap (clickjacking) - **Description:** `run` reads the target at the point and the gate decides. Then `InputPoster.click` posts two pointer moves, then mouse down and up, 12 ms apart. A page sees the moves. On `mousemove`, it can put a different element under the pointer, such as a framed "Buy" button from a site that allows framing. The click lands on an element that Wield never read. A page script needs no action from the user to do this. The harm is limited to the page itself and to sites that allow framing. - **Recommendation:** Post the moves first. Then read the target again and run the gate again. Post mouse down only when the second read equals the first.

## Reports

### security-reviewer

## Security Review

### Findings

#### [HIGH] The look picture shows every window of the pointed app, so a page can still steer clicks and scrolls to leak another window's content with no ask
- **File:** `Sources/Wield/Capture/Screenshotter.swift:51-57`, `Sources/WieldCore/StepRisk.swift:138-139`, `Sources/WieldCore/StepRisk.swift:106-111`
- **Category:** Prompt injection to data exfiltration (a step that sends runs with no ask). This is the round-2 HIGH, still open within one app.
- **Description:** The round-2 fix (`3b9e959`) limits the look picture to the pointed app. It does not limit it to the pointed window. The `Screenshotter` filter keeps any window that has `pointedPID`, is pointable, and intersects the display (`Screenshotter.swift:51-54`). `lookAgain` takes the picture with `.wholeDisplay` coverage (`ChatViewModel.swift:430-431`). A browser is one process. So the model sees every browser window on that display. That includes windows that other apps cover, because `SCContentFilter(display:including:)` draws only the windows in its list (moderate confidence: from how the ScreenCaptureKit API works, not a test run).

  Rule 5b asks only when `target.appPID != pointedPID` (`StepRisk.swift:139`). In the pointed app, two kinds of step run with no ask:
  - every `scroll` (`StepRisk.swift:110-111`)
  - a click on a button with no list word, such as "4" on an on-page keypad, when nothing was typed since the last button click (`StepRisk.swift:204-205`)

  Text on a hostile page in one browser window can tell the model to read a code from another browser window, such as webmail or a bank page. The model can then enter the code with keypad clicks or scroll amounts, and the page records it. Two older gaps widen this:
  - A web-field approval covers later text into that field (MEDIUM below).
  - The model now sees windows the user cannot see.

  `1-task.md` says screen text must never make Wield send without the pause. A fresh skeptic tried to refute this and replied CONFIRMED. It cited `StepRiskTests.swift:347-349,367`: a digit-key click asks only in another app, and a scroll in the pointed app runs.
- **Recommendation:** Limit every picture to the window the user pointed at. Record its `CGWindowID` at point time, and list only that window (plus its child sheets and pop-ups) in `SCContentFilter`. Make rule 5b ask for a target outside that window. The other option keeps the current scope and adds a `StepRisk` ask before the first click or scroll per web area in a task. In `scripts/verify/app.py`, run `act_other_app` again with a second window of the fixture process as the decoy. The check passes only when the look picture leaves that window out and no click reaches it before an ask.

#### [MEDIUM] Approving one web-field step lets any later text into that field run, but the ask does not say so (open from round 2)
- **File:** `Sources/WieldCore/StepRisk.swift:127-128`, `Sources/WieldCore/TaskLoop.swift:81-83`
- **Category:** Approval scope wider than the prompt shown (consent bypass)
- **Description:** The ask still reads `The field is in a web page, and the page can read "<text>" as soon as Wield enters it.` After the user approves, `stepTaken` adds the field to `approvedWebFields`. Every later `type`, `typeAt`, or `replace` into an equal `StepTarget` then runs with any text and no ask. `AGENTS.md` and `README.md` now state this scope. The ask row the user acts on does not. The binding compares the app, kind, label, flags, and frame, but not the page. So a field at the same frame on a look-alike page also counts as approved.
- **Recommendation:** Say in the ask that Approve covers later text into this field for the rest of the task. Add the web area's `AXURL` to the binding. Add `StepRiskTests` rows for both.

#### [MEDIUM] The ask word list misses common irreversible labels, and only typing sets the button ask (open from rounds 1 and 2)
- **File:** `Sources/WieldCore/StepRisk.swift:52-57`, `Sources/WieldCore/TaskLoop.swift:84-88`
- **Category:** Missing ask before a consequential step (classifier coverage)
- **Description:** No change since round 2. These labels run with no ask: "Don't Save", "Replace", "Merge pull request", "Unsubscribe", "Check out", "Shut Down", and "Install". Only `replace`, `type`, and `typeAt` set `typedSinceButton`. So a form changed through a checkbox, radio button, or pop-up button, then "Save" or "Continue", runs with no ask.
- **Recommendation:** Add those verbs and the phrase "check out". Set the flag after a click on a checkbox, radio button, or pop-up button. Add `StepRiskTests` rows for each case.

#### [LOW] A web-area walk that fails a parent read counts the field as outside a web page (open from round 2)
- **File:** `Sources/Wield/Capture/ElementReader.swift:689`
- **Category:** Fail-open check (rule 5a)
- **Description:** `isInWebArea` returns `false` when `kAXParentAttribute` cannot be read. The doc comment at `ElementReader.swift:680-682` says a field counts as inside when Wield cannot tell. A typing step into that web field then runs with no ask.
- **Recommendation:** Return `true` when the parent read fails before the walk reaches a window or application role.

#### [LOW] The ask row shows the full screen label, which can imitate Wield's own text (open from rounds 1 and 2)
- **File:** `Sources/WieldCore/StepRisk.swift:202`
- **Category:** UI spoofing in the approval prompt
- **Description:** `"The \(kind.noun) \"\(label)\" can \(outcome)."` puts the raw Accessibility label into the ask with no length cap. The rule 5a ask and `typeAtRefusal` cut their text with `TextFlattening.snippet` (`StepRisk.swift:123`, `179`).
- **Recommendation:** Pass the label through `TextFlattening.snippet(label, limit: PointControl.labelLimit)`.

#### [LOW] The password-field refusal covers only a typeAt's first target read (open from rounds 1 and 2)
- **File:** `Sources/Wield/Capture/ElementReader.swift:1001`, `Sources/Wield/Capture/ElementReader.swift:792-795`
- **Category:** Incomplete enforcement of "Wield does not type into password fields"
- **Description:** `typeAtFocus` checks only `isEditable` on the focused field. `StepRisk` refuses a secure target only for `typeAt` (`StepRisk.swift:177`). `focusedFieldHolds` does not check the secure subrole after a typeAt's click.
- **Recommendation:** In `typeAtFocus` and `focusedFieldHolds`, refuse with check `secure-field` when the focused element has `kAXSecureTextFieldSubrole`. In `StepRisk`, refuse every step with `enteredText` whose target `isSecure`.

#### [LOW] A click's target is read before the pointer moves, so a page can swap the element under it
- **File:** `Sources/Wield/Capture/ElementReader.swift:268-302`, `Sources/Wield/Act/InputPoster.swift:20-31`
- **Category:** Time-of-check to time-of-use gap (clickjacking)
- **Description:** `run` reads the target at the point and the gate decides. Then `InputPoster.click` posts two pointer moves, then mouse down and up, 12 ms apart. A page sees the moves. On `mousemove`, it can put a different element under the pointer, such as a framed "Buy" button from a site that allows framing. The click lands on an element that Wield never read. A page script needs no action from the user to do this. The harm is limited to the page itself and to sites that allow framing.
- **Recommendation:** Post the moves first. Then read the target again and run the gate again. Post mouse down only when the second read equals the first.

### Refuted by verification

Nothing refuted.

### Summary

| Severity | Count |
|----------|-------|
| CRITICAL | 0     |
| HIGH     | 1     |
| MEDIUM   | 2     |
| LOW      | 4     |

Coverage: read 22 of 42 changed files; not read: CHANGELOG.md (doc), .claude/skills/driving-the-app/SKILL.md (doc), Sources/Wield/Panel/ChatPanel.swift (grep only: no NSApp.activate), Sources/Wield/Panel/ChatView.swift (grep only: test-hook guards), Sources/Wield/PointMode/OverlayWindow.swift (overlay drawing), Sources/Wield/PointMode/PointModeController.swift (3-line change), Sources/Wield/Settings/SettingsView.swift (grep only: text), Sources/WieldCore/Models.swift (data types), Sources/WieldE2E/main.swift (test driver), Tests/EndToEnd/act.html (test fixture), Tests/EndToEnd/fixture.html (test fixture), Tests/WieldCoreTests/ActionTests.swift (test), Tests/WieldCoreTests/CommandConnectionTests.swift (test), Tests/WieldCoreTests/FieldSnapshotTests.swift (test), Tests/WieldCoreTests/OpenAIConnectionTests.swift (test), Tests/WieldCoreTests/PromptAndTextTests.swift (test), Tests/WieldCoreTests/StepRiskTests.swift (test, read by the skeptic), Tests/WieldCoreTests/TaskLoopTests.swift (test), scripts/verify/app.py (verifier), scripts/verify/harness.py (verifier); outside the range: none.

**Verdict:** FAIL
