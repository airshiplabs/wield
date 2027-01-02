---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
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

- [code-reviewer] **suggestion (non-blocking):** New whole-word entries in earlier outcome groups now change the reason on labels that asked correctly before. The matcher returns the first group that matches any word in the label (`StepRisk.swift:484-490`). This commit puts `tweet`, `deploy`, `forward`, and `promote` in group 1 and `restore` in group 2, so they now come before the label's real verb. Checked with both matcher copies: file: Sources/WieldCore/StepRisk.swift:206
- [code-reviewer] **suggestion (non-blocking):** Multi-word entries match only when the words are next to each other. Common phrasings of the newly approved labels still run with no ask. Probe results: "Close my account" runs, "Make this repository private" runs, and "Log me off" runs. "Sign me out" asks, but with the reason "can decide or sign something for you". `Entry.matches` compares `parts` against adjacent label words only (`StepRisk.swift:186-195`). "Close my account" ends an account and gets no ask when nothing else raises one. Found by agy, and I confirmed it. file: Sources/WieldCore/StepRisk.swift:221
- [code-reviewer] **nitpick (non-blocking):** `.prefix` applies a prefix match to every word of a phrase, and the new single-word prefix entries match status and tab labels. Both cause extra asks, which is the safe direction. Probe results: "Signed out", "Signing out", "Log offline", "Show log offset", "Close accounts", "Make privately", "Roll backup", "Rollbacks", "Terminated", "Restored", and "Deactivated users" all ask. The commit message says that words which also name a tab match as whole words only. That is true for `deploy`, `tweet`, `grant`, and `disconnect`, but not for `rollback`, `terminate`, `restore`, or `deactivate`. This is the same class that round 15 reported for `log out`. Found by agy for part of the list. I confirmed every label listed. file: Sources/WieldCore/StepRisk.swift:210
- [code-reviewer] **nitpick (non-blocking):** The `Entry` doc comment says `unlessNext` names words that "make it a harmless label". `"out"` stays in `.word("sign", unlessNext: ["in", "into", "out"])` at `:217`. Now that word only passes "Sign out" to the later group "change your Mac or an account" at `:226`, so "Sign out" is no longer a harmless label. Found by agy, and I confirmed it. file: Sources/WieldCore/StepRisk.swift:166
- [code-reviewer] **nitpick (non-blocking):** The new row "a click on the button Reply runs" at `:607` is a copy of the row at `:739`, the same label with the same expected result. The second copy guards nothing new. The row is in the locked test `theFirstMatchingRuleDecidesEachStep`, so this note cannot block. Found by agy, and I confirmed it. file: Tests/WieldCoreTests/StepRiskTests.swift:607
- [code-reviewer] **suggestion (non-blocking):** The body of draft PR #42 now contradicts the code. Its line 44 says native buttons labeled "Sign out, Log off, Disconnect, Restore, Wipe, Destroy, Purge, Terminate, Roll back, Deactivate account, Forward, Reply, Deploy, Promote, or Grant access ... run with no ask". After `187d959`, every one of those labels except Reply asks (probe and `StepRiskTests.swift:547`, `:584-603`). The PR body is not a file in the range. file: CHANGELOG.md:116
- [ux-reviewer] Could Improve: 

## Reports

### code-reviewer

**Verdict: 💬 COMMENT**

### Summary

I reviewed `0c2d254a..187d959` at deep depth. I read commit `187d959` most closely because it is the only commit since round 15. To see what it changes for each label, I compiled copies of the matcher at `187d959` and at `11cfd67` and ran about 80 labels through both. The commit only adds list entries. No label that asked before now runs, Sign out now asks, and `make test` passes. I found no blocking issue. Some ask cards now give the wrong reason, some phrasings still run with no ask, and the PR body is out of date. The `make verify-app` and `make e2e` results are still pending.

### Findings

**suggestion (non-blocking):** New whole-word entries in earlier outcome groups now change the reason on labels that asked correctly before. The matcher returns the first group that matches any word in the label (`StepRisk.swift:484-490`). This commit puts `tweet`, `deploy`, `forward`, and `promote` in group 1 and `restore` in group 2, so they now come before the label's real verb. Checked with both matcher copies:
file: Sources/WieldCore/StepRisk.swift:206

- "Delete tweet": was "can delete something", now "can send or submit something". Found by codex, and I confirmed it.
- "Delete deploy key": was "delete something", now "send or submit something". Found by codex, and I confirmed it.
- "Forward Delete": was "delete something", now "send or submit something". Found by agy, and I confirmed it.
- "Promote to public": was "change who can see or use something", now "send or submit something". Found by agy, and I confirmed it.
- "Restore purchases": was "buy or pay", now "delete something".

The new words also give reasons that do not fit these labels: "Undeploy" and the browser or media buttons "Forward", "Fast forward", and "Bring Forward" give "send or submit something". "Restore tab" and "Restore window" give "delete something". Every one of these labels still asks, so no step runs without Approve. But the card misstates what Approve allows on a delete step.

Class: a reason taken from an earlier group than the label's real verb. All instances in the range are listed above.

**suggestion (non-blocking):** Multi-word entries match only when the words are next to each other. Common phrasings of the newly approved labels still run with no ask. Probe results: "Close my account" runs, "Make this repository private" runs, and "Log me off" runs. "Sign me out" asks, but with the reason "can decide or sign something for you". `Entry.matches` compares `parts` against adjacent label words only (`StepRisk.swift:186-195`). "Close my account" ends an account and gets no ask when nothing else raises one. Found by agy, and I confirmed it.
file: Sources/WieldCore/StepRisk.swift:221

Class: phrase entries that miss labels with a word inserted in the middle. Instances: `make private` (`:221`), `close account` (`:227`), `log off` (`:226`), and `sign out` (`:226`, wrong reason).

**nitpick (non-blocking):** `.prefix` applies a prefix match to every word of a phrase, and the new single-word prefix entries match status and tab labels. Both cause extra asks, which is the safe direction. Probe results: "Signed out", "Signing out", "Log offline", "Show log offset", "Close accounts", "Make privately", "Roll backup", "Rollbacks", "Terminated", "Restored", and "Deactivated users" all ask. The commit message says that words which also name a tab match as whole words only. That is true for `deploy`, `tweet`, `grant`, and `disconnect`, but not for `rollback`, `terminate`, `restore`, or `deactivate`. This is the same class that round 15 reported for `log out`. Found by agy for part of the list. I confirmed every label listed.
file: Sources/WieldCore/StepRisk.swift:210

**nitpick (non-blocking):** The `Entry` doc comment says `unlessNext` names words that "make it a harmless label". `"out"` stays in `.word("sign", unlessNext: ["in", "into", "out"])` at `:217`. Now that word only passes "Sign out" to the later group "change your Mac or an account" at `:226`, so "Sign out" is no longer a harmless label. Found by agy, and I confirmed it.
file: Sources/WieldCore/StepRisk.swift:166

**nitpick (non-blocking):** The new row "a click on the button Reply runs" at `:607` is a copy of the row at `:739`, the same label with the same expected result. The second copy guards nothing new. The row is in the locked test `theFirstMatchingRuleDecidesEachStep`, so this note cannot block. Found by agy, and I confirmed it.
file: Tests/WieldCoreTests/StepRiskTests.swift:607

**suggestion (non-blocking):** The body of draft PR #42 now contradicts the code. Its line 44 says native buttons labeled "Sign out, Log off, Disconnect, Restore, Wipe, Destroy, Purge, Terminate, Roll back, Deactivate account, Forward, Reply, Deploy, Promote, or Grant access ... run with no ask". After `187d959`, every one of those labels except Reply asks (probe and `StepRiskTests.swift:547`, `:584-603`). The PR body is not a file in the range.
file: CHANGELOG.md:116

### Checks

- `make test`: passed, 184 tests in 30 suites, exit 0.
- Done criterion "this slice and all prior acceptance tests pass" (`8-plan.md`): met for the unit tests.
- Done criteria `make verify-app` and `make e2e` for this HEAD: pending. They are still running on a GitHub Mac, per the dispatch. This is not a finding.
- Locked test `StepRiskTests.theFirstMatchingRuleDecidesEachStep` (`8-plan.md:37`): `187d959` changes the Sign out row from run to ask (`:547`). The owner approved that change on 2026-12-16, per the dispatch. The commit also adds 26 rows. Each new entry has one ask row, and near misses have run rows ("Deployments", "Tweets", "Grants", "Terminal"). Reply and Apply have run rows, which matches the owner's decision to leave them out.
- `CHANGELOG.md:116-124` matches the code for every new entry. "Sign in does not ask" is correct.
- I compared the matcher at `11cfd67` and `187d959` on about 80 labels. No label that asked at `11cfd67` runs at `187d959`. Reason changes are listed in the first finding.
- Fixture and verifier labels: no label in `Sources/WieldFixture`, `Tests/EndToEnd`, or `scripts/verify` matches a new entry (grep). The new entries change no existing verify scenario.
- Tree check after the cross-model pass: `git status` shows only `?? docs/`, which was there at the start. No mutation.
- Coverage: read 4 of 48 changed files (CHANGELOG.md, Sources/WieldCore/StepRisk.swift lines 150-240 and 430-494, Tests/WieldCoreTests/StepRiskTests.swift diff and lines 497-609 and 729-742, scripts/verify/app.py lines 1395-1445); not read: .claude/skills/driving-the-app/SKILL.md, AGENTS.md, README.md, Sources/Wield/Act/InputPoster.swift, Sources/Wield/Act/InputWatcher.swift, Sources/Wield/AppDelegate.swift, Sources/Wield/Capture/ElementReader.swift, Sources/Wield/Capture/Screenshotter.swift, Sources/Wield/Panel/ChatPanel.swift, Sources/Wield/Panel/ChatView.swift, Sources/Wield/Panel/ChatViewModel.swift, Sources/Wield/Permissions.swift, Sources/Wield/PointMode/HotKey.swift, Sources/Wield/PointMode/OverlayWindow.swift, Sources/Wield/PointMode/PointModeController.swift, Sources/Wield/Settings/SettingsView.swift, Sources/WieldCore/Actions.swift, Sources/WieldCore/ChildText.swift, Sources/WieldCore/Connections/CommandConnection.swift, Sources/WieldCore/Connections/ConnectionConfig.swift, Sources/WieldCore/Connections/OpenAICompatibleConnection.swift, Sources/WieldCore/Models.swift, Sources/WieldCore/OwnWindows.swift, Sources/WieldCore/PromptComposer.swift, Sources/WieldCore/Reread.swift, Sources/WieldCore/ScreenPicture.swift, Sources/WieldCore/TargetPlace.swift, Sources/WieldCore/TaskLoop.swift, Sources/WieldCore/TextFlattening.swift, Sources/WieldE2E/main.swift, Sources/WieldFixture/main.swift, Tests/EndToEnd/act.html, Tests/EndToEnd/fixture.html, Tests/WieldCoreTests/ActionTests.swift, Tests/WieldCoreTests/ChildTextTests.swift, Tests/WieldCoreTests/CommandConnectionTests.swift, Tests/WieldCoreTests/FieldSnapshotTests.swift, Tests/WieldCoreTests/OpenAIConnectionTests.swift, Tests/WieldCoreTests/PromptAndTextTests.swift, Tests/WieldCoreTests/RereadTests.swift, Tests/WieldCoreTests/TargetPlaceTests.swift, Tests/WieldCoreTests/TaskLoopTests.swift, scripts/verify/harness.py, scripts/verify/stub-model.py (each: reviewed in rounds 1 to 15, unchanged by 187d959); outside the range: docs/plans/2026-12-14-act-anywhere-loop/1-task.md, docs/plans/2026-12-14-act-anywhere-loop/8-plan.md.

### Refuted by verification

Not run: no Blocking-tier findings.

### Cross-model disposition

Round 16. The prompt held only the commit `187d959` diff and `StepRisk.swift` lines 160-232 and 450-494. It named the 47 other files as dropped because earlier rounds reviewed them.

#### codex

- Adopted: "Delete tweet" and "Delete deploy key" changed from a delete reason to a send reason. Confirmed by probe at `StepRisk.swift:206`. Folded into the first finding, suggestion (non-blocking).
- Refuted: none.
- Unverifiable: none.

#### agy

- Adopted: phrase entries miss labels with an inserted word ("Close my account", "Make this repository private", "Log me off"). Confirmed by probe at `StepRisk.swift:186-195`, `:221`, `:226-227`. Second finding, suggestion (non-blocking).
- Adopted: phrase-prefix and single-word-prefix over-asks ("Signed out", "Log offset", "Rollbacks", "Terminated", "Restored", "Deactivated users"). Confirmed by probe. Third finding, nitpick (non-blocking).
- Adopted: "Forward Delete" and "Promote to public" changed reason, plus the "Forward" and "Restore" reasons that do not fit. Confirmed by probe against both matcher copies. Folded into the first finding.
- Adopted: the `unlessNext` doc comment is stale for `"out"`. Confirmed at `StepRisk.swift:166-167` and `:217`. Fourth finding, nitpick.
- Adopted: duplicate Reply row. Confirmed at `StepRiskTests.swift:607` and `:739`. Fifth finding, nitpick.
- Refuted: the commit needs its own `scripts/verify` check under `AGENTS.md:149-150`. The word-list ask already has a verify check: `act_click_loop` case b asks before a click on Send (PR #42 body line 28). `187d959` adds list data, not new behavior. The owner-boundary test for list data is `StepRiskTests`.
- Refuted in part: missing run rows for "Promotions", "Forwarding", and "Disconnected", and no `afterPrefix` row for "Retweet". The near-miss class already has rows ("Deployments", "Tweets", "Grants"), and the `afterPrefix` path has a row ("Redeploy", `StepRiskTests.swift:598`). More rows would repeat proof that already exists.
- Unverifiable: none.

### technical-writer

Not run in round 16. The only change since round 14 is commit 11cfd67 (ask words, tests, changelog).

### ux-reviewer

Not run in round 16. The only change since round 14 is commit 11cfd67 (ask words, tests, changelog).

#### Broken
- None. Not run.

#### Could Improve

### Summary
Not run.

### verifier

Not run in round 16. The only change since round 14 is commit 11cfd67 (ask words, tests, changelog).
