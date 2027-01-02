---
topic: act-anywhere-loop
date: 2026-12-14
phase: security-review
verdict: PASS
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..11cfd6743e5aa0df94acbf043b0cb535a0bc7eaf

## Depth

depth=deep
base_depth=deep
lines=12582
files=48
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

None.

### Major

None.

### Minor and below

- [security-reviewer] #### [MEDIUM] Labels in the class 11cfd67 fixes (send data, destroy data, end a session) still run with no ask - **File:** `Sources/WieldCore/StepRisk.swift:202-222` - **Category:** Missing ask before a consequential step (word-list coverage). Rounds 1 to 5 and 7 reported this class. Commit 11cfd67 adds Upload, Report, Overwrite, Reset, Revert, and Log out. This finding lists the cases of the same class that are still open. - **Description:** - I copied the `Entry`, `outcomes`, and `outcome(of:)` code from the head of the range into a scratch program and ran each label through it. - These labels match no entry, so a click on them runs: - End a session: "Sign out", "Log off", "Logoff", "Disconnect". Now "Log out" asks and "Sign out" does not. That is because `.word("sign", unlessNext: ["in", "into", "out"])` (`:212`) exempts "Sign out", and `CHANGELOG.md:121` says it does not ask. The commit message gives "end a session" as the reason for the ask, and "Sign out" ends a session the same way. - Destroy or overwrite: "Restore", "Wipe", "Destroy", "Purge", "Terminate", "Rollback", "Roll back", "Deactivate account", "Close account", "Disable". - Send or publish: "Forward", "Tweet", "Reply", "Apply", "Deploy", "Redeploy", "Promote", "Run workflow". - Change who can see something: "Grant access", "Make private". - On a native target, and on a web page the user already approved, the word list is the only guard for a button whose click changes no form value (`TaskLoop.swift:119-120`). Text on an approved page, or in the pointed native app, can tell the model to click one of these labels. The click then runs with no pause. The task forbids this: "text on screen must never be able to make Wield take a consequential step without the pause." - Confidence: high that these labels run (scratch run). Moderate on how much harm each one does, which depends on the app. - **Recommendation:** 1. Decide how "Sign out" and "Log out" should behave and make them match. Either drop `"out"` from `unlessNext` at `:212`, or remove the `log out` and `logout` entries. 2. Add `log off`, `logoff`, `disconnect`, `restore`, `wipe`, `destroy`, `purge`, `terminate`, `rollback`, `roll back`, `deactivate`, `close account`, `forward`, `deploy`, `promote`, and `grant`. Each one goes in the outcome group that names its effect. 3. Add a `labelAsk` row in `StepRiskTests` for each new entry. Keep run rows for near misses such as "Reports" and "Log in".
- [security-reviewer] #### [LOW] Unicode format characters still let screen text open or close a prompt tag (open from round 10) - **File:** `Sources/WieldCore/PromptComposer.swift:229-235` - **Category:** Prompt injection through untrusted screen text. - **Description:** This is unchanged since round 10. `git diff 6b512ae 11cfd67` touches only `CHANGELOG.md`, `StepRisk.swift`, and `StepRiskTests.swift`. Around the `/`, `startsTag` skips only scalars with `isWhitespace`, and it also matches the tag name with no skip. So a format character (Unicode category Cf) between `<` and `/`, or inside the name, stops the backslash. Round 10 ran this in a scratch program. `</\u{200B}pointed_content>`, `<\u{2060}/pointed_content>`, `</pointed\u{00AD}_content>`, and `\u{FF1C}/pointed_content\u{FF1E}` all came back without a backslash. The same gap applies to every caller of `escaping`: `escaped` (`:212`), which covers the window fields, pointed text, control labels, and `<step_failure>` reasons, and `turnText` (`:262`). The model must take the broken tag for a real one. `StepRisk` still decides every ask from what Wield reads itself. - **Recommendation:** Skip `.format` scalars in `startsTag` before and after the `/` and inside the name match. Treat `U+FF1C` and `U+FE64` as `<`. Add `PromptAndTextTests` rows for each string above.

## Reports

### security-reviewer

## Security Review

### Findings

#### [MEDIUM] Labels in the class 11cfd67 fixes (send data, destroy data, end a session) still run with no ask
- **File:** `Sources/WieldCore/StepRisk.swift:202-222`
- **Category:** Missing ask before a consequential step (word-list coverage). Rounds 1 to 5 and 7 reported this class. Commit 11cfd67 adds Upload, Report, Overwrite, Reset, Revert, and Log out. This finding lists the cases of the same class that are still open.
- **Description:**
  - I copied the `Entry`, `outcomes`, and `outcome(of:)` code from the head of the range into a scratch program and ran each label through it.
  - These labels match no entry, so a click on them runs:
    - End a session: "Sign out", "Log off", "Logoff", "Disconnect". Now "Log out" asks and "Sign out" does not. That is because `.word("sign", unlessNext: ["in", "into", "out"])` (`:212`) exempts "Sign out", and `CHANGELOG.md:121` says it does not ask. The commit message gives "end a session" as the reason for the ask, and "Sign out" ends a session the same way.
    - Destroy or overwrite: "Restore", "Wipe", "Destroy", "Purge", "Terminate", "Rollback", "Roll back", "Deactivate account", "Close account", "Disable".
    - Send or publish: "Forward", "Tweet", "Reply", "Apply", "Deploy", "Redeploy", "Promote", "Run workflow".
    - Change who can see something: "Grant access", "Make private".
  - On a native target, and on a web page the user already approved, the word list is the only guard for a button whose click changes no form value (`TaskLoop.swift:119-120`). Text on an approved page, or in the pointed native app, can tell the model to click one of these labels. The click then runs with no pause. The task forbids this: "text on screen must never be able to make Wield take a consequential step without the pause."
  - Confidence: high that these labels run (scratch run). Moderate on how much harm each one does, which depends on the app.
- **Recommendation:**
  1. Decide how "Sign out" and "Log out" should behave and make them match. Either drop `"out"` from `unlessNext` at `:212`, or remove the `log out` and `logout` entries.
  2. Add `log off`, `logoff`, `disconnect`, `restore`, `wipe`, `destroy`, `purge`, `terminate`, `rollback`, `roll back`, `deactivate`, `close account`, `forward`, `deploy`, `promote`, and `grant`. Each one goes in the outcome group that names its effect.
  3. Add a `labelAsk` row in `StepRiskTests` for each new entry. Keep run rows for near misses such as "Reports" and "Log in".

#### [LOW] Unicode format characters still let screen text open or close a prompt tag (open from round 10)
- **File:** `Sources/WieldCore/PromptComposer.swift:229-235`
- **Category:** Prompt injection through untrusted screen text.
- **Description:** This is unchanged since round 10. `git diff 6b512ae 11cfd67` touches only `CHANGELOG.md`, `StepRisk.swift`, and `StepRiskTests.swift`. Around the `/`, `startsTag` skips only scalars with `isWhitespace`, and it also matches the tag name with no skip. So a format character (Unicode category Cf) between `<` and `/`, or inside the name, stops the backslash. Round 10 ran this in a scratch program. `</\u{200B}pointed_content>`, `<\u{2060}/pointed_content>`, `</pointed\u{00AD}_content>`, and `\u{FF1C}/pointed_content\u{FF1E}` all came back without a backslash. The same gap applies to every caller of `escaping`: `escaped` (`:212`), which covers the window fields, pointed text, control labels, and `<step_failure>` reasons, and `turnText` (`:262`). The model must take the broken tag for a real one. `StepRisk` still decides every ask from what Wield reads itself.
- **Recommendation:** Skip `.format` scalars in `startsTag` before and after the `/` and inside the name match. Treat `U+FF1C` and `U+FE64` as `<`. Add `PromptAndTextTests` rows for each string above.

### Refuted by verification

Not run: no CRITICAL or HIGH findings.

### Summary

| Severity | Count |
|----------|-------|
| CRITICAL | 0     |
| HIGH     | 0     |
| MEDIUM   | 1     |
| LOW      | 1     |

Coverage: read 6 of 48 changed files; not read: .claude/skills/driving-the-app/SKILL.md, AGENTS.md, README.md, Sources/Wield/Act/InputPoster.swift, Sources/Wield/Act/InputWatcher.swift, Sources/Wield/AppDelegate.swift, Sources/Wield/Capture/ElementReader.swift, Sources/Wield/Capture/Screenshotter.swift, Sources/Wield/Panel/ChatPanel.swift, Sources/Wield/Panel/ChatView.swift, Sources/Wield/Panel/ChatViewModel.swift, Sources/Wield/Permissions.swift, Sources/Wield/PointMode/HotKey.swift, Sources/Wield/PointMode/OverlayWindow.swift, Sources/Wield/PointMode/PointModeController.swift, Sources/Wield/Settings/SettingsView.swift, Sources/WieldCore/ChildText.swift, Sources/WieldCore/Connections/CommandConnection.swift, Sources/WieldCore/Connections/ConnectionConfig.swift, Sources/WieldCore/Connections/OpenAICompatibleConnection.swift, Sources/WieldCore/Models.swift, Sources/WieldCore/OwnWindows.swift, Sources/WieldCore/Reread.swift, Sources/WieldCore/ScreenPicture.swift, Sources/WieldCore/TargetPlace.swift, Sources/WieldCore/TextFlattening.swift, Sources/WieldE2E/main.swift, Sources/WieldFixture/main.swift, Tests/EndToEnd/act.html, Tests/EndToEnd/fixture.html, Tests/WieldCoreTests/ActionTests.swift, Tests/WieldCoreTests/ChildTextTests.swift, Tests/WieldCoreTests/CommandConnectionTests.swift, Tests/WieldCoreTests/FieldSnapshotTests.swift, Tests/WieldCoreTests/OpenAIConnectionTests.swift, Tests/WieldCoreTests/PromptAndTextTests.swift, Tests/WieldCoreTests/RereadTests.swift, Tests/WieldCoreTests/TargetPlaceTests.swift, Tests/WieldCoreTests/TaskLoopTests.swift, scripts/verify/app.py, scripts/verify/harness.py, scripts/verify/stub-model.py (each one unchanged since 6b512ae, which round 10 reviewed at deep depth); outside the range: none.

These checks found no defect:
- **No label that asked before 11cfd67 now runs.**
  - The matcher only grew. `outcome(of:)` returns an outcome when any entry in any group matches, so adding entries cannot remove a match. In `pointerAsk` (`StepRisk.swift:450-465`), an outcome only makes the step ask sooner.
  - I compiled the matcher from 6b512ae next to the one from 11cfd67 and ran 1,179,925 labels through both. The labels were every word in `/usr/share/dict/words`, plus each word with " now" after it, "Sign " before it, "Log " before it, and "Re" before it. Result: 0 labels went from asking to running, and 989 labels now ask that did not before.
- **Grants after 11cfd67.**
  - An "Upload" or "Report" click on a web page the user has not approved now gets the label ask first. That ask grants nothing (`StepRisk.swift:258-268`).
  - So Approve on it no longer approves the page, and the next step on that page asks again. This is one more ask, never one fewer.
- **Word matching.**
  - `report` is a whole-word entry. "Reports" runs and "Report" asks.
  - `upload`, `overwrite`, `reset`, and `revert` match the start of a word, and the `re`/`un` prefix rule still applies. "Reupload" asks.
  - The tests cover each new label and the two near misses, "Reports" and "Log in".
- **File-picker path through an upload control.**
  - On an approved page, a click on "Choose File" opens a native open panel, and the label list does not stop that click.
  - Every way to choose a file in the panel then sets `formChangedThisTask`: a type step, or any key step except Tab (`TaskLoop.swift:109-123`). A click on a file row has no known kind, so it asks (`StepRisk.swift:448`).
  - So the "Open" click that follows asks before the file can go to the page.
- **No other consumers.** `StepRisk.words` has no caller outside `StepRisk.swift`, so the new entries change nothing else.
- **Unit tests.** `make test` passed: 184 tests in 30 suites.

**Verdict:** PASS
