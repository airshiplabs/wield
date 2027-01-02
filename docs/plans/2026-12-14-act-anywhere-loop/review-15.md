---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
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

- [code-reviewer] **suggestion (non-blocking):** Labels that end a session, other than "Log out", still run with no ask. file: Sources/WieldCore/StepRisk.swift:212
- [code-reviewer] **nitpick (non-blocking):** Some new entries ask before labels that send, delete, and end nothing. file: Sources/WieldCore/StepRisk.swift:194
- [code-reviewer] **nitpick (non-blocking):** A visible thin separator inside a listed word stops the match. file: Sources/WieldCore/StepRisk.swift:474
- [code-reviewer] **nitpick (non-blocking):** `StepRisk.words` is public and nothing reads it. file: Sources/WieldCore/StepRisk.swift:225
- [code-reviewer] **suggestion (non-blocking):** The draft PR body now says the opposite of the code for the new labels. file: airshiplabs/wield#42 body:44
- [ux-reviewer] Could Improve: 

## Reports

### code-reviewer

**Verdict: 💬 COMMENT**

### Summary

I reviewed the range `0c2d254a..11cfd67` at deep depth. I read commit `11cfd67` most closely, because it is the only commit since round 14. To see what it changes for each label, I compiled a scratch copy of the matcher in `StepRisk.swift` lines 171-222 and 468-485 and ran it on about 60 labels. The commit only adds list entries. As a result, no label that asked before now runs. `make test` passes. The new entries leave labels that end a session the same way as "Log out" running with no ask, and they also ask before some labels that do nothing risky. Neither gap is blocking. The one blocking-size fix would change a locked acceptance row.

### Findings

**suggestion (non-blocking):** Labels that end a session, other than "Log out", still run with no ask.
file: Sources/WieldCore/StepRisk.swift:212

- `11cfd67` asks before "Log out" and "Logout" because they can end a session (`StepRisk.swift:220`).
- "Sign out", "Signout", "Log off", and "Logoff" do the same and still run (matcher probe).
- "Sign out" runs because of `.word("sign", unlessNext: ["in", "into", "out"])`. That exemption came from `42ed9b2`, where "out" meant "signs nothing". Ending a session was not yet a judged outcome then.
- `CHANGELOG.md:116-121` now says that Log out asks and Sign out does not.
- This is non-blocking because the Sign out fix changes the locked row at `Tests/WieldCoreTests/StepRiskTests.swift:547` in `theFirstMatchingRuleDecidesEachStep`. "Signout", "Log off", and "Logoff" can be fixed without touching a locked row.
- Class: labels that end a session. Instances: Sign out, Signout, Log off, Logoff.
- agy found the same gap.

**nitpick (non-blocking):** Some new entries ask before labels that send, delete, and end nothing.
file: Sources/WieldCore/StepRisk.swift:194

- `Entry.matches` matches each word of a phrase as a prefix.
- So `.prefix("log out")` asks before "View log output", "Show log output", "Logo outline", and "Logged out", with the reason "can change your Mac or an account".
- `.prefix("upload")` asks before an "Uploads" tab. The commit made "report" a whole word so that a "Reports" tab runs.
- `.prefix("reset")` asks before "Reset zoom" and "Reset filters", and the card says they "can delete something".
- Class: list entries that match labels with no risky effect. Other instances in the range: "Checkbox outline" (`check out`, read as "buy or pay"), "Shutter download" (`shut down`), "Postal code", "Payload", "Republic".
- Extra asks are the safe direction, so the cost is only more Approve clicks.

**nitpick (non-blocking):** A visible thin separator inside a listed word stops the match.
file: Sources/WieldCore/StepRisk.swift:474

- `outcome(of:)` drops only format characters and nonspacing marks, then splits on anything that is not a letter or digit.
- "S" + U+200A (hair space) + "end", and "Up" + U+2800 (Braille blank) + "load", both run on a native target (matcher probe).
- `CHANGELOG.md:125-127` and the doc comment at `StepRisk.swift:199-201` name only the zero-width space, so their claim holds as written.
- This is non-blocking: whoever can put these characters in a label can also choose what the control does.
- agy found this, and I confirmed it with the probe.

**nitpick (non-blocking):** `StepRisk.words` is public and nothing reads it.
file: Sources/WieldCore/StepRisk.swift:225

- `grep` finds no reader in `Sources`, `Tests`, or `scripts`.
- `git log -S'StepRisk.words'` over the range finds no commit that ever named it outside its own definition.
- Plan slice 1 step 11 asked for the list, but no caller came after it. agy found this too.

**suggestion (non-blocking):** The draft PR body now says the opposite of the code for the new labels.
file: airshiplabs/wield#42 body:44

- That line says a native button labeled Upload, Overwrite, Reset, Revert, Report, or Log out runs with no ask.
- After `11cfd67`, each of those asks.

### Checks

- Every slice's acceptance tests pass: unit part met. `make test` exited 0 with "Test run with 184 tests in 30 suites passed". The `scripts/verify` part is pending (see below).
- No regressions in existing tests: met for unit tests (`make test` exit 0).
- `make test` passes: met. `make verify-app` and `make e2e` for this HEAD: pending. The dispatch says both are still running on a GitHub Mac.
- `AGENTS.md`, `README.md`, `SettingsView.swift`, `CHANGELOG.md`, and `SKILL.md` agree with the behavior: met for `11cfd67`.
  - `CHANGELOG.md:116-118` names the new labels.
  - `README.md:76` points to `StepRisk` for the full list.
  - The Sign out and Log out difference matches the code. It is recorded in the first finding.
- No hook code outside `#if WIELD_TEST_HOOKS`, and no new `NSApp.activate` call: met. The only added match in the range diff is a doc comment.
- The new test rows in `11cfd67` pass the testing rules.
  - Each `labelAsk` row fails if its entry is removed.
  - The "Reports" row guards the whole-word rule.
  - The "Log in" row guards against a bare "log" prefix.
- Locked tests: `11cfd67` adds rows to the locked acceptance test `theFirstMatchingRuleDecidesEachStep` (`StepRiskTests.swift:577-585`). The owner asked for the commit, and the rows only add guards. No row was weakened or removed.
- No fixture label is affected. `grep` of `Sources/WieldFixture/main.swift`, `Tests/EndToEnd/*.html`, `Sources/WieldE2E/main.swift`, and `scripts/verify/*.py` finds no control labeled with a new entry, so no verify scenario gains an ask.
- Signatures: every commit in the range shows `%G?` = `G`.
- Tree after the cross-model pass: `git status --porcelain --untracked-files=all -- . ':(exclude)docs/plans/'` printed nothing. HEAD is still `11cfd6743e5aa0df94acbf043b0cb535a0bc7eaf`.
- Owner decisions dated 2026-12-15 (per-page ask, screenshots stay on the pointed app): `11cfd67` touches neither.

Coverage: read 9 of 48 changed files; not read: .claude/skills/driving-the-app/SKILL.md (unchanged since round 14), Sources/Wield/Act/InputPoster.swift (unchanged since round 14), Sources/Wield/Act/InputWatcher.swift (unchanged since round 14), Sources/Wield/AppDelegate.swift (unchanged since round 14), Sources/Wield/Capture/Screenshotter.swift (unchanged since round 14), Sources/Wield/Panel/ChatPanel.swift (unchanged since round 14), Sources/Wield/Panel/ChatView.swift (unchanged since round 14), Sources/Wield/Panel/ChatViewModel.swift (unchanged since round 14), Sources/Wield/Permissions.swift (unchanged since round 14), Sources/Wield/PointMode/HotKey.swift (unchanged since round 14), Sources/Wield/PointMode/OverlayWindow.swift (unchanged since round 14), Sources/Wield/PointMode/PointModeController.swift (unchanged since round 14), Sources/Wield/Settings/SettingsView.swift (unchanged since round 14), Sources/WieldCore/Actions.swift (unchanged since round 14), Sources/WieldCore/Connections/CommandConnection.swift (unchanged since round 14), Sources/WieldCore/Connections/ConnectionConfig.swift (unchanged since round 14), Sources/WieldCore/Connections/OpenAICompatibleConnection.swift (unchanged since round 14), Sources/WieldCore/Models.swift (unchanged since round 14), Sources/WieldCore/OwnWindows.swift (unchanged since round 14), Sources/WieldCore/PromptComposer.swift (unchanged since round 14), Sources/WieldCore/Reread.swift (unchanged since round 14), Sources/WieldCore/ScreenPicture.swift (unchanged since round 14), Sources/WieldCore/TargetPlace.swift (unchanged since round 14), Sources/WieldCore/TextFlattening.swift (unchanged since round 14), Sources/WieldE2E/main.swift (grep only, unchanged since round 14), Sources/WieldFixture/main.swift (grep only, unchanged since round 14), Tests/EndToEnd/act.html (grep only, unchanged since round 14), Tests/EndToEnd/fixture.html (grep only, unchanged since round 14), Tests/WieldCoreTests/ActionTests.swift (unchanged since round 14), Tests/WieldCoreTests/ChildTextTests.swift (unchanged since round 14), Tests/WieldCoreTests/CommandConnectionTests.swift (unchanged since round 14), Tests/WieldCoreTests/FieldSnapshotTests.swift (unchanged since round 14), Tests/WieldCoreTests/OpenAIConnectionTests.swift (unchanged since round 14), Tests/WieldCoreTests/PromptAndTextTests.swift (unchanged since round 14), Tests/WieldCoreTests/RereadTests.swift (unchanged since round 14), Tests/WieldCoreTests/TargetPlaceTests.swift (unchanged since round 14), Tests/WieldCoreTests/TaskLoopTests.swift (unchanged since round 14), scripts/verify/harness.py (grep only, unchanged since round 14), scripts/verify/stub-model.py (grep only, unchanged since round 14); outside the range: none.

The 9 files read: `Sources/WieldCore/StepRisk.swift` (all), and parts of `Tests/WieldCoreTests/StepRiskTests.swift`, `CHANGELOG.md`, `README.md`, `AGENTS.md`, `Sources/WieldCore/TaskLoop.swift`, `Sources/WieldCore/ChildText.swift`, `Sources/Wield/Capture/ElementReader.swift`, and `scripts/verify/app.py`. Only 3 files changed after `6b512ae`: `CHANGELOG.md`, `StepRisk.swift`, and `StepRiskTests.swift`.

### Refuted by verification

Not run: no Blocking findings.

### Cross-model disposition

Both vendors got a capped prompt.
- codex (130,078 bytes): commit `11cfd67` plus the branch diffs of `StepRisk.swift`, `TaskLoop.swift`, `TargetPlace.swift`, and `StepRiskTests.swift`.
- agy (34,346 bytes): commit `11cfd67` plus the branch diff of `StepRisk.swift`.

Each prompt named the dropped files. The tree check after the pass found no change.

#### codex

- No findings from `codex`.

#### agy

Adopted:
- Sign out, Signout, and the other session-ending labels still run while Log out asks. Adopted as the first finding, suggestion (non-blocking), checked at `StepRisk.swift:212` and `StepRiskTests.swift:547`. It matches my own finding.
- Multi-word prefix entries match unrelated word pairs, and "upload" is a prefix while "report" is a whole word. Adopted inside the second finding as a nitpick, checked with the matcher probe.
- Space-like separators that are not format characters split a listed word. Adopted as a nitpick, checked at `StepRisk.swift:471-474` and with the probe.
- `StepRisk.words` has no reader. Adopted as a nitpick, checked at `StepRisk.swift:225` with `grep`.

Refuted:
- A `type` or `replace` into a password field gets an ask and a field grant before the write is refused. Dropped as a defect: `ElementReader.swift:1586` (`isEditable` needs `isNotSecure`) and `ElementReader.swift:1628` refuse the write every time, so no text reaches the field.
- "Position" matches the "post" entry. Refuted by the probe: "position" does not start with "post". The other example labels in that claim do match, and they are in the second finding.

Unverifiable:
- `approvable` accepts `data:`, `javascript:`, and `blob:` frame addresses (`StepRisk.swift:379-382`). Whether macOS Accessibility (AX) reports such addresses for frames needs a printed AX tree.
- The label list takes text only from a control's first child (`ChildText.swift:21-32`), so a label split over sibling elements is read in part. Whether real buttons leave their title and description blank needs a printed AX tree.
- The prompt does not tell the model to mark steps that end a session (`PromptComposer.swift:21-22`). I did not read that file this round, and a model mark can only add an ask.

Skips: none.

### technical-writer

Not run in round 15. The only change since round 14 is commit 11cfd67 (ask words, tests, changelog).

### ux-reviewer

Not run in round 15. The only change since round 14 is commit 11cfd67 (ask words, tests, changelog).

#### Broken
- None. Not run.

#### Could Improve

### Summary
Not run.

### verifier

Not run in round 15. The only change since round 14 is commit 11cfd67 (ask words, tests, changelog).
