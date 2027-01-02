---
topic: computer-control-actions
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 17b0febe233e1a5962884c69782bfbb040dd998c..970878d8ba13f7dd6ec7e7d5c61353eecde97c96

## Depth

depth=deep
base_depth=deep
lines=2471
files=16
areas=4
risk=sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** A `type` into the element that holds `targets.edit` never checks the edit range against the value it read before the write. `movedEdit` then calls `NSString.substring(with:)` with a range past the end of the value, which raises an `NSRangeException` and crashes the app. Example: a field holds "Hello" at capture (edit range `{0,5}`), the user clears it before Run, and the step types "x". `afterWrite` gives `{0,6}`, but the value is 1 unit long. The `replace` path is safe only because its stale-text guard at `ElementReader.swift:589-594` runs first. When the value is long enough, the same missing check stores the wrong text as `original` and `context.text`. Fix: skip the move or drop `edit` when `NSMaxRange(edit.range)` is past the end of V0 or V0's text in that range is not `edit.original`. Also check the moved range against the new value's length before the substring. Corroborated via codex and via agy. Skeptic: CONFIRMED. file: Sources/Wield/Capture/ElementReader.swift:484
- [code-reviewer] **issue (blocking):** In `run`, a `type` with no `control` after a `press` waits up to 2 s in `waitForNewField`. Then it sends the `typeAtFocus` closure with no `Task.isCancelled` check. The only check for that step is at the top of the loop (`:189`), before the wait. A Stop that lands while the last poll's read is in flight gets `.found` back, and the text is still typed. In a hung app that read can take several seconds. This breaks D16 (`6-design.md:620`: "`run` checks `Task.isCancelled` before each send") and the PRD rule that Stop runs no further step. A related case: a cancel during the 20th poll returns `.timedOut`, so a run the user stopped records "No new text field got focus after the click." as a step failure. Corroborated via codex and via agy. Skeptic: CONFIRMED. file: Sources/Wield/Capture/ElementReader.swift:217
- [code-reviewer] **issue (blocking):** Done criterion `8-plan.md:253` ("the source app stays frontmost after every manual run") and the manual `make run` checks in every slice's Verification line (`8-plan.md:95`, `:122`, `:169`, `:190`, `:225`, `:245`) are not met. `7-structure.md:317` puts all untested `Sources/Wield` behavior on these checks: AX write paths, the stale-text guard, the control check, the focus poll, the chunk split, and the Esc token order. `README.md:223-225` lists "actions through the panel" as not checked yet. The commit bodies describe a terminal test harness with no Wield panel key. No commit records a Stop with `kill -STOP`, an Esc result, a Gmail or GitHub press, or a frontmost check. Fix: run each slice checkpoint with `make run` and record the result in the branch, for example in the PR test plan. Skeptic: CONFIRMED. file: README.md:223
- [verifier] Runtime UI checks: not run. The acceptance claims about in-app behavior (edit in place in a live app, click a web reply button, Stop/Esc, typing, follow-up edits) were not exercised on the UI surface. Unavailable: environment gap.

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** `scanControls` skips a node whose batched read fails (`fields == nil`) and also drops its subtree, but it does not set `listCut`. Then `canTarget` judges a label unique against a partial list, which is the case D5 refuses cut lists for. Consider setting `listCut` when a non-root read fails with `.cannotComplete`. Via codex. file: Sources/Wield/Capture/ElementReader.swift:323
- [code-reviewer] **suggestion (non-blocking):** When `ActionReply.steps` throws, no `ActionRun` exists. `withHistoryNote` then sends the refused `<wield_actions>` block back in later requests with no note. The model can read a refused proposal as one that ran, which goes against the comment at `:229-230`. Consider a fixed note for refused blocks. Via agy. file: Sources/Wield/Panel/ChatViewModel.swift:231
- [code-reviewer] **suggestion (non-blocking):** An edit range that trims to empty gives `original == ""` and `.replaceable`. Two cases cause it: a selection of only whitespace (`ElementReader.swift:285`), or a run that deleted the paragraph (`ChatViewModel.swift:156`). The prompt then says "The pointed field is empty and editable", which is false for a field that holds other text. Also, after a run writes up to 10,000 characters, `context.text` can go past `textLimit` while the scope stays `.replaceable`. Via agy. file: Sources/WieldCore/PromptComposer.swift:88
- [code-reviewer] **suggestion (non-blocking):** `Window:` and `Document:` lines put the page title and URL into the prompt outside the untrusted-data tags, with no escape. The lines existed before this branch, but a hostile title can now steer an action proposal. The approval card still gates every step. Consider adding these fields to the untrusted-text rule and to `escaped`. Via agy. file: Sources/WieldCore/PromptComposer.swift:55
- [code-reviewer] **nitpick (non-blocking):** The waiting line appends "?" to a step line that already ends in ".", so it shows `Continue to step 2: Click the button "Send".?`. The design example (`6-design.md:245`) has no period. file: Sources/Wield/Panel/ChatView.swift:259
- [code-reviewer] **nitpick (non-blocking):** The guard `cursor <= before.utf16.count` checks no lower bound, and the selection filter at `:264-266` does not check `location >= 0`. An app that reports a negative range location would trap at `units.replaceSubrange` (`:660`) or in `substring`. I found no app that does this. Via agy, unverifiable. file: Sources/Wield/Capture/ElementReader.swift:473
- [code-reviewer] **nitpick (non-blocking):** A reply that holds only a block leaves an empty assistant bubble above the card. The empty-message prune checks `text.isEmpty`, not the visible text. Via agy. file: Sources/Wield/Panel/ChatViewModel.swift:111
- [technical-writer] #### [RECOMMENDED] Website usage text omits the new Esc behavior and actions - **What changed:** While a run is active, Esc stops the run, and a second Esc closes the panel. The panel also gains Run, Cancel, Stop, and Continue controls, and Wield can edit, click, and type. - **Current docs:** `site/index.html:217` says "Press Esc to close the chat." `README.md` and `CHANGELOG.md` cover the new behavior. I did not read the rest of the page. The site is a separate public surface. - **What's needed:** Check whether the site claims Wield only reads and answers. If it does, say it can act after the user clicks Run. Also qualify the Esc line, because Esc now stops a run first. - **Suggested location:** `site/index.html` near line 217.
- [ux-reviewer] Could Improve: Nothing observed. No live run was possible, so none of the following is tested: - editing text in place in a native field, a text editor and a web form - clicking a control in a web page and typing a reply - the Run, Stop, Esc and Continue flows in the chat panel - the rule that the chat panel never activates Wield - prompt-injection behavior against real on-screen content
- [ux-reviewer] Could Improve: Run the live checks above in a session with no other Wield process. Use `make run`, then `make stop`, and capture screenshots of the proposal, running, stopped and summary states in `ChatView`.
- [ux-reviewer] Could Improve: I wrote no `screenshots/` directory or `manifest.md`. The branch changes the UI (`ChatView.swift` and `ChatPanel.swift`), so a capture is due. The dispatch forbids file changes, and the native capture path needs a launched app. `team-pr` should run capture itself. If the manifest is needed, it would be `status: partial` with the reason "app not launched, a foreign Wield process (pid 48148) was running".
- [ux-reviewer] Could Improve: The app needs a granted Accessibility permission and live target apps to test the action flows. Unit tests do not cover real Accessibility calls in `ElementReader.swift`, which grew by about 770 lines. A manual pass through at least three target types matters most there.

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `17b0febe..970878d`: six signed commits that add `replace`, `press`, and `type` actions, judged against `1-task.md`, `8-plan.md`, and `6-design.md`. All 74 unit tests pass, and the static done criteria are met. Two code defects block the change. A `type` step can crash Wield when the field got shorter after capture. A Stop during the focus wait does not stop the next `type`. One done criterion is also unmet: no manual check ran through the panel, and the branch's own README says so.

### Findings

**issue (blocking):** A `type` into the element that holds `targets.edit` never checks the edit range against the value it read before the write. `movedEdit` then calls `NSString.substring(with:)` with a range past the end of the value, which raises an `NSRangeException` and crashes the app. Example: a field holds "Hello" at capture (edit range `{0,5}`), the user clears it before Run, and the step types "x". `afterWrite` gives `{0,6}`, but the value is 1 unit long. The `replace` path is safe only because its stale-text guard at `ElementReader.swift:589-594` runs first. When the value is long enough, the same missing check stores the wrong text as `original` and `context.text`. Fix: skip the move or drop `edit` when `NSMaxRange(edit.range)` is past the end of V0 or V0's text in that range is not `edit.original`. Also check the moved range against the new value's length before the substring. Corroborated via codex and via agy. Skeptic: CONFIRMED.
file: Sources/Wield/Capture/ElementReader.swift:484

**issue (blocking):** In `run`, a `type` with no `control` after a `press` waits up to 2 s in `waitForNewField`. Then it sends the `typeAtFocus` closure with no `Task.isCancelled` check. The only check for that step is at the top of the loop (`:189`), before the wait. A Stop that lands while the last poll's read is in flight gets `.found` back, and the text is still typed. In a hung app that read can take several seconds. This breaks D16 (`6-design.md:620`: "`run` checks `Task.isCancelled` before each send") and the PRD rule that Stop runs no further step. A related case: a cancel during the 20th poll returns `.timedOut`, so a run the user stopped records "No new text field got focus after the click." as a step failure. Corroborated via codex and via agy. Skeptic: CONFIRMED.
file: Sources/Wield/Capture/ElementReader.swift:217

**issue (blocking):** Done criterion `8-plan.md:253` ("the source app stays frontmost after every manual run") and the manual `make run` checks in every slice's Verification line (`8-plan.md:95`, `:122`, `:169`, `:190`, `:225`, `:245`) are not met. `7-structure.md:317` puts all untested `Sources/Wield` behavior on these checks: AX write paths, the stale-text guard, the control check, the focus poll, the chunk split, and the Esc token order. `README.md:223-225` lists "actions through the panel" as not checked yet. The commit bodies describe a terminal test harness with no Wield panel key. No commit records a Stop with `kill -STOP`, an Esc result, a Gmail or GitHub press, or a frontmost check. Fix: run each slice checkpoint with `make run` and record the result in the branch, for example in the PR test plan. Skeptic: CONFIRMED.
file: README.md:223

**suggestion (non-blocking):** `scanControls` skips a node whose batched read fails (`fields == nil`) and also drops its subtree, but it does not set `listCut`. Then `canTarget` judges a label unique against a partial list, which is the case D5 refuses cut lists for. Consider setting `listCut` when a non-root read fails with `.cannotComplete`. Via codex.
file: Sources/Wield/Capture/ElementReader.swift:323

**suggestion (non-blocking):** When `ActionReply.steps` throws, no `ActionRun` exists. `withHistoryNote` then sends the refused `<wield_actions>` block back in later requests with no note. The model can read a refused proposal as one that ran, which goes against the comment at `:229-230`. Consider a fixed note for refused blocks. Via agy.
file: Sources/Wield/Panel/ChatViewModel.swift:231

**suggestion (non-blocking):** An edit range that trims to empty gives `original == ""` and `.replaceable`. Two cases cause it: a selection of only whitespace (`ElementReader.swift:285`), or a run that deleted the paragraph (`ChatViewModel.swift:156`). The prompt then says "The pointed field is empty and editable", which is false for a field that holds other text. Also, after a run writes up to 10,000 characters, `context.text` can go past `textLimit` while the scope stays `.replaceable`. Via agy.
file: Sources/WieldCore/PromptComposer.swift:88

**suggestion (non-blocking):** `Window:` and `Document:` lines put the page title and URL into the prompt outside the untrusted-data tags, with no escape. The lines existed before this branch, but a hostile title can now steer an action proposal. The approval card still gates every step. Consider adding these fields to the untrusted-text rule and to `escaped`. Via agy.
file: Sources/WieldCore/PromptComposer.swift:55

**nitpick (non-blocking):** The waiting line appends "?" to a step line that already ends in ".", so it shows `Continue to step 2: Click the button "Send".?`. The design example (`6-design.md:245`) has no period.
file: Sources/Wield/Panel/ChatView.swift:259

**nitpick (non-blocking):** The guard `cursor <= before.utf16.count` checks no lower bound, and the selection filter at `:264-266` does not check `location >= 0`. An app that reports a negative range location would trap at `units.replaceSubrange` (`:660`) or in `substring`. I found no app that does this. Via agy, unverifiable.
file: Sources/Wield/Capture/ElementReader.swift:473

**nitpick (non-blocking):** A reply that holds only a block leaves an empty assistant bubble above the card. The empty-message prune checks `text.isEmpty`, not the visible text. Via agy.
file: Sources/Wield/Panel/ChatViewModel.swift:111

### Checks

- `make test` (`swift test`): 74 tests in 17 suites passed, exit 0. Every acceptance test listed in `8-plan.md` passed. Met.
- No regressions in existing tests. The base-branch suites passed, and the `PromptAndTextTests.swift` diff deletes no lines. Met.
- `rg -n 'AXUIElement|NSApp\.activate|kAXRaiseAction' Sources --glob '!**/ElementReader.swift'` prints only `Sources/Wield/Settings/SettingsView.swift:24`. Met. The second half of this criterion, "source app stays frontmost after every manual run", is not met (blocking finding above).
- `CHANGELOG.md` `## [Unreleased]` has bullets for slices 1, 3, 4, 5, and 6. `git diff --stat` over `Sources/WieldCore/Connections`, `Sources/WieldCore/ConnectionConfig.swift`, and `Resources` is empty. Met.
- The slice 1 commit body records E1, E2, and E3. Met.
- "Any feature-specific criteria pass": the manual slice checkpoints did not run (blocking finding above). Not met.
- Commit subjects match the six `**Commit:**` lines in `8-plan.md`, and `git log %G?` shows `G` for all six. Met.
- Locked tests: the lock source is the acceptance list in `8-plan.md`. `ActionTests.swift` and `PromptAndTextTests.swift` changed only in commit 1 (the test-architect's), so no locked test was edited later.
- Tree check after the vendor pass: `git status --porcelain --untracked-files=all` prints only `docs/plans/` paths, and HEAD is still `970878d`. No vendor mutation.
- Coverage: read 14 of 16 changed files; not read: Tests/WieldCoreTests/PromptAndTextTests.swift (locked tests, checked for deleted lines only), Tests/WieldCoreTests/ActionTests.swift (locked tests, read lines 1-420 of 590); outside the range: none.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 1. The full diff (138,679 bytes) was over the 128 KB cap.

**codex.** Prompt held only the `Sources/` diff. Dropped: both test files, README, CHANGELOG, AGENTS.
- Adopted: the crash when `movedEdit` uses a stale range (blocking, merged with my own finding). The missing cancel check after the focus wait (blocking, merged). A failed node read that does not cut the control list (suggestion).
- Refuted: a `replace` equal to the original reports done without a fresh read. The design orders this behavior (`6-design.md:77`, `8-plan.md:60`), and Wield writes nothing.

**agy.** Prompt held only the `ElementReader.swift` and `ChatViewModel.swift` diffs, 48,201 bytes.
- Adopted:
  - The `movedEdit` range crash and the missing cancel check after the wait (blocking, corroborations). This includes the `.timedOut` result on a cancel during the last poll.
  - A refused block gets no history note (suggestion).
  - A trimmed-empty range or a post-run deleted range makes the prompt say the field is empty, and `context.text` can pass `textLimit` after a run (suggestion).
  - Title and URL lines are not escaped (suggestion).
  - An empty bubble for a block-only reply (nitpick).
- Unverifiable, reported as a nitpick: negative selection ranges from apps. The code lacks a lower-bound guard. I found no app that sends one.
- Verified, nitpick at most, not listed as findings: `isEditable` accepts settable non-text controls, which gives a misleading failure sentence. The scan reads `kAXValueAttribute` on every node, but E3 measured 40-74 ms per scan.
- Refuted, because the design orders the behavior or it predates the branch:
  - `type` into a control does no enabled check, and `replace` does not check the secure subrole again. D5 puts the enabled check on `press` only (`6-design.md:448`).
  - A late path 1 write, and no U+00A0 map in the selected-text check. D7 requires an exact match, E1 saw no late path 1 write, and `original` is the app's own text.
  - Exactly 100 controls cuts the list. D12 and the plan say a stop at 100 controls sets `listCut`.
  - The selection is read in full before the limit check. D6 trims before it checks the limit.
  - Stop during capture still sends the request. This is unchanged from `17b0febe:Sources/Wield/Panel/ChatViewModel.swift:66`.
  - The screenshot is stale after a run (D11 Risk, `6-design.md:582`).
  - Esc closes the panel in `stopping` (`6-design.md:149`).
  - The same-window rule and the nil-window sentence (`6-design.md:210` in the plan step, and D5).

Agreement between vendors did not change the verdict.

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] Website usage text omits the new Esc behavior and actions
- **What changed:** While a run is active, Esc stops the run, and a second Esc closes the panel. The panel also gains Run, Cancel, Stop, and Continue controls, and Wield can edit, click, and type.
- **Current docs:** `site/index.html:217` says "Press Esc to close the chat." `README.md` and `CHANGELOG.md` cover the new behavior. I did not read the rest of the page. The site is a separate public surface.
- **What's needed:** Check whether the site claims Wield only reads and answers. If it does, say it can act after the user clicks Run. Also qualify the Esc line, because Esc now stops a run first.
- **Suggested location:** `site/index.html` near line 217.

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 1     |

### Documentation that is still accurate
- `README.md`: the permissions, usage steps 5-8, the `<wield_actions>` design note, the Run-gate rules, the known limits, and the Status section all match the code. The Run, Cancel, Stop, and Continue buttons and the ⌘Return shortcut exist in `Sources/Wield/Panel/ChatView.swift:251-264`.
- `CHANGELOG.md`: `## [Unreleased]` has entries for edit, click, and type, as `AGENTS.md` requires.
- `AGENTS.md`: the new rule "Wield never acts on another app until the user clicks Run" is consistent with the README.
- `Sources/Wield/Settings/SettingsView.swift:38`: the Accessibility description is updated to match the README.

### ux-reviewer

## UX Review

### Project Type
UI (native macOS menu-bar app, AppKit and SwiftUI). I did not exercise the UI. The app was not launched.

### Environment
- Start command: `make run` (not run)
- Server URL: none. The app bundles its own logic, so there is no Metro and no dev server.
- Startup time: not measured
- Build: `swift build` finished with "Build complete!" on `970878d`.
- Tests: `swift test` ran 74 tests in 17 suites and all passed. Those include the new `ActionTests` and the `PromptAndTextTests` additions.
- Why I did not launch: `make run` calls `make stop`, which runs `pkill -x Wield`. Pid 48148, `.../hungry-wescoff-b5625c/build/Wield.app`, belongs to another session, and the dispatch told me not to quit it. I did not run `make run`, `make stop` or `make app`, and I changed no worktree file.

### Results

#### Working
- The branch builds, and all 74 unit tests pass. Those cover action parsing, scoping, run phases, chunking and stop behavior in `Sources/WieldCore/Actions.swift`.
- Code reading of `Sources/Wield/Panel/ChatViewModel.swift` matches the acceptance signals in `1-task.md`:
  - `ActionReply.steps(in:scope:)` turns a reply into proposed steps. A reply with no actions stays a plain text answer.
  - Steps wait as `proposed` until the user presses Run. This is the human check.
  - Sending a new message dismisses proposals the user has not run.
  - Stop works through `stop()`. It cancels the run, and Esc is registered as a hotkey only while a run is active. It is released when the run ends.
  - A run is blocked with `Permissions.accessibilityNeededToAct` when Accessibility is not granted.
  - A run that needs a second approval pauses in the `waiting` phase. Continue starts the next chunk.
  - `ChatViewModel` runs actions through `reader.run`, and `ElementReader` keeps the Accessibility work on its own queue. This is in the diff but I did not check it.

#### Broken
- Nothing observed. No live run was possible, so none of the following is tested:
  - editing text in place in a native field, a text editor and a web form
  - clicking a control in a web page and typing a reply
  - the Run, Stop, Esc and Continue flows in the chat panel
  - the rule that the chat panel never activates Wield
  - prompt-injection behavior against real on-screen content

#### Could Improve
- Run the live checks above in a session with no other Wield process. Use `make run`, then `make stop`, and capture screenshots of the proposal, running, stopped and summary states in `ChatView`.
- I wrote no `screenshots/` directory or `manifest.md`. The branch changes the UI (`ChatView.swift` and `ChatPanel.swift`), so a capture is due. The dispatch forbids file changes, and the native capture path needs a launched app. `team-pr` should run capture itself. If the manifest is needed, it would be `status: partial` with the reason "app not launched, a foreign Wield process (pid 48148) was running".
- The app needs a granted Accessibility permission and live target apps to test the action flows. Unit tests do not cover real Accessibility calls in `ElementReader.swift`, which grew by about 770 lines. A manual pass through at least three target types matters most there.

### Summary
The branch builds and passes all 74 unit tests, and the code reading fits the intended flow, but I could not run the live app, so the real-app behavior is untested.

### verifier

## Verification Report

Revision: 970878d8ba13f7dd6ec7e7d5c61353eecde97c96 (worktree `heuristic-elgamal-388abe`, branch `claude/heuristic-elgamal-388abe`). Environment: macOS, Darwin 25.6.0, Swift toolchain via `swift build` and `swift test`.

| Check     | Command        | Result | Time  |
|-----------|----------------|--------|-------|
| Format    | none configured | SKIP   | -     |
| Lint      | none configured | SKIP   | -     |
| Typecheck | none separate (compiled by `swift build`) | SKIP   | -     |
| Build     | `swift build`  | PASS   | 3s    |
| Test      | `make test` (`swift test`) | PASS   | 3s    |

Build: exit 0, `Build complete!`. Log: `/private/tmp/claude-501/s/459334387985/scratchpad/build.log`.

Test: exit 0. 74 tests in 17 suites passed, 0 failed. Log: `/private/tmp/claude-501/s/459334387985/scratchpad/test.log`.

Acceptance tests named in `8-plan.md` ran and passed:
- ActionReplyTests: `readsAReplaceBlockOrSaysWhyItCannot`, `pressNeedsAControlTheCardNamesAlone`, `typeAddsTextOnlyWhereTheCardSays`
- WriteVerdictTests: `acceptsOnlyTheApprovedChangeToTheWholeField`
- ActionRunTests: `summaryStatesHowFarTheRunGot`, `stopEndsTheRunAfterTheStepInFlight`, `pressAfterRunTimeTypingWaitsForContinue`, `historyNoteTellsTheModelWhatRan`
- EditRangeTests: `paragraphCoversTheWholeParagraphAroundThePointer`, `afterWriteFollowsTheTextWieldWrote`
- TextFlatteningTests: `trimmedRangeMovesTheStartInUTF16Units`
- ActionWordingTests: `replaceLineShowsTheStartOfTheReplacedText`, `typeLineNamesWhereTheTextGoes`, `pressLineNamesTheControlByItsKindAndLabel` (9 cases)
- PromptComposerTests: `describeListsWhatWieldCanActOn`, `pointedTextCannotCloseItsOwnTag`, `systemPromptWithoutContextIsOnlyTheInstructions`, `contextIsListedAndWrappedAsUntrustedContent`, `imageLocationIsStated`
- OpenAICompatibleConnectionTests: `contextGoesInTheSystemMessage`

### Skipped
- **Format** — no format config (`.swift-format`, etc.) in the repo.
- **Lint** — no lint config (`.swiftlint.yml`, etc.) in the repo.
- **Typecheck** — no separate typecheck target; `swift build` compiles all targets.
- **Runtime UI checks** — not run. `make run` and `make stop` are forbidden in this session (they would quit Wield pid 48148). The acceptance claims about in-app behavior (edit in place in a live app, click a web reply button, Stop/Esc, typing, follow-up edits) were not exercised on the UI surface. Unavailable: environment gap.
- **Production bundle (`make app` / `scripts/bundle.sh`)** — not run. It needs a signing identity and deletes `build/Wield.app`; not needed for the configured `make test` gate.

### Notes
- Verdict logic: PASS requires every acceptance claim exercised on its surface. The UI claims were not, so the playbook's verdict would be UNKNOWN (unavailable tooling). This report format allows only PASS or FAIL, so the verdict below is FAIL for that reason. No detected check failed.
- Intermittent: none. Each check ran once.

### Verdict: FAIL
