---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 6fad36a053766481babfde38b976b4c9010fcace..9c7c9af2d95978c1b5c940e539aba7d74c941bf5

## Depth

depth=deep
base_depth=deep
lines=7622
files=41
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** The stale-text check in `replace` compares only the text inside the captured range. When the pointed field was empty, `findEdit` records range `{0,0}` with original `""`. `units(of: current, in: {0,0})` is always empty, so the check passes whatever the field holds now. Example: the field now holds "Alice" and the step is `replace("Bob")`. The field ends up "BobAlice" with no `stale-text` failure and no ask. Inside the loop, Wield can cause this itself. A coordinate `typeAt` (`ElementReader.swift:514-525`) returns no `movedEdit`, so `capture.targets.edit` stays at `{0,0}`. A `replace` on that field in a later turn then inserts instead of replacing. The user typing into the field causes the same result. Class: a range-only staleness check on a whole-value edit. Another instance in the range is `movedEdit` at `ElementReader.swift:1004`, which accepts any `before` value when the original is empty. The skeptic confirmed this for text the user types. It argued Wield's own typing is safe, citing lines 949 and 972, but those are the Accessibility `type` paths. The coordinate `typeAt` path does not update the edit. The empty-field mechanism was also reported via codex. file: Sources/Wield/Capture/ElementReader.swift:1114

### Major

- [ux-reviewer] Broken: `point_and_ask` check 23 failed both times, so it is repeatable and not a timing failure. The check is "the screenshot shows the label: its shape and its yellow background". - Expected: yellow bottom corners. - Run 1: `1028x92 (11.2), bottom corners rgb [65, 143, 248] and [65, 143, 248]`. - Run 2: the same blue values. - The picture the app sent to the model, `build/verify/evidence/20261215T080043Z-9c7c9af-app/requests/001-label.png`, shows Wield's blue hover ring drawn around the label. - The ring comes from `outlineLayer` in `Sources/Wield/PointMode/OverlayWindow.swift`. The overlay should be excluded from the screenshot by `OwnWindows.isPointable` in `Sources/WieldCore/OwnWindows.swift`, and that logic is unchanged. In practice the overlay was captured. - The same check passed on this branch at cd90a26 in two runs: `20261215T071812Z-cd90a26-app` and `20261215T072127Z-cd90a26-app` both show `[252, 232, 95]`. - It failed at 9c7c9af. An earlier full run at 9c7c9af (`20261215T075350Z-9c7c9af-app`) failed with a blended blue, `[111, 162, 220]`. One 26-check subset at 9c7c9af passed (`20261215T075654Z-9c7c9af-app`). - `git diff cd90a26 HEAD --stat` shows no change to `Screenshotter.swift`. The changes that could affect overlay timing are `OverlayWindow.swift` (accessibility hit test now runs through `DispatchQueue.main.sync`, commit 51f6dc7) and `ElementReader.swift`. The cause is unconfirmed. The check is the regression from the passing runs, so I count it as range-introduced. - Effect on a user: the model's screenshot includes Wield's own outline over the pointed element.
- [ux-reviewer] Broken: `act_own_window` check 276 failed once, in run 2 only: "typing 'Replace this command.' fills the panel" (expected the draft, observed empty). Check 277, "the scenario ran to its end", then failed because the stub model got 65 requests, not 66. Run 1 passed both checks. This looks like a timing failure, not a repeatable one. It is worth a look because it sits in the newest test from commit 562b559.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** An approved `typeAt` whose text holds a Tab (asked as a control character) can move focus out of the checked field partway through. The characters after the Tab land in the next field, which can be a password field. `InputPoster.type` re-checks only whether a Wield window is key, never whether the target field still has focus. This gets around the `secure-field` refusal and the rule that one approval covers one target. Via codex. file: Sources/Wield/Act/InputPoster.swift:47
- [code-reviewer] **suggestion (non-blocking):** The own-window rule in `StepRisk.verdict` never matches in the running app. Capture gives targets `nil` for Wield's pid (`ElementReader.swift:165-169`). `pointRead` returns `.wieldOnTop` (`:605`). `topWindow` skips Wield (`:698`). `keyboardTarget` returns `.wieldHasKeys` (`:743`). The 10 `ownWindowRows` only test a state the reader never produces. The commit body for `9c7c9af` says a replace "now reaches this rule". It does not, because the edit target is nil for Wield's windows. Keep the rule as a backstop if you want, but correct that claim. Via agy. file: Sources/WieldCore/StepRisk.swift:67
- [code-reviewer] **nitpick (non-blocking):** The CHANGELOG says Wield "refuses an edit, typing, or a press" in its own windows. A coordinate `typeAt` there pauses with "Move it, then click Continue" instead (`ElementReader.swift:605`). Line 39 of the CHANGELOG is also longer than the other wrapped lines. Via agy. file: CHANGELOG.md:73
- [code-reviewer] **nitpick (non-blocking):** `lookAgain` replaces `loopTurnWatch` without stopping the old one. A Stop or pause during a look leaves an open "loop-turn" interval. The next `streamReply` then logs one timing that also covers unrelated work. Via agy. file: Sources/Wield/Panel/ChatViewModel.swift:423
- [ux-reviewer] Could Improve: The failure in check 23 depends on whether the screenshot catches the overlay. A fixed delay or an explicit wait for the overlay to hide before capture would remove that dependency. I did not confirm that fix.
- [ux-reviewer] Could Improve: The picture of the label in `requests/001-label.png` is the only direct evidence of the ring. If the ring is meant to appear in what the model sees, the check and the system prompt need to say so.
- [ux-reviewer] Could Improve: The report's `Working tree` row says "1 uncommitted paths". That is `docs/`, which is untracked, and it is harmless.
- [technical-writer] #### [RECOMMENDED] README steps 8 and 9 are out of order - **What changed:** The range added steps 6 to 9 to the README "point and ask" list. Step 9 (pause on user input) sits before step 8 (type at the cursor). - **Current docs:** `README.md:76` (step 9) comes before `README.md:82` (step 8). - **What's needed:** Put the steps in numeric order. Step 9's pause rules apply to every step type, so it fits after the typing step. The out-of-order list breaks `Preserve order` for a reader who follows the steps. - **Suggested location:** `README.md:76-86`
- [technical-writer] #### [RECOMMENDED] CHANGELOG pause bullet is broken - **What changed:** The "Your own pointer or key input outside the panel pauses a task" bullet was edited in more than one pass. - **Current docs:** `CHANGELOG.md`, under `### Added`. The line "Continue looks at the screen and asks again. It is off until the step Wield was taking has ended. Wield never clicks on its own windows..." wraps unevenly. "It is off" has no clear referent, because Continue is never named as the subject. Two unrelated ideas are in one bullet: the pause and the refusal to click Wield's own windows. - **What's needed:** Name Continue as the subject of "off until the step ends". Move the own-windows sentence into the existing "Wield never acts on its own windows" bullet under `### Fixed`. That bullet already says "A click or scroll there still pauses the task". This violates `Remove restatement`: the own-windows rule appears in two bullets. - **Suggested location:** `CHANGELOG.md` under `## [Unreleased]`, `### Added`
- [technical-writer] #### [RECOMMENDED] The AGENTS.md Layout list omits the new code - **What changed:** The range added `Sources/Wield/Act/` (`InputPoster`, `InputWatcher`). It also added `Sources/WieldCore/Actions.swift`, `StepRisk.swift`, and `TaskLoop.swift`. - **Current docs:** `AGENTS.md` `## Layout` lists the other source folders and omits these. `README.md` was updated with `Act/` and with the step parser and risk rules. `AGENTS.md` was not. - **What's needed:** Add one line each for `Act/` and for the step parser, step-risk rules, and task loop in `WieldCore`. - **Suggested location:** `AGENTS.md` `## Layout`
- [technical-writer] #### [RECOMMENDED] The README and AGENTS.md repeat the same two rules - **What changed:** The two new `## Rules` bullets in `AGENTS.md` ("Wield acts without a Run click", "Only what Wield reads itself decides an ask") repeat the README's design notes (`README.md:155` and the next bullet). - **Current docs:** Both files state the same rule in nearly the same words, so the two copies can drift apart. - **What's needed:** Keep the full rule in one file and point to it from the other. This applies `Remove restatement`. - **Suggested location:** `README.md` design notes or `AGENTS.md` `## Rules`

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `6fad36a..9c7c9af`: 44 commits, 41 files. The first 11 commits are PR #31. I judged the range against `1-task.md` and `8-plan.md`. `make test` passes, and the round-5 fixes for turn numbering and own-window refusal look correct. One blocking defect remains. A `replace` on a field that was empty when the user pointed at it still writes after the field has gained text, so new text lands in front of the existing text. A coordinate `typeAt` earlier in the same task is enough to cause this.

### Findings

**issue (blocking):** The stale-text check in `replace` compares only the text inside the captured range. When the pointed field was empty, `findEdit` records range `{0,0}` with original `""`. `units(of: current, in: {0,0})` is always empty, so the check passes whatever the field holds now. Example: the field now holds "Alice" and the step is `replace("Bob")`. The field ends up "BobAlice" with no `stale-text` failure and no ask. Inside the loop, Wield can cause this itself. A coordinate `typeAt` (`ElementReader.swift:514-525`) returns no `movedEdit`, so `capture.targets.edit` stays at `{0,0}`. A `replace` on that field in a later turn then inserts instead of replacing. The user typing into the field causes the same result. Class: a range-only staleness check on a whole-value edit. Another instance in the range is `movedEdit` at `ElementReader.swift:1004`, which accepts any `before` value when the original is empty. The skeptic confirmed this for text the user types. It argued Wield's own typing is safe, citing lines 949 and 972, but those are the Accessibility `type` paths. The coordinate `typeAt` path does not update the edit. The empty-field mechanism was also reported via codex.
file: Sources/Wield/Capture/ElementReader.swift:1114

**suggestion (non-blocking):** An approved `typeAt` whose text holds a Tab (asked as a control character) can move focus out of the checked field partway through. The characters after the Tab land in the next field, which can be a password field. `InputPoster.type` re-checks only whether a Wield window is key, never whether the target field still has focus. This gets around the `secure-field` refusal and the rule that one approval covers one target. Via codex.
file: Sources/Wield/Act/InputPoster.swift:47

**suggestion (non-blocking):** The own-window rule in `StepRisk.verdict` never matches in the running app. Capture gives targets `nil` for Wield's pid (`ElementReader.swift:165-169`). `pointRead` returns `.wieldOnTop` (`:605`). `topWindow` skips Wield (`:698`). `keyboardTarget` returns `.wieldHasKeys` (`:743`). The 10 `ownWindowRows` only test a state the reader never produces. The commit body for `9c7c9af` says a replace "now reaches this rule". It does not, because the edit target is nil for Wield's windows. Keep the rule as a backstop if you want, but correct that claim. Via agy.
file: Sources/WieldCore/StepRisk.swift:67

**nitpick (non-blocking):** The CHANGELOG says Wield "refuses an edit, typing, or a press" in its own windows. A coordinate `typeAt` there pauses with "Move it, then click Continue" instead (`ElementReader.swift:605`). Line 39 of the CHANGELOG is also longer than the other wrapped lines. Via agy.
file: CHANGELOG.md:73

**nitpick (non-blocking):** `lookAgain` replaces `loopTurnWatch` without stopping the old one. A Stop or pause during a look leaves an open "loop-turn" interval. The next `streamReply` then logs one timing that also covers unrelated work. Via agy.
file: Sources/Wield/Panel/ChatViewModel.swift:423

### Checks

- `make test`: exit 0, 93 tests in 21 suites passed. Tree clean except untracked `docs/`.
- Done criterion "All acceptance tests for every slice pass": unit tests met. I did not run the `scripts/verify` scenarios (host limit: no `make verify-app`). Unverified.
- Done criterion "No regressions in existing tests": met (`make test`).
- Done criterion "`make test` and `make verify-app` pass, `make e2e` after slice 1, hand runs on `act.html`": `make test` met. `make verify-app`, `make e2e`, and the hand runs were not run (host limit). Unverified.
- Done criterion "Docs agree with behavior": mostly met. `AGENTS.md:164-169` replaces the Run-click rule. `SettingsView.swift:38,47` was updated. One CHANGELOG mismatch is noted above.
- Done criterion "No hook code outside `#if WIELD_TEST_HOOKS`, no new `NSApp.activate`": met. New hooks (`show-settings`, `settings-elements`, `lastMove`) are inside `#if` blocks. The only added `activate` text is a comment at `ChatPanel.swift`.
- Locked tests: the `8-plan.md` acceptance lists. The blocking fix needs no locked-test edit.
- Changed tests vs testing rules: no fixed sleeps, `Date()`, or randomness in the added tests or `app.py`. The `ownWindowRows` cover a branch with no production reach (see suggestion).
- Coverage: read 17 of 41 changed files; not read: .claude/skills/driving-the-app/SKILL.md (doc, low risk), README.md (doc, low risk), Sources/Wield/Permissions.swift (small, not prioritized), Sources/Wield/PointMode/HotKey.swift (not prioritized), Sources/Wield/PointMode/PointModeController.swift (not prioritized), Sources/WieldCore/Connections/CommandConnection.swift (one-line change), Sources/WieldCore/Connections/ConnectionConfig.swift (small, not prioritized), Sources/WieldCore/Connections/OpenAICompatibleConnection.swift (not prioritized), Sources/WieldCore/Models.swift (not prioritized), Sources/WieldCore/PromptComposer.swift (not prioritized), Sources/WieldCore/TextFlattening.swift (small, not prioritized), Sources/WieldE2E/main.swift (driver, not prioritized), Sources/WieldFixture/main.swift (fixture, not prioritized), Tests/EndToEnd/act.html (fixture), Tests/EndToEnd/fixture.html (one-line fixture change), Tests/WieldCoreTests/ActionTests.swift (not prioritized), Tests/WieldCoreTests/CommandConnectionTests.swift (small, not prioritized), Tests/WieldCoreTests/OpenAIConnectionTests.swift (not prioritized), Tests/WieldCoreTests/PromptAndTextTests.swift (not prioritized), Tests/WieldCoreTests/StepRiskTests.swift (only the own-window rows read), Tests/WieldCoreTests/TaskLoopTests.swift (not prioritized), scripts/verify/app.py (only act_own_window and acting_possible read), scripts/verify/harness.py (not prioritized), scripts/verify/stub-model.py (not prioritized); outside the range: Sources/Wield/Log.swift.

### Refuted by verification

Nothing refuted. The skeptic confirmed the blocking finding for text the user types. Its partial refutation for text Wield types rests on `ElementReader.swift:949` and `:972`, which are the Accessibility `type` paths. The coordinate `typeAt` path at `:514-525` returns no `movedEdit`, so I kept the finding.

### Cross-model disposition

Round 6. The full diff (443,599 bytes) was over the prompt caps. codex got ElementReader, ChatViewModel, StepRisk, TaskLoop, InputPoster, InputWatcher, and OverlayWindow (126,171 bytes). agy got the last five commits, cd90a26 to 9c7c9af (44,135 bytes). After the pass, `git status` showed no vendor change to the tree.

#### codex

- Adopted (blocking): a replace on a field that was empty at capture skips the stale check after the field gains text. Confirmed at `ElementReader.swift:1114` and `:1279-1283`. I added the coordinate `typeAt` path at `:514-525`.
- Adopted (suggestion): a Tab in approved typed text moves focus past the secure-field refusal. Confirmed at `InputPoster.swift:47` and `StepRisk.swift:81-83`.
- Refuted: a press and an untargeted type in separate replies skip the new-field check. A look and a fresh focus read at `ElementReader.swift:560-562` come between replies, and the gate judges that target again. The cross-reply case has no press to wait after.
- Refuted: typing in Settings during a run does not pause the task. The design's input-monitor decision (`6-design.md:810`) intends that only input outside Wield pauses. `InputPoster.swift:47` pauses typing when a Wield window is key.

#### agy

- Adopted (suggestion): the own-window rule in `StepRisk` is unreachable in the app. Confirmed at `ElementReader.swift:165-169`, `:605`, `:698`, and `:743`.
- Adopted (nitpick): the CHANGELOG says typing in Wield's own windows is refused, but a coordinate type pauses. Confirmed at `CHANGELOG.md:73-76` and `ElementReader.swift:605`.
- Adopted (nitpick): a look that is stopped or paused leaves its loop-turn timer open. Confirmed at `ChatViewModel.swift:423-434`. A second screenshot can also start alongside it after Continue, which does no harm because of the turn check at `:434`.
- Refuted: a key step with Settings pointed posts into Settings. A key goes to the app that holds the keyboard. With Wield holding it, the run pauses at `ElementReader.swift:743` and `InputPoster.swift:67`.
- Refuted: the chunk end writes targets and counts steps for a turn that is no longer current. `canContinue` at `TaskLoop.swift:140-143` and `isActing` at `ChatViewModel.swift:90-92` keep a stopping chunk from overlapping a newer turn.
- Unverifiable (nitpick at most): Accessibility getters on Wield's own elements still run off the main thread after the hit-test fix. This pattern already existed at the merge base, and I found no crash path to cite.
- Unverifiable (nitpick at most): a dragged area over Settings gets the generic reason instead of the own-window text. Its click steps still pause at `ChatViewModel.swift:533`.
- Unverifiable (nitpick at most): `settingsElements` can walk without a node bound. It is test-hook code only, at `ElementReader.swift:1738-1776`.

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] README steps 8 and 9 are out of order
- **What changed:** The range added steps 6 to 9 to the README "point and ask" list. Step 9 (pause on user input) sits before step 8 (type at the cursor).
- **Current docs:** `README.md:76` (step 9) comes before `README.md:82` (step 8).
- **What's needed:** Put the steps in numeric order. Step 9's pause rules apply to every step type, so it fits after the typing step. The out-of-order list breaks `Preserve order` for a reader who follows the steps.
- **Suggested location:** `README.md:76-86`

#### [RECOMMENDED] CHANGELOG pause bullet is broken
- **What changed:** The "Your own pointer or key input outside the panel pauses a task" bullet was edited in more than one pass.
- **Current docs:** `CHANGELOG.md`, under `### Added`. The line "Continue looks at the screen and asks again. It is off until the step Wield was taking has ended. Wield never clicks on its own windows..." wraps unevenly. "It is off" has no clear referent, because Continue is never named as the subject. Two unrelated ideas are in one bullet: the pause and the refusal to click Wield's own windows.
- **What's needed:** Name Continue as the subject of "off until the step ends". Move the own-windows sentence into the existing "Wield never acts on its own windows" bullet under `### Fixed`. That bullet already says "A click or scroll there still pauses the task". This violates `Remove restatement`: the own-windows rule appears in two bullets.
- **Suggested location:** `CHANGELOG.md` under `## [Unreleased]`, `### Added`

#### [RECOMMENDED] The AGENTS.md Layout list omits the new code
- **What changed:** The range added `Sources/Wield/Act/` (`InputPoster`, `InputWatcher`). It also added `Sources/WieldCore/Actions.swift`, `StepRisk.swift`, and `TaskLoop.swift`.
- **Current docs:** `AGENTS.md` `## Layout` lists the other source folders and omits these. `README.md` was updated with `Act/` and with the step parser and risk rules. `AGENTS.md` was not.
- **What's needed:** Add one line each for `Act/` and for the step parser, step-risk rules, and task loop in `WieldCore`.
- **Suggested location:** `AGENTS.md` `## Layout`

#### [RECOMMENDED] The README and AGENTS.md repeat the same two rules
- **What changed:** The two new `## Rules` bullets in `AGENTS.md` ("Wield acts without a Run click", "Only what Wield reads itself decides an ask") repeat the README's design notes (`README.md:155` and the next bullet).
- **Current docs:** Both files state the same rule in nearly the same words, so the two copies can drift apart.
- **What's needed:** Keep the full rule in one file and point to it from the other. This applies `Remove restatement`.
- **Suggested location:** `README.md` design notes or `AGENTS.md` `## Rules`

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 4     |

### Documentation that is still accurate
- `.claude/skills/driving-the-app/SKILL.md`: The new fixture elements, the `panel.loop`, `panel.runs`, and `panel.buttons` state fields, the `inputPosting` grant, and the `Stub script` connections match the range.
- `README.md` permissions text: Accessibility, Screen Recording, and the `sendsPictures` fallback ("stops after the first batch") match `ConnectionConfig.sendsPictures`.
- `README.md` "not checked" section: It names the limits of what was verified.
- `CHANGELOG.md`: The `## [Unreleased]` entries cover the user-visible changes, including the Fixed items.

### ux-reviewer

## UX Review

### Project Type
UI (native macOS menu-bar app). I drove the hooked build with `make verify-app` at HEAD 9c7c9af. I did not use browser or HTTP steps.

### Environment
- Start command: `make verify-app`. The hooked app runs under `/tmp/wield-desktop.lock`.
- Load average before the runs was about 9. Each run took about 2 to 4 minutes.
- Run 1 evidence: `build/verify/evidence/20261215T075758Z-9c7c9af-app/report.md`. Result: 292 passed, 1 failed.
- Run 2 (the rerun) evidence: `build/verify/evidence/20261215T080043Z-9c7c9af-app/report.md`. Result: 284 passed, 3 failed.
- Evidence paths below are relative to the worktree.
- I did not run `make verify-up`, so no `make verify-down` was needed.
- Screenshot recapture was skipped. The host forbids writing under the worktree, so the existing `docs/plans/2026-12-14-act-anywhere-loop/screenshots/` is untouched.

### Results

#### Working
- 290 or more of the checks pass in both runs. This includes all the new act-anywhere scenarios: click loops, approval asks, interrupt and continue, and step limit.
- The own-window refusal passes in run 1. A scripted replace, type, or press in Wield's Settings window is refused before it runs. The Command field and saved connections stay unchanged, and the request tells the model Wield does not act on its own windows.
- First-run Settings, API failure, command failure, and ask-without-pointing all pass.
- The `shipped_build` checks pass: the release build has no test hooks and its signature verifies.
- The panel never takes focus from the fixture (`point_and_ask` check 28).

#### Broken
- `point_and_ask` check 23 failed both times, so it is repeatable and not a timing failure. The check is "the screenshot shows the label: its shape and its yellow background".
  - Expected: yellow bottom corners.
  - Run 1: `1028x92 (11.2), bottom corners rgb [65, 143, 248] and [65, 143, 248]`.
  - Run 2: the same blue values.
  - The picture the app sent to the model, `build/verify/evidence/20261215T080043Z-9c7c9af-app/requests/001-label.png`, shows Wield's blue hover ring drawn around the label.
  - The ring comes from `outlineLayer` in `Sources/Wield/PointMode/OverlayWindow.swift`. The overlay should be excluded from the screenshot by `OwnWindows.isPointable` in `Sources/WieldCore/OwnWindows.swift`, and that logic is unchanged. In practice the overlay was captured.
  - The same check passed on this branch at cd90a26 in two runs: `20261215T071812Z-cd90a26-app` and `20261215T072127Z-cd90a26-app` both show `[252, 232, 95]`.
  - It failed at 9c7c9af. An earlier full run at 9c7c9af (`20261215T075350Z-9c7c9af-app`) failed with a blended blue, `[111, 162, 220]`. One 26-check subset at 9c7c9af passed (`20261215T075654Z-9c7c9af-app`).
  - `git diff cd90a26 HEAD --stat` shows no change to `Screenshotter.swift`. The changes that could affect overlay timing are `OverlayWindow.swift` (accessibility hit test now runs through `DispatchQueue.main.sync`, commit 51f6dc7) and `ElementReader.swift`. The cause is unconfirmed. The check is the regression from the passing runs, so I count it as range-introduced.
  - Effect on a user: the model's screenshot includes Wield's own outline over the pointed element.
- `act_own_window` check 276 failed once, in run 2 only: "typing 'Replace this command.' fills the panel" (expected the draft, observed empty). Check 277, "the scenario ran to its end", then failed because the stub model got 65 requests, not 66. Run 1 passed both checks. This looks like a timing failure, not a repeatable one. It is worth a look because it sits in the newest test from commit 562b559.

#### Could Improve
- The failure in check 23 depends on whether the screenshot catches the overlay. A fixed delay or an explicit wait for the overlay to hide before capture would remove that dependency. I did not confirm that fix.
- The picture of the label in `requests/001-label.png` is the only direct evidence of the ring. If the ring is meant to appear in what the model sees, the check and the system prompt need to say so.
- The report's `Working tree` row says "1 uncommitted paths". That is `docs/`, which is untracked, and it is harmless.

### Summary
REQUEST CHANGES: the app mostly works, but `point_and_ask` check 23 fails in both full runs at 9c7c9af and passed at cd90a26, because Wield's blue hover ring appears in the screenshot sent to the model.

### verifier

## Verification Report

| Check | Command | Result | Time |
|-------|---------|--------|------|
| Byte-compile | `python3 -m py_compile scripts/verify/*.py` | PASS | <0.1s |
| Unit tests | `make test` | PASS (93 tests, 21 suites) | 2s |
| Build | `swift build` | PASS | 2s |
| Build with test hooks | `swift build -Xswiftc -DWIELD_TEST_HOOKS` | PASS | 13s |
| Site | `make verify-site` | PASS (43 passed, 0 failed, 0 blocked) | 19s |
| Release scripts | `make verify-scripts` | PASS (36 passed, 0 failed, 0 blocked) | 6s |

Revision: 9c7c9af. Environment: worktree `busy-moore-5e9788`, macOS, zsh.
Evidence: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T075825Z-9c7c9af-site/report.md` and `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T075845Z-9c7c9af-scripts/report.md`.

### Failures

None.

### Skipped
- **App verifier (`make verify-app`)** — Not run here, per dispatch. The change touches step risk and the overlay, so the app verifier must run separately before this change counts as verified on its surface.
- **`make e2e`** — Not run here, per dispatch. Required for a change to pointing, overlay label, or captured text, which this range does not appear to touch.
- **Format, lint** — Not configured in the repo (no linter or formatter config).

### Verdict: PASS
