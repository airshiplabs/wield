---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: PASS
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..89fef0e15a5404061bd5ad36571ebbff2cd13cc3

## Depth

depth=deep
base_depth=deep
lines=12644
files=48
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

None.

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** The comment says "A word as written wins over one read after a prefix". The code holds that only within one label word. `firstOutcome` loops over word positions first and tries the prefix reading at each position, so a "re" or "un" reading of an earlier non-verb now beats a listed verb that comes later. By trace of `Entry.matches` and `outcomes`: - "Republic Bank transfer" says "can change who can see or use something". At 92ec3d6 it said "buy or pay". - "Uncleared payment" says "can delete something". It said "buy or pay". - "Unapproved payment" says "can decide or sign something for you". It said "buy or pay". The control still asks, and the card shows the label. Only the reason is wrong. The row `labelAsk("Repost order", "send or submit something")` at `Tests/WieldCoreTests/StepRiskTests.swift:615` locks in the position-first rule, so a fix must pick one of two options. Option 1: reword the comment to say the as-written word wins at the same word. Option 2: let an as-written word anywhere beat a prefix reading, and change that row. Class: a reason that names a different effect than the label. The other instance in the range is the next finding. Found via agy and checked by my own trace. file: Sources/WieldCore/StepRisk.swift:488
- [code-reviewer] **suggestion (non-blocking):** `pointerAsk` calls `outcome(of:)` on each label source in turn and returns at the first source that matches anything. A Yes or OK match counts as a match. Take a control whose earlier source holds only an agreeing word ("OK") and whose later source holds a stronger word ("Delete account"). Its ask says `The button "OK" can confirm something.` The comment at `StepRisk.swift:230-231` and the commit message describe the agreeing-word rule only within one label. The code obeys that rule, so this is not a contract break. Still, the rule does not reach across sources, and no test covers a control with more than one source. This behavior predates a0fa5dc (the per-source loop came in 3628193). The source order is value, title, description, then child text (`Sources/Wield/Capture/ElementReader.swift:1299-1303`). Found via agy and checked by me at `StepRisk.swift:462-464`. file: Sources/WieldCore/StepRisk.swift:462
- [code-reviewer] **suggestion (non-blocking):** `savedPrompt()` is documented as "once it is whole", but `"</conversation>"` is not the end of the file. `PromptComposer.transcript` writes `"\n\nReply to the last user message."` after it (`Sources/WieldCore/PromptComposer.swift:252-253`). The two checks read only `<pointed_content>` and the `User:` line, which come before the close tag, so their results are correct. On a timeout the helper returns `"none"` even when a partial file exists. At 92ec3d6 the first send check printed the partial text, which helped find the cause of a failure. Two fixes are possible. The command at `Sources/WieldE2E/main.swift:309` could write to a `.part` file and `mv` it into place, as `scripts/verify/stub-command.sh:18-23` does. That removes the tag poll and its link to `PromptComposer`'s format. Or the helper could return the partial bytes on timeout. Found via agy and checked by me. file: Sources/WieldE2E/main.swift:56
- [code-reviewer] **nitpick (non-blocking):** `StepRisk.words` is public and has no reader in `Sources`, `Tests`, or `scripts`. a0fa5dc keeps it in sync by adding `confirmations`. The file is new on this branch, so this unused list belongs to the branch. file: Sources/WieldCore/StepRisk.swift:237
- [ux-reviewer] Could Improve: 

## Reports

### code-reviewer

**Verdict: 💬 COMMENT**

### Summary

I reviewed 0c2d254..89fef0e. I read most closely the round-17 delta, `git diff 489b5b4 89fef0e` (a0fa5dc and 89fef0e). a0fa5dc fixes the round-17 blocking finding. The ask now names the outcome of the first listed word in the label. Words that only agree, such as Yes and OK, decide only when no other listed word is in the label. It changes no label from asking to not asking: the old and new code search the same entries, word positions, and prefix readings. Only the reason text changes. 89fef0e closes the round-17 nitpick on `act_web_scroll_bar` and waits for a whole saved prompt in the end-to-end driver. All findings are non-blocking.

### Findings

**suggestion (non-blocking):** The comment says "A word as written wins over one read after a prefix". The code holds that only within one label word. `firstOutcome` loops over word positions first and tries the prefix reading at each position, so a "re" or "un" reading of an earlier non-verb now beats a listed verb that comes later. By trace of `Entry.matches` and `outcomes`:
- "Republic Bank transfer" says "can change who can see or use something". At 92ec3d6 it said "buy or pay".
- "Uncleared payment" says "can delete something". It said "buy or pay".
- "Unapproved payment" says "can decide or sign something for you". It said "buy or pay".

The control still asks, and the card shows the label. Only the reason is wrong. The row `labelAsk("Repost order", "send or submit something")` at `Tests/WieldCoreTests/StepRiskTests.swift:615` locks in the position-first rule, so a fix must pick one of two options. Option 1: reword the comment to say the as-written word wins at the same word. Option 2: let an as-written word anywhere beat a prefix reading, and change that row. Class: a reason that names a different effect than the label. The other instance in the range is the next finding. Found via agy and checked by my own trace.
file: Sources/WieldCore/StepRisk.swift:488

**suggestion (non-blocking):** `pointerAsk` calls `outcome(of:)` on each label source in turn and returns at the first source that matches anything. A Yes or OK match counts as a match. Take a control whose earlier source holds only an agreeing word ("OK") and whose later source holds a stronger word ("Delete account"). Its ask says `The button "OK" can confirm something.` The comment at `StepRisk.swift:230-231` and the commit message describe the agreeing-word rule only within one label. The code obeys that rule, so this is not a contract break. Still, the rule does not reach across sources, and no test covers a control with more than one source. This behavior predates a0fa5dc (the per-source loop came in 3628193). The source order is value, title, description, then child text (`Sources/Wield/Capture/ElementReader.swift:1299-1303`). Found via agy and checked by me at `StepRisk.swift:462-464`.
file: Sources/WieldCore/StepRisk.swift:462

**suggestion (non-blocking):** `savedPrompt()` is documented as "once it is whole", but `"</conversation>"` is not the end of the file. `PromptComposer.transcript` writes `"\n\nReply to the last user message."` after it (`Sources/WieldCore/PromptComposer.swift:252-253`). The two checks read only `<pointed_content>` and the `User:` line, which come before the close tag, so their results are correct. On a timeout the helper returns `"none"` even when a partial file exists. At 92ec3d6 the first send check printed the partial text, which helped find the cause of a failure. Two fixes are possible. The command at `Sources/WieldE2E/main.swift:309` could write to a `.part` file and `mv` it into place, as `scripts/verify/stub-command.sh:18-23` does. That removes the tag poll and its link to `PromptComposer`'s format. Or the helper could return the partial bytes on timeout. Found via agy and checked by me.
file: Sources/WieldE2E/main.swift:56

**nitpick (non-blocking):** `StepRisk.words` is public and has no reader in `Sources`, `Tests`, or `scripts`. a0fa5dc keeps it in sync by adding `confirmations`. The file is new on this branch, so this unused list belongs to the branch.
file: Sources/WieldCore/StepRisk.swift:237

### Checks

- `make test`: passed. Swift Testing ran 184 tests in 30 suites with 0 failures, and XCTest ran 0 tests.
- Done criterion "All acceptance tests for every slice pass": unit level met by `make test`. The `make verify-app` level is pending on the GitHub Mac, per the dispatch.
- Done criterion "No regressions in existing tests": met at unit level. The removed row "a click on the button Reply runs" in a0fa5dc duplicated `StepRiskTests.swift:753`, which is still there, so no coverage was lost and no removal record is needed.
- Done criterion "`make test` and `make verify-app` pass, `make e2e` passes": `make test` met. `make verify-app` and `make e2e` for 89fef0e are pending on the GitHub Mac, per the dispatch. I did not run them (host limits). The hand runs on `Tests/EndToEnd/act.html` are not verified by me.
- Done criterion "docs agree with the behavior": met for the delta. No doc names how the reason is chosen. `README.md:345` and `CHANGELOG.md:127` (re and un) still match the code.
- Done criterion "no hook outside `#if WIELD_TEST_HOOKS`, no new `NSApp.activate`": the delta touches no app source. The one added `NSApp.activate` in the range is in `Sources/WieldFixture/main.swift:420`, the fixture app, not Wield.
- Round-17 blocking finding: resolved. "Delete post", "Revert merge", "Revoke share", "Upload payment receipt", "Report call", "Upload and confirm", and "Restore purchases" now give the verb's reason, and each has a row at `StepRiskTests.swift:604-618`. Eleven of the new rows give a different reason at 92ec3d6. "Yes, delete it", "Confirm purchase", and "Upload and confirm" pass at 92ec3d6 too. They guard the agreeing-word split.
- Round-17 nitpick on `act_web_scroll_bar`: resolved. `scripts/verify/app.py:2516` now picks Stop by `PAGE_ASK in waiting(state)`, and `click_drawn` waits up to 3 s for the button to be drawn.
- Owner decision 2026-12-16 (added labels, Sign out included, Reply and Apply left out): met. `.prefix("sign out")` is in the account group. Reply and Apply still have rows that expect a run with no ask (`StepRiskTests.swift:622`, `:753`).
- Locked tests: the 8-plan.md acceptance list. The delta adds rows to the label table and removes only the duplicate Reply row. No locked test assertion changed.
- Coverage: read 6 of 48 changed files; not read: .claude/skills/driving-the-app/SKILL.md (unchanged since round 17), AGENTS.md (unchanged since round 17), CHANGELOG.md (unchanged since round 17), README.md (unchanged since round 17), Sources/Wield/Act/InputPoster.swift (unchanged since round 17), Sources/Wield/Act/InputWatcher.swift (unchanged since round 17), Sources/Wield/AppDelegate.swift (unchanged since round 17), Sources/Wield/Capture/Screenshotter.swift (unchanged since round 17), Sources/Wield/Panel/ChatPanel.swift (unchanged since round 17), Sources/Wield/Panel/ChatView.swift (unchanged since round 17), Sources/Wield/Panel/ChatViewModel.swift (unchanged since round 17), Sources/Wield/Permissions.swift (unchanged since round 17), Sources/Wield/PointMode/HotKey.swift (unchanged since round 17), Sources/Wield/PointMode/OverlayWindow.swift (unchanged since round 17), Sources/Wield/PointMode/PointModeController.swift (unchanged since round 17), Sources/Wield/Settings/SettingsView.swift (unchanged since round 17), Sources/WieldCore/Actions.swift (unchanged since round 17), Sources/WieldCore/ChildText.swift (unchanged since round 17), Sources/WieldCore/Connections/CommandConnection.swift (unchanged since round 17), Sources/WieldCore/Connections/ConnectionConfig.swift (unchanged since round 17), Sources/WieldCore/Connections/OpenAICompatibleConnection.swift (unchanged since round 17), Sources/WieldCore/Models.swift (unchanged since round 17), Sources/WieldCore/OwnWindows.swift (unchanged since round 17), Sources/WieldCore/Reread.swift (unchanged since round 17), Sources/WieldCore/ScreenPicture.swift (unchanged since round 17), Sources/WieldCore/TargetPlace.swift (unchanged since round 17), Sources/WieldCore/TaskLoop.swift (unchanged since round 17), Sources/WieldCore/TextFlattening.swift (unchanged since round 17), Sources/WieldFixture/main.swift (unchanged since round 17), Tests/EndToEnd/act.html (unchanged since round 17), Tests/EndToEnd/fixture.html (unchanged since round 17), Tests/WieldCoreTests/ActionTests.swift (unchanged since round 17), Tests/WieldCoreTests/ChildTextTests.swift (unchanged since round 17), Tests/WieldCoreTests/CommandConnectionTests.swift (unchanged since round 17), Tests/WieldCoreTests/FieldSnapshotTests.swift (unchanged since round 17), Tests/WieldCoreTests/OpenAIConnectionTests.swift (unchanged since round 17), Tests/WieldCoreTests/PromptAndTextTests.swift (unchanged since round 17), Tests/WieldCoreTests/RereadTests.swift (unchanged since round 17), Tests/WieldCoreTests/TargetPlaceTests.swift (unchanged since round 17), Tests/WieldCoreTests/TaskLoopTests.swift (unchanged since round 17), scripts/verify/harness.py (unchanged since round 17), scripts/verify/stub-model.py (unchanged since round 17); outside the range: scripts/verify/stub-command.sh, docs/plans/2026-12-14-act-anywhere-loop/1-task.md, docs/plans/2026-12-14-act-anywhere-loop/8-plan.md, docs/plans/2026-12-14-act-anywhere-loop/review-17.md.
- The 6 files read, in part: Sources/WieldCore/StepRisk.swift (lines 150-300 and 420-501), Tests/WieldCoreTests/StepRiskTests.swift (the label rows), Sources/WieldE2E/main.swift (lines 20-60, 300-315, 455-520), scripts/verify/app.py (lines 800-830, 960-980, 2440-2530, 2720-2745), Sources/WieldCore/PromptComposer.swift (lines 225-270), Sources/Wield/Capture/ElementReader.swift (lines 1296-1324).
- Tree check after the cross-model pass: `git status --porcelain --untracked-files=all` and the SHA-1 list of `docs/` match the snapshot taken before the pass. HEAD is still 89fef0e. No vendor mutation.

### Refuted by verification

Not run: no Blocking-tier findings.

### Cross-model disposition

Round 18. Prompt: the template plus `git diff 92ec3d6 89fef0e` (4 files, 9266 bytes). The prompt named the other 44 range files as dropped, because earlier rounds reviewed them.

#### codex

- No findings from `codex`.

#### agy

- Adopted, suggestion (non-blocking): within one label, a re- or un- reading of an earlier word beats a later as-written verb, so the comment at `StepRisk.swift:488` overclaims. I confirmed it by tracing `Entry.matches` on "Republic Bank transfer", "Uncleared payment", and "Unapproved payment".
- Adopted, suggestion (non-blocking): an agreeing word in an earlier label source decides before a stronger word in a later source. I confirmed this at `StepRisk.swift:462-464` and `ElementReader.swift:1299-1303`. Refuted in part: the claim that this breaks the stated contract. That contract covers words in one label (`StepRisk.swift:230-231`, commit a0fa5dc message).
- Adopted, merged into one suggestion (non-blocking): three claims about `savedPrompt()`. The close tag is not end of file (`PromptComposer.swift:252-253`). A `.part` file plus `mv` is a better wait (`stub-command.sh:18-23`). A timeout returns `"none"` and drops the partial bytes (`main.swift:60`). Refuted in part: the claim that the checks can read a cut-off prompt. Both checks read text that comes before the close tag (`main.swift:466-473`, `:509-517`).
- Refuted: the claim that `act_web_scroll_bar` can take the Esc path and still report a passing "after Stop" check while hiding a wrong ask. The Esc path at `scripts/verify/app.py:2518-2519` runs only when `PAGE_ASK` is missing. In that case the earlier expect at `app.py:2504-2508` has already failed the scenario.

### technical-writer

Not run in round 18. The only change since round 14 is commit 11cfd67 (ask words, tests, changelog).

### ux-reviewer

Not run in round 18. The only change since round 14 is commit 11cfd67 (ask words, tests, changelog).

#### Broken
- None. Not run.

#### Could Improve

### Summary
Not run.

### verifier

Not run in round 18. The only change since round 14 is commit 11cfd67 (ask words, tests, changelog).
