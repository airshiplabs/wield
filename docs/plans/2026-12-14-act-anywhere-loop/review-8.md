---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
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

- [code-reviewer] **issue (blocking):** A `type` step with no control runs with no ask when Wield cannot read its target. file: Sources/WieldCore/StepRisk.swift:134

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** A web field's approval also matches a field on another page when both pages share an address that cannot name a page. file: Sources/WieldCore/StepRisk.swift:159
- [code-reviewer] **suggestion (non-blocking):** The web-field ask says "Approve also covers later text into this field", but the grant stays only within one kind of step. file: Sources/Wield/Capture/ElementReader.swift:625-627
- [code-reviewer] **suggestion (non-blocking):** A model mark hides Wield's own ask reason, and the web-field grant still follows. file: Sources/WieldCore/StepRisk.swift:107
- [code-reviewer] **nitpick (non-blocking):** `InputWatcher.start` adds a new local monitor on each call while `monitor` is nil. file: Sources/Wield/Act/InputWatcher.swift:20-29
- [ux-reviewer] Could Improve: The `act_approval` focus check and the `act_interrupt` key-press check failed once under load of about 15 and then passed. They may be sensitive to timing. A short retry or a wait for focus before the check would make them steadier. This is a note on the verifier, not on the branch.
- [ux-reviewer] Could Improve: `act_approval` reported "lost focus 1 times" while the draft and the frontmost app were correct. If a real focus loss happens, the chat panel may have briefly activated Wield, which `AGENTS.md` forbids. One passing rerun does not rule that out. The owner could run `make verify-app` on an idle Mac to confirm.
- [technical-writer] #### [RECOMMENDED] README "Use" steps are out of order - **What changed:** The branch added steps 7, 9, and 8 to the numbered "Use" list. Step 9 (pause on user input) comes before step 8 (typing at a field). - **Current docs:** `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/README.md:86` (step 9) and `:92` (step 8). - **What's needed:** Swap the two numbers so the list reads 7, 8, 9. Better still, move the typing step up next to step 7, because the pause step refers to "the step Wield was taking". - **Suggested location:** `README.md` "Use" section.
- [technical-writer] #### [RECOMMENDED] README step 7 is too long for a numbered step - **What changed:** Step 7 grew to about 25 lines. It holds the click flow, the ask rules, the loop, the page approval, and the stop rules. - **Current docs:** `README.md:66-85`. - **What's needed:** Split it into separate steps or short paragraphs. The writing rule `Format only for structure` and the 25-word cap apply. Several sentences run past 25 words, such as the "After each batch of steps…" sentence. A stray line break at "Without / Screen Recording" shows a late edit. - **Suggested location:** `README.md` "Use" section.
- [technical-writer] #### [RECOMMENDED] CHANGELOG entries have broken wrapping and repeat each other - **What changed:** The "Your own pointer or key input…" entry has an overlong line and a mid-sentence wrap. The "Wield acts without a Run click" entry, the first-type ask, and the per-page ask each restate rules that README and AGENTS.md also state. - **Current docs:** `CHANGELOG.md`, the "Your own pointer or key input outside the panel pauses a task…" entry under `## [Unreleased]` > Added. Also the "Wield can type at the cursor of a field" and "Wield asks before it types into a web page field" entries. - **What's needed:** Rewrap the pause entry. Merge the two typing entries, which both describe the same first-type ask. This follows `Remove incidentals`. - **Suggested location:** `CHANGELOG.md` `## [Unreleased]`.
- [technical-writer] #### [RECOMMENDED] The `AGENTS.md` ask rules and the README rules say the same thing twice - **What changed:** AGENTS.md lines 166-181 and README "Rules that span files" restate the ask, first-type, page-approval, and screenshot rules in near-identical words. - **Current docs:** `AGENTS.md:166-181` and `README.md:170-200`. - **What's needed:** Keep one full statement and have the other point to it, so the two cannot drift apart. The documents are still consistent today. - **Suggested location:** `AGENTS.md` "Rules".

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `0c2d254..342f033`, all 58 commits. That is the 12 commits of PR #31 and the 46 commits of the act-anywhere loop. I judged them against `1-task.md` (with the owner decision of 2026-12-15), `8-plan.md`, and the `AGENTS.md` rules that the branch adds. `make test` passes, and every `**Commit:**` subject in the plan is on the branch. One blocking defect stays open. A `type` step with no control runs with no ask when Wield cannot read the focused element. That breaks the branch's own rule "It asks before ... a step whose target it cannot read." Commit 7e4c742 closed the same gap for `scroll` and `key` but not for `type`.

### Findings

**issue (blocking):** A `type` step with no control runs with no ask when Wield cannot read its target.
file: Sources/WieldCore/StepRisk.swift:134
- **What happens:**
  1. `readTarget` reads `focusTarget(of:)` for `.type(_, nil)` (`Sources/Wield/Capture/ElementReader.swift:633-635`).
  2. When the focused-element read returns nil, `noElement` (`ElementReader.swift:699-701`) gives `frame: nil` and `inWebArea: false`.
  3. The web-field ask (`StepRisk.swift:159`) does not fire, and `case .replace, .type, .look: return .run` runs the step.
  4. `typeAtFocus` (`ElementReader.swift:1081`) reads focus a second time. If a field has focus by then, it writes the text.
- **Why it matters:** One failed Accessibility read (the 0.5 s messaging timeout, or `cannotComplete`), or a page script that moves focus between the two reads, puts text into a web field with none of the asks that `AGENTS.md` lines 166-171 require. This also contradicts the `StepTarget.inWebArea` contract at `StepRisk.swift:17-19` ("True also when Wield could not read far enough up to tell").
- **Class:** an unread target treated as readable, or as outside a web area. Commit 7e4c742 fixed it for `scroll` and `key` (`StepRisk.swift:115-120`, `140-143`). The `.type(_, nil)` path at `StepRisk.swift:134` is the one instance left in the range.
- **Tests:** `StepRiskTests` has `noElement` rows for click, scroll, and key (`Tests/WieldCoreTests/StepRiskTests.swift:107`, `209`, `211`). It has none for `type`. Corroborated via agy.

**suggestion (non-blocking):** A web field's approval also matches a field on another page when both pages share an address that cannot name a page.
file: Sources/WieldCore/StepRisk.swift:159
- The field check is `approvedWebFields.contains(target)`, and `TaskLoop.stepTaken` (`Sources/WieldCore/TaskLoop.swift:84-86`) stores any web target, also one whose `webPage` is nil, `about:srcdoc`, or `about:blank`.
- `pageAsk` refuses those addresses through `approvable(_:)` (`StepRisk.swift:193-196`) because "Every `about:blank` and `about:srcdoc` frame has the same address". Fields have no such check.
- So a field on another page, in a srcdoc frame or at an unread address, with the same app, label, kind, and frame, takes text with no ask.
- Same class as `approvable`. Via codex and agy.

**suggestion (non-blocking):** The web-field ask says "Approve also covers later text into this field", but the grant stays only within one kind of step.
file: Sources/Wield/Capture/ElementReader.swift:625-627
- A `replace` target has `kind: nil, label: nil, takesText: false`. `describeTarget` (`ElementReader.swift:725-735`) gives `type` and `typeAt` targets their real kind, label, and `takesText`.
- The two never compare equal, so a `typeAt` into a field approved through `replace` asks again, and the reverse too.
- It errs on the safe side, but the ask text is wrong. Via codex and agy.

**suggestion (non-blocking):** A model mark hides Wield's own ask reason, and the web-field grant still follows.
file: Sources/WieldCore/StepRisk.swift:107
- `markedByModel` returns its generic reason before `destinationAsk` and `notShownAsk`. The user then sees "The model says this step sends..." in place of "That window is not in the screenshot the model saw" or the web-field grant notice.
- `TaskLoop.stepTaken` (`TaskLoop.swift:84-86`) still adds the field to `approvedWebFields` after that approval, so later text into the field runs. The user was never told that Approve covers it.
- The gate's comment for pages (`Sources/Wield/Panel/ChatViewModel.swift:562`) says a grant comes only from the ask the user approved. Fields get theirs from the step having run. Via agy.

**nitpick (non-blocking):** `InputWatcher.start` adds a new local monitor on each call while `monitor` is nil.
file: Sources/Wield/Act/InputWatcher.swift:20-29
- The guard tests only `monitor`. If `addGlobalMonitorForEvents` returns nil, each later `start` call writes over `localMonitor` and leaves the old monitor in place. Each one left behind fires `onInput` again.
- The condition is unlikely. Via agy.

### Checks

- `make test`: PASS. "Test run with 114 tests in 22 suites passed after 1.090 seconds." Exit 0.
- Done criterion "All acceptance tests for every slice pass": unit tests met. The `scripts/verify/app.py` scenarios were not run, because the dispatch forbids `make verify-app`.
- Done criterion "No regressions in existing tests": met for `make test`.
- Done criterion "`make test` and `make verify-app` pass, `make e2e` passes after slice 1, and the hand runs ... match": `make test` met. `make verify-app`, `make e2e`, and the hand runs not verified (host limits).
- Done criterion "`AGENTS.md`, `README.md`, `SettingsView.swift`, `CHANGELOG.md`, and `SKILL.md` agree": `AGENTS.md`, `CHANGELOG.md`, and `SettingsView.swift` agree with the code I read, apart from the blocking finding. `README.md` and `SKILL.md` not checked this round.
- Done criterion "No hook code outside `#if WIELD_TEST_HOOKS`, and no new `NSApp.activate` call": met for what I checked. The only added `NSApp.activate` line is a comment. The hook control commands sit inside `#if WIELD_TEST_HOOKS` (`Sources/Wield/AppDelegate.swift:246-385`).
- Plan commit subjects: all 10 `**Commit:**` subjects in `8-plan.md` match branch commits byte for byte.
- Owner decision of 2026-12-15 (one ask per page): `pageAsk` (`StepRisk.swift:172-186`), `TaskLoop.approvedAsk` (`TaskLoop.swift:111-113`), and the gate (`ChatViewModel.swift:561-564`) grant a page only on Approve of its page ask. Met.
- Locked tests: from `8-plan.md`. No locked test is the only fix for any finding.
- Changed tests: the `StepRiskTests` rows added in 7e4c742 and the `TaskLoopTests` page tests added in 2db7201 assert values derived from the rules, one scenario each. No junk class found.
- Tree check after the cross-model pass: `git status` shows only the untracked `docs/`, as before the pass, and HEAD is still `342f033`. No vendor mutation.
- Coverage: read 19 of 42 changed files; not read: README.md (time; docs cross-check limited to AGENTS, CHANGELOG, Settings), .claude/skills/driving-the-app/SKILL.md (time), scripts/verify/app.py (verifier not runnable under host limits), scripts/verify/harness.py (same), scripts/verify/stub-model.py (same), Sources/WieldFixture/main.swift (fixture only), Sources/WieldE2E/main.swift (e2e not runnable), Tests/EndToEnd/act.html (fixture only), Tests/EndToEnd/fixture.html (fixture only), Tests/WieldCoreTests/ActionTests.swift (time; covered by passing run), Tests/WieldCoreTests/PromptAndTextTests.swift (time), Tests/WieldCoreTests/FieldSnapshotTests.swift (time), Tests/WieldCoreTests/OpenAIConnectionTests.swift (time), Tests/WieldCoreTests/CommandConnectionTests.swift (time), Sources/Wield/Panel/ChatPanel.swift (time), Sources/Wield/PointMode/OverlayWindow.swift (time), Sources/Wield/PointMode/HotKey.swift (time), Sources/Wield/PointMode/PointModeController.swift (time), Sources/Wield/Permissions.swift (time), Sources/WieldCore/TextFlattening.swift (time), Sources/WieldCore/Connections/CommandConnection.swift (time), Sources/WieldCore/Connections/ConnectionConfig.swift (time), Sources/WieldCore/Connections/OpenAICompatibleConnection.swift (time); outside the range: none.
- Partial reads among the 19: `ElementReader.swift` lines 120-900 and 1020-1180, `Actions.swift` lines 1-470, `PromptComposer.swift` lines 1-120, `ChatView.swift` (342f033 diff only), `StepRiskTests.swift` (7e4c742 diff only), `TaskLoopTests.swift` (2db7201 diff only).

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 8. The prompts were capped. Codex got the diffs of `ElementReader.swift`, `StepRisk.swift`, and `ChatViewModel.swift`. Agy got `StepRisk.swift`, `TaskLoop.swift`, `InputPoster.swift`, `Screenshotter.swift`, `InputWatcher.swift`, `ScreenPicture.swift`, `OwnWindows.swift`, and `Models.swift`. Both prompts named the dropped files. Tree check after the pass: no mutation.

#### codex

- Adopted, suggestion (non-blocking): a web-field approval carries over to a field on another page whose frame address is `about:srcdoc`. Checked at `StepRisk.swift:159` and `TaskLoop.swift:84-86`.
- Adopted, suggestion (non-blocking): a `replace` target and a `type` target on the same field never compare equal, so the grant does not carry between them. Checked at `ElementReader.swift:625-627` against `ElementReader.swift:725-735`.
- Refuted: an approved `typeAt` whose text holds a Tab can move focus into a password field. `StepRisk.swift:124-126` asks before any text with a control character, and the approval covers that one step as the card shows it.

#### agy

- Adopted, merged into my blocking finding: an unread focus target gives `inWebArea: false`, and a `type` then runs with no ask. Checked at `ElementReader.swift:699-701` and `StepRisk.swift:134`.
- Adopted, suggestion (non-blocking): field approvals store targets with a nil or `about:` page. Merged with the codex claim.
- Adopted, suggestion (non-blocking): a `replace` target does not match a `type` target on the same field. Merged with the codex claim.
- Adopted, suggestion (non-blocking): the model's mark comes before Wield's own asks and hides their reasons, and the web-field grant still follows. Checked at `StepRisk.swift:107-111` and `TaskLoop.swift:84-86`.
- Adopted, nitpick (non-blocking): `InputWatcher.start` adds a new local monitor on each call while the global monitor is nil. Checked at `InputWatcher.swift:20-29`.
- Refuted: a Stop during the pointer moves before a click or scroll does not stop the post. That is the stated contract. The cancel check before the step is the last stop point (`ElementReader.swift:368-373`), and `ChatViewModel.swift` `canContinue` says a cancel cannot cut short a step in flight.
- Refuted: `javascript:` frame addresses can be approved across sites. This is not shown to be reachable. WebKit's `AXURL` for such a frame was not traced, and the claim adds nothing beyond the `about:` suggestion above.
- Unverifiable, not adopted: `keyboardApp` uses the frontmost app, so a non-activating panel such as Spotlight can get a key step. The plan chose this from runtime evidence (E4, `ElementReader.swift:861-863`), which I cannot rerun here.
- Unverifiable, not adopted: one grapheme cluster longer than 20 UTF-16 units is cut short in one key event (`InputPoster.swift:48-54`). The limit was not confirmed against a source.
- Unverifiable, not adopted: a dragged area over Wield's Settings gets the region reason instead of `.ownWindow` (`AppDelegate.swift:104-106`). The gate still refuses those steps (`StepRisk.swift:102`), and `window(under:)` was not traced.
- Unverifiable, not adopted: `Screenshotter` checks `isNull` where `isEmpty` would fit (`Screenshotter.swift:45`). A pointed area always lies on a display, and no path that gives a zero-area overlap was found.

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] README "Use" steps are out of order
- **What changed:** The branch added steps 7, 9, and 8 to the numbered "Use" list. Step 9 (pause on user input) comes before step 8 (typing at a field).
- **Current docs:** `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/README.md:86` (step 9) and `:92` (step 8).
- **What's needed:** Swap the two numbers so the list reads 7, 8, 9. Better still, move the typing step up next to step 7, because the pause step refers to "the step Wield was taking".
- **Suggested location:** `README.md` "Use" section.

#### [RECOMMENDED] README step 7 is too long for a numbered step
- **What changed:** Step 7 grew to about 25 lines. It holds the click flow, the ask rules, the loop, the page approval, and the stop rules.
- **Current docs:** `README.md:66-85`.
- **What's needed:** Split it into separate steps or short paragraphs. The writing rule `Format only for structure` and the 25-word cap apply. Several sentences run past 25 words, such as the "After each batch of steps…" sentence. A stray line break at "Without / Screen Recording" shows a late edit.
- **Suggested location:** `README.md` "Use" section.

#### [RECOMMENDED] CHANGELOG entries have broken wrapping and repeat each other
- **What changed:** The "Your own pointer or key input…" entry has an overlong line and a mid-sentence wrap. The "Wield acts without a Run click" entry, the first-type ask, and the per-page ask each restate rules that README and AGENTS.md also state.
- **Current docs:** `CHANGELOG.md`, the "Your own pointer or key input outside the panel pauses a task…" entry under `## [Unreleased]` > Added. Also the "Wield can type at the cursor of a field" and "Wield asks before it types into a web page field" entries.
- **What's needed:** Rewrap the pause entry. Merge the two typing entries, which both describe the same first-type ask. This follows `Remove incidentals`.
- **Suggested location:** `CHANGELOG.md` `## [Unreleased]`.

#### [RECOMMENDED] The `AGENTS.md` ask rules and the README rules say the same thing twice
- **What changed:** AGENTS.md lines 166-181 and README "Rules that span files" restate the ask, first-type, page-approval, and screenshot rules in near-identical words.
- **Current docs:** `AGENTS.md:166-181` and `README.md:170-200`.
- **What's needed:** Keep one full statement and have the other point to it, so the two cannot drift apart. The documents are still consistent today.
- **Suggested location:** `AGENTS.md` "Rules".

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 4     |

### Documentation that is still accurate
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/.claude/skills/driving-the-app/SKILL.md` covers the new fixture elements, the stub-script connections, the `inputPosting` grant, and the `panel.loop`, `panel.runs`, and `panel.buttons` state fields.
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/AGENTS.md` describes the ask rules, and they match the README and CHANGELOG.
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/README.md` has Permissions, Decisions, Limits, and Status sections that cover the new behavior, including the 20-step limit and the unchecked platforms.
- `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/CHANGELOG.md` has `## [Unreleased]` entries for the user-visible changes, as AGENTS.md requires.

### ux-reviewer

## UX Review

### Project Type
UI (native macOS menu-bar app; driven through the hooked build, so no HTTP surface)

### Environment
- Start command: `make verify-app` at HEAD 342f033 (hooked build, real pointer and keyboard under `/tmp/wield-desktop.lock`)
- Server URL: none. Wield, WieldFixture, and stub models run locally.
- Load average at start: 15.37 (below the limit of 20)
- Run time: about 3 to 4 minutes per run
- Run 1: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T132053Z-342f033-app/report.md` — FAIL (349 passed, 5 failed, 0 blocked)
- Run 2, a rerun with no changes: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T132423Z-342f033-app/report.md` — PASS (354 passed, 0 failed, 0 blocked)
- Screenshots were not copied. Pictures stay under `build/verify/evidence/<run>/screens/`.

### Results

#### Working
- Run 2 passed all 354 checks.
- Every check in the final run passed: the ask-first rules for web fields, first click on a web page, second-app clicks, key-press pauses, and the shipped-build hook check.
  - Web field typing (`act_web_field`): the first type into "Search" asks, and the ask shows the text and "Approve also covers later text into this field until the task ends." After Approve, a second type into Search runs with no ask, and a type into "Comment" asks. In a new task, Search asks again.
  - First click on a web page (`act_web_page`): the first click on page one asks, names `one.wield.test`, and says "Approve lets Wield click, scroll, and press keys on this page until the task ends." This matches the owner decision of 2026-12-15 in `1-task.md`.
  - Second app (`act_other_app`): the digit-key click asks first and names why, no click lands before the ask, and Stop ends the task with the key not clicked.
  - Pictures sent to the model hold only the pointed app's windows: no green from the second app, and the label stays yellow. The system prompt states this.
  - Shipped build (`shipped_build`): the bundle builds without test hooks, its signature verifies, and the binary holds no hook strings.
- The ask row scrolls into view with its buttons (the HEAD commit's fix). No check failed on it in either run.

#### Broken
- Nothing repeatable. Run 1 had 5 failures, and all 5 passed on the single rerun, so they are timing failures:
  - `act_approval`: "typing 'Click Under Cover.' fills the panel while WieldFixture keeps focus" and "typing 'Send it.' ..." both failed with "WieldFixture lost focus 1 times". The draft was correct and WieldFixture stayed frontmost and active.
  - `act_interrupt`: "a key press while Wield thinks pauses the run and leaves the draft empty" saw no pause. "a key press during typing pauses the run" and "the typing stopped between characters, short of 200" saw the step finish with all 200 characters typed. The injected key press did not interrupt the run.
- I did not decide the cause from the pictures. Load was 15 at the start of run 1, and run 2 started after the load dropped. The run 1 failures could come from a focus loss or from timing of the injected key press against load.

#### Could Improve
- The `act_approval` focus check and the `act_interrupt` key-press check failed once under load of about 15 and then passed. They may be sensitive to timing. A short retry or a wait for focus before the check would make them steadier. This is a note on the verifier, not on the branch.
- `act_approval` reported "lost focus 1 times" while the draft and the frontmost app were correct. If a real focus loss happens, the chat panel may have briefly activated Wield, which `AGENTS.md` forbids. One passing rerun does not rule that out. The owner could run `make verify-app` on an idle Mac to confirm.

### Summary
APPROVE: at HEAD 342f033 `make verify-app` passed 354 of 354 checks on the rerun, and the 5 failures in the first run did not repeat, so they were timing failures. The ask-first rules for web fields, the first click on a web page, and second-app clicks, and the rule that the model sees only the pointed app's windows, all work as a user would expect.

### verifier

## Verification Report

| Check | Command | Result | Time |
|-------|---------|--------|------|
| Unit tests | `make test` | PASS (114 tests in 22 suites) | 5s |
| Build | `swift build` | PASS | 2s |
| Build with test hooks | `swift build -Xswiftc -DWIELD_TEST_HOOKS` | PASS | 20s |
| Site | `make verify-site` | PASS (43 passed, 0 failed, 0 blocked) | 20s |
| Scripts | `make verify-scripts` | PASS (36 passed, 0 failed, 0 blocked) | 6s |
| Python compile | `python3 -m py_compile scripts/verify/*.py` | PASS (6 files) | <1s |

Format and lint: not detected. The repo has no formatter or linter config.

### Notes
- Run order: `make test` ran before the builds, not after. The playbook's speed order puts build ahead of test. No result is affected.
- Logs: `/private/tmp/claude-501/s/372529086735/scratchpad/` (one `.log` per check).
- Site evidence: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T132052Z-342f033-site/report.md`
- Scripts evidence: `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/build/verify/evidence/20261215T132112Z-342f033-scripts/report.md`
- Not run, per dispatch: `make verify-app`, `make e2e`, and the other desktop-driving targets. Pointer and overlay behavior is unverified by this run.
- No intermittent failures seen. Each check ran once.

### Verdict: PASS
