---
topic: act-anywhere-loop
date: 2026-12-14
phase: security-review
verdict: PASS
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

None.

### Major

None.

### Minor and below

- [security-reviewer] #### [MEDIUM] Labels in another language that use only English letters still run with no ask, and the non-English-letter ask covers buttons only (open since round 1) - **File:** `Sources/WieldCore/StepRisk.swift:398`, `Sources/WieldCore/StepRisk.swift:152-165`, `Sources/WieldCore/TaskLoop.swift:109-116`, `README.md:315-318` - **Category:** Missing ask before a consequential step (word-list coverage) - **Description:** Round 5's fix added the money, sign, and access words, and it cuts long hosts from the start (`StepRisk.swift:312-315`). The gaps below are still open. On a native target, or on a web page the user approved, each click runs with no ask: - **Other languages.** `pointerAsk` asks about an unknown label only when `kind == .button` and the label holds a letter outside English. Many labels in other languages use only English letters: "Supprimer", "Envoyer", "Enviar", "Eliminar", "Comprar", "Kaufen", "Bestellen", "Absenden". None of them matches a list entry. In Mail on a French Mac, a click on "Supprimer" deletes a message with no ask. - **Other control kinds.** The non-English-letter rule skips links, menu buttons, pop-up buttons, checkboxes, and radio buttons. On an approved page, a link labeled "Löschen" or "Ѕend" (with a Cyrillic Ѕ) runs. A combining accent, as in "Se\u{0301}nd", also stops the "send" prefix from matching. - **English words still missing:** "Reserve", "Book", "Call", "Join", "Decline", "Proceed". "Join" starts a meeting with the camera and microphone on. "Call" places a call. - **Typed-then-button rule.** In `TaskLoop.stepTaken`, only arrow keys set `typedSinceButton`. A Space key that ticks a checkbox and a Delete key in a field both change the form. Neither one sets the flag, so the next click on "Continue" runs with no ask. An arrow key on a slider does not set it either, because a slider has no `PointControl.Kind`. - **Wrong README example.** `README.md:318` says "Senden" gets no ask from its label. The code does ask, because "senden" starts with the "send" entry. `6-design.md:1328` lists the language gap as a known risk. The task's rule still says that text on screen must never make Wield take a consequential step without the pause. Text on an approved page can tell the model to click one of these labels. - **Recommendation:** 1. Ask before a click on any labeled control that has no list word when `Locale.preferredLanguages.first` is not English. 2. Apply the non-English-letter rule to every kind that does not take text. 3. Add "reserve", "call", "join", "decline", and "proceed". Add "book" as a whole word, so that "Bookmark" does not match. 4. Set `typedSinceButton` after a Space or Delete key step, and after any key step whose target has no kind. 5. Change the README example to "Envoyer". 6. Add a `StepRiskTests` row for each case.
- [security-reviewer] #### [LOW] A key step reads the app in front, so the key can reach another app's panel that holds the keyboard - **File:** `Sources/Wield/Capture/ElementReader.swift:1119-1125`, `Sources/Wield/Act/InputPoster.swift:80-85`, `README.md:220` - **Category:** The gate reads a different recipient from the one that gets the input - **Description:** `keyboardApp()` and `InputPoster.keyRecipient(_:)` take the key recipient from `NSWorkspace.shared.frontmostApplication`. - Design decision 32 rejected that read (`6-design.md:1160`). A non-activating panel of another app, such as Spotlight or a launcher, can hold the keyboard while the active app stays the same. - The code comment cites experiment E4: the system-wide focused-application read failed. For that outcome, the design requires the PR to name the panel gap (`6-design.md:1256`). - `README.md:220` says the app in front holds the keyboard. It names no gap. In that state, the gate reads the focused element of the active app, and the key goes to the other app's panel: - Tab and arrow keys run with no ask. - On an approved Return, the key goes to the panel, not to the app the ask named. A quick-reply or launcher panel can then send a message or run a command. Two things make this hard to reach. The user's own keys pause the task, and most launcher panels close when focus moves. `typeAt` is less exposed, because its click moves key focus to the clicked window first. - **Recommendation:** 1. Name the gap in the README Limits section, as the design requires. 2. Before a key step, also read `kAXFocusedApplicationAttribute` on the system-wide element. When that read works and names an app other than the frontmost one, fail the step. 3. Add a hand check with Spotlight open during a key step.

## Reports

### security-reviewer

## Security Review

### Findings

#### [MEDIUM] Labels in another language that use only English letters still run with no ask, and the non-English-letter ask covers buttons only (open since round 1)
- **File:** `Sources/WieldCore/StepRisk.swift:398`, `Sources/WieldCore/StepRisk.swift:152-165`, `Sources/WieldCore/TaskLoop.swift:109-116`, `README.md:315-318`
- **Category:** Missing ask before a consequential step (word-list coverage)
- **Description:** Round 5's fix added the money, sign, and access words, and it cuts long hosts from the start (`StepRisk.swift:312-315`). The gaps below are still open. On a native target, or on a web page the user approved, each click runs with no ask:
  - **Other languages.** `pointerAsk` asks about an unknown label only when `kind == .button` and the label holds a letter outside English. Many labels in other languages use only English letters: "Supprimer", "Envoyer", "Enviar", "Eliminar", "Comprar", "Kaufen", "Bestellen", "Absenden". None of them matches a list entry. In Mail on a French Mac, a click on "Supprimer" deletes a message with no ask.
  - **Other control kinds.** The non-English-letter rule skips links, menu buttons, pop-up buttons, checkboxes, and radio buttons. On an approved page, a link labeled "Löschen" or "Ѕend" (with a Cyrillic Ѕ) runs. A combining accent, as in "Se\u{0301}nd", also stops the "send" prefix from matching.
  - **English words still missing:** "Reserve", "Book", "Call", "Join", "Decline", "Proceed". "Join" starts a meeting with the camera and microphone on. "Call" places a call.
  - **Typed-then-button rule.** In `TaskLoop.stepTaken`, only arrow keys set `typedSinceButton`. A Space key that ticks a checkbox and a Delete key in a field both change the form. Neither one sets the flag, so the next click on "Continue" runs with no ask. An arrow key on a slider does not set it either, because a slider has no `PointControl.Kind`.
  - **Wrong README example.** `README.md:318` says "Senden" gets no ask from its label. The code does ask, because "senden" starts with the "send" entry.

  `6-design.md:1328` lists the language gap as a known risk. The task's rule still says that text on screen must never make Wield take a consequential step without the pause. Text on an approved page can tell the model to click one of these labels.
- **Recommendation:**
  1. Ask before a click on any labeled control that has no list word when `Locale.preferredLanguages.first` is not English.
  2. Apply the non-English-letter rule to every kind that does not take text.
  3. Add "reserve", "call", "join", "decline", and "proceed". Add "book" as a whole word, so that "Bookmark" does not match.
  4. Set `typedSinceButton` after a Space or Delete key step, and after any key step whose target has no kind.
  5. Change the README example to "Envoyer".
  6. Add a `StepRiskTests` row for each case.

#### [LOW] A key step reads the app in front, so the key can reach another app's panel that holds the keyboard
- **File:** `Sources/Wield/Capture/ElementReader.swift:1119-1125`, `Sources/Wield/Act/InputPoster.swift:80-85`, `README.md:220`
- **Category:** The gate reads a different recipient from the one that gets the input
- **Description:** `keyboardApp()` and `InputPoster.keyRecipient(_:)` take the key recipient from `NSWorkspace.shared.frontmostApplication`.
  - Design decision 32 rejected that read (`6-design.md:1160`). A non-activating panel of another app, such as Spotlight or a launcher, can hold the keyboard while the active app stays the same.
  - The code comment cites experiment E4: the system-wide focused-application read failed. For that outcome, the design requires the PR to name the panel gap (`6-design.md:1256`).
  - `README.md:220` says the app in front holds the keyboard. It names no gap.

  In that state, the gate reads the focused element of the active app, and the key goes to the other app's panel:
  - Tab and arrow keys run with no ask.
  - On an approved Return, the key goes to the panel, not to the app the ask named. A quick-reply or launcher panel can then send a message or run a command.

  Two things make this hard to reach. The user's own keys pause the task, and most launcher panels close when focus moves. `typeAt` is less exposed, because its click moves key focus to the clicked window first.
- **Recommendation:**
  1. Name the gap in the README Limits section, as the design requires.
  2. Before a key step, also read `kAXFocusedApplicationAttribute` on the system-wide element. When that read works and names an app other than the frontmost one, fail the step.
  3. Add a hand check with Spotlight open during a key step.

### Refuted by verification

Not run: no CRITICAL or HIGH findings.

### Summary

| Severity | Count |
|----------|-------|
| CRITICAL | 0     |
| HIGH     | 0     |
| MEDIUM   | 1     |
| LOW      | 1     |

Coverage: read 27 of 46 changed files; not read: .claude/skills/driving-the-app/SKILL.md (doc), CHANGELOG.md (lines 74-82 only), Sources/Wield/PointMode/OverlayWindow.swift (overlay drawing), Sources/Wield/Settings/SettingsView.swift (text), Sources/WieldE2E/main.swift (test driver), Sources/WieldFixture/main.swift (test fixture), Tests/EndToEnd/act.html (test fixture), Tests/EndToEnd/fixture.html (test fixture), Tests/WieldCoreTests/ActionTests.swift (test), Tests/WieldCoreTests/CommandConnectionTests.swift (test), Tests/WieldCoreTests/FieldSnapshotTests.swift (test), Tests/WieldCoreTests/OpenAIConnectionTests.swift (test), Tests/WieldCoreTests/PromptAndTextTests.swift (test), Tests/WieldCoreTests/RereadTests.swift (test), Tests/WieldCoreTests/StepRiskTests.swift (grep only), Tests/WieldCoreTests/TargetPlaceTests.swift (test), Tests/WieldCoreTests/TaskLoopTests.swift (test), scripts/verify/app.py (verifier), scripts/verify/stub-model.py (grep only); outside the range: none.

Checked with no defect found:
- **Hover match after the pointer arrives** (`StepRisk.swift:67-72`, `ElementReader.swift:771-825`). Only the frame can differ, and only when the hit test finds the same element. The gate then sees the first target, so an approval still binds that target.
- **Press fallback** (`ElementReader.swift:572-706`). Wield reads the control again at the same centre. The gate runs before the move and again before the click.
- **Cancel checks** right before each pointer move, mouse down, wheel event, key down, and typed character (`InputPoster.swift`).
- **Gate rules** (`StepRisk.verdict`). Only the last rule grants. A model mark never grants. Approval needs an exact target match, and a stop or a recorded result clears it.
- **Other checks:**
  - Page and field grants reset for each task.
  - Steps on Wield's own windows are refused, and a run pauses there.
  - The screenshot filter keeps only the pointed app's windows.
  - Test hooks stay inside `#if WIELD_TEST_HOOKS`.
  - The stub model binds to 127.0.0.1.
  - `make test` passed: 152 tests in 25 suites.

**Verdict:** PASS
