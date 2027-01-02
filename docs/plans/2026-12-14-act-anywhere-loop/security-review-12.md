---
topic: act-anywhere-loop
date: 2026-12-14
phase: security-review
verdict: PASS
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..187d95942d4e1dbbc287e42c4867b41a4ffc435e

## Depth

depth=deep
base_depth=deep
lines=12618
files=48
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

None.

### Major

None.

### Minor and below

- [security-reviewer] #### [MEDIUM] Some labels that end access, run jobs, or close apps still run with no ask - **File:** `Sources/WieldCore/StepRisk.swift:202-229` - **Category:** Missing ask before a consequential step (word-list coverage). Rounds 1 to 5, 7, and 11 reported this class. Commit 187d959 adds the labels that round 11 listed, except four. The owner left out "Reply" and "Apply" on purpose, so this finding does not count them. - **Description:** - I copied `Entry`, `outcomes`, and `outcome(of:)` from 187d959 into a scratch program and ran these labels through it. No entry matches them, so a click on a native button, or on a page the user already approved, runs with no pause: - Round 11 listed these, and 187d959 did not add them: "Disable", "Run workflow". - Same class, not yet reported: "Block", "Ban", "Kick", "Suspend", and "Change owner" change who can use something. "Change password" and "Lock" change an account. "Force Quit" and "Quit" can lose unsaved work. "Hang up" ends a call. "Format" can erase a disk. - Lower harm, because the step can be undone: "Archive", "Mute", "Unfollow". - `TaskLoop.changesNoFormValue` (`TaskLoop.swift:119-120`) treats a button click as a step that changes no form. So the word list is the only guard on these clicks. Text in the pointed app can tell the model to click one of them. - Confidence: high that these labels run (scratch run). Moderate on the harm, which depends on the app. - **Recommendation:** 1. Have the owner decide on each label above, as they did for Reply and Apply. 2. Add each approved label as an entry in the outcome group that names its effect. 3. Add a `labelAsk` row for each new entry. Add a run row for each near miss, such as "Blocked" and "Disabled".
- [security-reviewer] #### [LOW] Unicode format characters still let screen text open or close a prompt tag (open since round 10) - **File:** `Sources/WieldCore/PromptComposer.swift:228-234` - **Category:** Prompt injection through untrusted screen text. - **Description:** The code has not changed since round 11. `git diff 11cfd67 187d959` touches only `CHANGELOG.md`, `StepRisk.swift`, and `StepRiskTests.swift`. `startsTag` skips only whitespace scalars around the `/`, and it matches the tag name with no skip. A format character (Unicode category Cf) such as U+200B, U+2060, or U+00AD, placed there, stops the backslash. A fullwidth `<` (U+FF1C) also stops it. `StepRisk` still decides every ask from what Wield reads itself, so this does not remove an ask. - **Recommendation:** Skip `.format` scalars in `startsTag` before and after the `/` and inside the name match. Treat U+FF1C and U+FE64 as `<`. Add `PromptAndTextTests` rows for each case.

## Reports

### security-reviewer

## Security Review

### Findings

#### [MEDIUM] Some labels that end access, run jobs, or close apps still run with no ask
- **File:** `Sources/WieldCore/StepRisk.swift:202-229`
- **Category:** Missing ask before a consequential step (word-list coverage). Rounds 1 to 5, 7, and 11 reported this class. Commit 187d959 adds the labels that round 11 listed, except four. The owner left out "Reply" and "Apply" on purpose, so this finding does not count them.
- **Description:**
  - I copied `Entry`, `outcomes`, and `outcome(of:)` from 187d959 into a scratch program and ran these labels through it. No entry matches them, so a click on a native button, or on a page the user already approved, runs with no pause:
    - Round 11 listed these, and 187d959 did not add them: "Disable", "Run workflow".
    - Same class, not yet reported: "Block", "Ban", "Kick", "Suspend", and "Change owner" change who can use something. "Change password" and "Lock" change an account. "Force Quit" and "Quit" can lose unsaved work. "Hang up" ends a call. "Format" can erase a disk.
  - Lower harm, because the step can be undone: "Archive", "Mute", "Unfollow".
  - `TaskLoop.changesNoFormValue` (`TaskLoop.swift:119-120`) treats a button click as a step that changes no form. So the word list is the only guard on these clicks. Text in the pointed app can tell the model to click one of them.
  - Confidence: high that these labels run (scratch run). Moderate on the harm, which depends on the app.
- **Recommendation:**
  1. Have the owner decide on each label above, as they did for Reply and Apply.
  2. Add each approved label as an entry in the outcome group that names its effect.
  3. Add a `labelAsk` row for each new entry. Add a run row for each near miss, such as "Blocked" and "Disabled".

#### [LOW] Unicode format characters still let screen text open or close a prompt tag (open since round 10)
- **File:** `Sources/WieldCore/PromptComposer.swift:228-234`
- **Category:** Prompt injection through untrusted screen text.
- **Description:** The code has not changed since round 11. `git diff 11cfd67 187d959` touches only `CHANGELOG.md`, `StepRisk.swift`, and `StepRiskTests.swift`. `startsTag` skips only whitespace scalars around the `/`, and it matches the tag name with no skip. A format character (Unicode category Cf) such as U+200B, U+2060, or U+00AD, placed there, stops the backslash. A fullwidth `<` (U+FF1C) also stops it. `StepRisk` still decides every ask from what Wield reads itself, so this does not remove an ask.
- **Recommendation:** Skip `.format` scalars in `startsTag` before and after the `/` and inside the name match. Treat U+FF1C and U+FE64 as `<`. Add `PromptAndTextTests` rows for each case.

### Refuted by verification

Not run: no CRITICAL or HIGH findings.

### Summary

| Severity | Count |
|----------|-------|
| CRITICAL | 0     |
| HIGH     | 0     |
| MEDIUM   | 1     |
| LOW      | 1     |

Coverage: read 6 of 48 changed files; not read: .claude/skills/driving-the-app/SKILL.md, README.md, Sources/Wield/Act/InputPoster.swift, Sources/Wield/Act/InputWatcher.swift, Sources/Wield/AppDelegate.swift, Sources/Wield/Capture/ElementReader.swift, Sources/Wield/Capture/Screenshotter.swift, Sources/Wield/Panel/ChatPanel.swift, Sources/Wield/Panel/ChatView.swift, Sources/Wield/Panel/ChatViewModel.swift, Sources/Wield/Permissions.swift, Sources/Wield/PointMode/HotKey.swift, Sources/Wield/PointMode/OverlayWindow.swift, Sources/Wield/PointMode/PointModeController.swift, Sources/Wield/Settings/SettingsView.swift, Sources/WieldCore/Actions.swift, Sources/WieldCore/ChildText.swift, Sources/WieldCore/Connections/CommandConnection.swift, Sources/WieldCore/Connections/ConnectionConfig.swift, Sources/WieldCore/Connections/OpenAICompatibleConnection.swift, Sources/WieldCore/Models.swift, Sources/WieldCore/OwnWindows.swift, Sources/WieldCore/Reread.swift, Sources/WieldCore/ScreenPicture.swift, Sources/WieldCore/TargetPlace.swift, Sources/WieldCore/TextFlattening.swift, Sources/WieldE2E/main.swift, Sources/WieldFixture/main.swift, Tests/EndToEnd/act.html, Tests/EndToEnd/fixture.html, Tests/WieldCoreTests/ActionTests.swift, Tests/WieldCoreTests/ChildTextTests.swift, Tests/WieldCoreTests/CommandConnectionTests.swift, Tests/WieldCoreTests/FieldSnapshotTests.swift, Tests/WieldCoreTests/OpenAIConnectionTests.swift, Tests/WieldCoreTests/PromptAndTextTests.swift, Tests/WieldCoreTests/RereadTests.swift, Tests/WieldCoreTests/TargetPlaceTests.swift, Tests/WieldCoreTests/TaskLoopTests.swift, scripts/verify/app.py, scripts/verify/harness.py, scripts/verify/stub-model.py (each unchanged since 11cfd67, which round 11 reviewed at deep depth); outside the range: none.

These checks found no defect:
- **No label that asked before 187d959 now runs.**
  - 187d959 only adds entries. It removes no entry, and it adds no `unlessNext` word. `outcome(of:)` returns an outcome when any entry matches, so a new entry cannot remove a match. A new entry only changes which outcome text the ask shows.
  - I compiled the matcher from 11cfd67 next to the one from 187d959. I ran 1,888,208 labels through both: every word in `/usr/share/dict/words`, alone and with " now", "Sign ", "Log ", "Re", "Un", "Make ", or "Close " added. 0 labels went from asking to running. 497 labels ask now that ran before.
- **Sign out.** "Sign out", "Signout", "Sign-out", "Sign  Out", "Sign\u{200B}out", and "Sign Out of All Devices" now ask under "change your Mac or an account". "Sign in" still runs. "Sign off" still asks. `CHANGELOG.md` no longer says Sign out runs. No other doc in the range says it does.
- **Whole-word entries.** "Deployments", "Tweets", "Grants", "Disconnected", "Granted", "Promotion", "Terminal", and "Restoration" run. "Redeploy" and "Retweet" ask through the `re` prefix rule. The tests cover the new labels and their near misses.
- **Grants.** Label asks grant nothing (`StepRisk.swift:262-266`). So a new label ask on a page the user has not approved adds an ask and never approves the page.
- **Other consumers.** `StepRisk.words` has no caller outside `StepRisk.swift`.
- **Unit tests.** `make test` passed: 184 tests in 30 suites.

**Verdict:** PASS
