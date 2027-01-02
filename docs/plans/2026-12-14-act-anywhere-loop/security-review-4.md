---
topic: act-anywhere-loop
date: 2026-12-14
phase: security-review
verdict: FAIL
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..342f0330f59e1735532ae0425658d90a316107c9

## Depth

depth=deep
base_depth=deep
lines=9289
files=42
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [security-reviewer] #### [HIGH] A scroll on a WebKit page's own scroll bar runs with no page ask, so the page ask added for round 3 can be skipped - **File:** `Sources/Wield/Capture/ElementReader.swift:752-762`, `Sources/WieldCore/StepRisk.swift:140-143`, `Sources/WieldCore/StepRisk.swift:177` - **Category:** Prompt injection to data exfiltration. This bypasses the fix for the round-3 HIGH (`2db7201`). - **Description:** The owner chose the per-page ask (decision B in `1-task.md`). For a step that lands inside the page's `AXWebArea`, the ask is in place. The gap is a scroll whose point is on the page's scroll bar, where the step runs with no ask on a page the user never approved: - In WebKit (Safari and any `WKWebView`), the main frame's scroll bars are `AXScrollBar` children of the `AXScrollArea`. The `AXWebArea` is a sibling of the scroll bars, not their parent. - WebCore's `AccessibilityScrollView` hit test checks the scroll bars first. So `pointRead` at the scroll bar strip returns the `AXScrollBar`. - `webArea(of:)` walks the parent chain: scroll bar, then scroll area, up to `AXWindow`. It returns `.outside` (`ElementReader.swift:757`). - The target has a frame, so the scroll verdict is `.run` (`StepRisk.swift:143`). `pageAsk` returns nil because `inWebArea` is false (`StepRisk.swift:177`). - `InputPoster.scroll` (`InputPoster.swift:90-105`) posts the wheel event at that point, which scrolls the page. The page reads its new `scrollY`. This is the round-3 attack path. Text on a page tells the model to scroll at the right edge by amounts that spell out a code it sees in another window of the same browser. Each amount can be 1 to 25 lines (`Actions.swift:346`). In this case the user never sees an ask at all. With an iframe, the same thing happens one level down: the iframe's scroll bar sits under the parent page's web area, so a scroll there counts as the parent page while it scrolls the iframe's page. `StepRiskTests.swift:495` ("a scroll outside a web area runs") encodes the `.run` result. No test or verifier uses a scroll bar target. A fresh skeptic tried to refute this and replied CONFIRMED: no guard in `gate`, `run`, or `InputPoster`, and a grep for `AXScrollBar` finds nothing. Confidence: high on the code path. Moderate on the WebKit tree, because neither of us printed it against a live page. - **Recommendation:** 1. Per `AGENTS.md`, print the accessibility tree at the fixture web view's scroll bar first. 2. In `webArea(of:)`, when the walk reaches an `AXScrollArea` that has an `AXWebArea` child, treat the element as inside that web area and read that area's `AXURL`. 3. Give the iframe scroll bar the same treatment: the nearest scroll area's web area child decides the page. 4. In `scripts/verify/app.py`, add a check: a scripted scroll at the fixture web view's scroll bar strip asks on an unapproved page, and the page's wheel count stays 0.

### Major

None.

### Minor and below

- [security-reviewer] #### [MEDIUM] The ask word list misses common irreversible labels, and only typing sets the button ask (open since round 1) - **File:** `Sources/WieldCore/StepRisk.swift:63-68`, `Sources/WieldCore/TaskLoop.swift:87-91` - **Category:** Missing ask before a consequential step (classifier coverage) - **Description:** This is unchanged since round 3. These labels still run with no ask on a native target or an approved page: "Don't Save", "Replace", "Merge pull request", "Unsubscribe", "Check out", "Shut Down", and "Install". "Unsubscribe" does not match "subscribe", because the match checks only the start of each word. Only `replace`, `type`, and `typeAt` set `typedSinceButton`. So after the model changes a form through a checkbox, radio button, or pop-up button, a click on "Save" or "Continue" runs with no ask. - **Recommendation:** Add those verbs and the phrase "check out". Set the flag after a click on a checkbox, radio button, or pop-up button. Add a `StepRiskTests` row for each case.
- [security-reviewer] #### [LOW] The ask row shows the full screen label, which can imitate Wield's own text (open since round 1) - **File:** `Sources/WieldCore/StepRisk.swift:267` - **Category:** UI spoofing in the approval prompt - **Description:** `"The \(kind.noun) \"\(label)\" can \(outcome)."` puts the raw Accessibility label into the ask with no length cap. A page controls that label. The rule 5a ask, the `typeAtRefusal` text, and the new page ask all cut their text with `TextFlattening.snippet` (`StepRisk.swift:155`, `244`, `182`). - **Recommendation:** Pass the label through `TextFlattening.snippet(label, limit: PointControl.labelLimit)`.
- [security-reviewer] #### [LOW] A click's target is read before the pointer moves, so a page can swap the element under it (open from round 3) - **File:** `Sources/Wield/Act/InputPoster.swift:20-31`, `Sources/Wield/Capture/ElementReader.swift:323-367` - **Category:** Time-of-check to time-of-use gap (clickjacking) - **Description:** `run` reads the target and runs the gate. After that, `InputPoster.click` posts two pointer moves, then mouse down and mouse up, 12 ms apart. On `mousemove`, a page can put a different element under the pointer, such as a framed "Buy" button or a frame from a page the user never approved. The click then lands on an element Wield never read. With the page ask in place, this also lets a click reach a frame whose page has its own unapproved web area. - **Recommendation:** Post the moves first. Then read the target again and run the gate again. Post mouse down only when the second read equals the first.

## Reports

### security-reviewer

## Security Review

### Findings

#### [HIGH] A scroll on a WebKit page's own scroll bar runs with no page ask, so the page ask added for round 3 can be skipped
- **File:** `Sources/Wield/Capture/ElementReader.swift:752-762`, `Sources/WieldCore/StepRisk.swift:140-143`, `Sources/WieldCore/StepRisk.swift:177`
- **Category:** Prompt injection to data exfiltration. This bypasses the fix for the round-3 HIGH (`2db7201`).
- **Description:** The owner chose the per-page ask (decision B in `1-task.md`). For a step that lands inside the page's `AXWebArea`, the ask is in place. The gap is a scroll whose point is on the page's scroll bar, where the step runs with no ask on a page the user never approved:
  - In WebKit (Safari and any `WKWebView`), the main frame's scroll bars are `AXScrollBar` children of the `AXScrollArea`. The `AXWebArea` is a sibling of the scroll bars, not their parent.
  - WebCore's `AccessibilityScrollView` hit test checks the scroll bars first. So `pointRead` at the scroll bar strip returns the `AXScrollBar`.
  - `webArea(of:)` walks the parent chain: scroll bar, then scroll area, up to `AXWindow`. It returns `.outside` (`ElementReader.swift:757`).
  - The target has a frame, so the scroll verdict is `.run` (`StepRisk.swift:143`). `pageAsk` returns nil because `inWebArea` is false (`StepRisk.swift:177`).
  - `InputPoster.scroll` (`InputPoster.swift:90-105`) posts the wheel event at that point, which scrolls the page. The page reads its new `scrollY`.

  This is the round-3 attack path. Text on a page tells the model to scroll at the right edge by amounts that spell out a code it sees in another window of the same browser. Each amount can be 1 to 25 lines (`Actions.swift:346`). In this case the user never sees an ask at all. With an iframe, the same thing happens one level down: the iframe's scroll bar sits under the parent page's web area, so a scroll there counts as the parent page while it scrolls the iframe's page.

  `StepRiskTests.swift:495` ("a scroll outside a web area runs") encodes the `.run` result. No test or verifier uses a scroll bar target. A fresh skeptic tried to refute this and replied CONFIRMED: no guard in `gate`, `run`, or `InputPoster`, and a grep for `AXScrollBar` finds nothing. Confidence: high on the code path. Moderate on the WebKit tree, because neither of us printed it against a live page.
- **Recommendation:**
  1. Per `AGENTS.md`, print the accessibility tree at the fixture web view's scroll bar first.
  2. In `webArea(of:)`, when the walk reaches an `AXScrollArea` that has an `AXWebArea` child, treat the element as inside that web area and read that area's `AXURL`.
  3. Give the iframe scroll bar the same treatment: the nearest scroll area's web area child decides the page.
  4. In `scripts/verify/app.py`, add a check: a scripted scroll at the fixture web view's scroll bar strip asks on an unapproved page, and the page's wheel count stays 0.

#### [MEDIUM] The ask word list misses common irreversible labels, and only typing sets the button ask (open since round 1)
- **File:** `Sources/WieldCore/StepRisk.swift:63-68`, `Sources/WieldCore/TaskLoop.swift:87-91`
- **Category:** Missing ask before a consequential step (classifier coverage)
- **Description:** This is unchanged since round 3. These labels still run with no ask on a native target or an approved page: "Don't Save", "Replace", "Merge pull request", "Unsubscribe", "Check out", "Shut Down", and "Install". "Unsubscribe" does not match "subscribe", because the match checks only the start of each word. Only `replace`, `type`, and `typeAt` set `typedSinceButton`. So after the model changes a form through a checkbox, radio button, or pop-up button, a click on "Save" or "Continue" runs with no ask.
- **Recommendation:** Add those verbs and the phrase "check out". Set the flag after a click on a checkbox, radio button, or pop-up button. Add a `StepRiskTests` row for each case.

#### [LOW] The ask row shows the full screen label, which can imitate Wield's own text (open since round 1)
- **File:** `Sources/WieldCore/StepRisk.swift:267`
- **Category:** UI spoofing in the approval prompt
- **Description:** `"The \(kind.noun) \"\(label)\" can \(outcome)."` puts the raw Accessibility label into the ask with no length cap. A page controls that label. The rule 5a ask, the `typeAtRefusal` text, and the new page ask all cut their text with `TextFlattening.snippet` (`StepRisk.swift:155`, `244`, `182`).
- **Recommendation:** Pass the label through `TextFlattening.snippet(label, limit: PointControl.labelLimit)`.

#### [LOW] A click's target is read before the pointer moves, so a page can swap the element under it (open from round 3)
- **File:** `Sources/Wield/Act/InputPoster.swift:20-31`, `Sources/Wield/Capture/ElementReader.swift:323-367`
- **Category:** Time-of-check to time-of-use gap (clickjacking)
- **Description:** `run` reads the target and runs the gate. After that, `InputPoster.click` posts two pointer moves, then mouse down and mouse up, 12 ms apart. On `mousemove`, a page can put a different element under the pointer, such as a framed "Buy" button or a frame from a page the user never approved. The click then lands on an element Wield never read. With the page ask in place, this also lets a click reach a frame whose page has its own unapproved web area.
- **Recommendation:** Post the moves first. Then read the target again and run the gate again. Post mouse down only when the second read equals the first.

### Refuted by verification

Nothing refuted.

### Summary

| Severity | Count |
|----------|-------|
| CRITICAL | 0     |
| HIGH     | 1     |
| MEDIUM   | 1     |
| LOW      | 2     |

Coverage: read 12 of 42 changed files; not read: .claude/skills/driving-the-app/SKILL.md (doc), CHANGELOG.md (doc), README.md (doc), Sources/Wield/Act/InputWatcher.swift (unchanged since round 3), Sources/Wield/Panel/ChatPanel.swift (unchanged since round 3), Sources/Wield/Permissions.swift (9-line change), Sources/Wield/PointMode/HotKey.swift (hotkey registration), Sources/Wield/PointMode/OverlayWindow.swift (overlay drawing), Sources/Wield/PointMode/PointModeController.swift (3-line change), Sources/Wield/Settings/SettingsView.swift (text), Sources/WieldCore/Connections/CommandConnection.swift (2-line change), Sources/WieldCore/Connections/ConnectionConfig.swift (config flag), Sources/WieldCore/Connections/OpenAICompatibleConnection.swift (request body), Sources/WieldCore/Models.swift (data types), Sources/WieldCore/OwnWindows.swift (4-line change), Sources/WieldCore/PromptComposer.swift (prompt text), Sources/WieldCore/ScreenPicture.swift (data type), Sources/WieldE2E/main.swift (test driver), Sources/WieldFixture/main.swift (test fixture), Tests/EndToEnd/act.html (test fixture), Tests/EndToEnd/fixture.html (test fixture), Tests/WieldCoreTests/ActionTests.swift (test), Tests/WieldCoreTests/CommandConnectionTests.swift (test), Tests/WieldCoreTests/FieldSnapshotTests.swift (test), Tests/WieldCoreTests/OpenAIConnectionTests.swift (test), Tests/WieldCoreTests/PromptAndTextTests.swift (test), Tests/WieldCoreTests/TaskLoopTests.swift (test), scripts/verify/app.py (verifier), scripts/verify/harness.py (verifier), scripts/verify/stub-model.py (test stub); outside the range: none.

**Verdict:** FAIL
