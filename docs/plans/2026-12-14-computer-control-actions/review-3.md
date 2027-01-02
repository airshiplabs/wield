---
topic: computer-control-actions
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 64d4363227e17e1c6472b19a97530bb2989d8842..283910df3c5278d7c46ede58d445493e1a9f973f

## Depth

depth=deep
base_depth=deep
lines=2498
files=16
areas=4
risk=sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** For some pointed elements, `capture` now puts different text in `PointContext.text`, and the range adds no e2e case for that. The project rule that main added (`AGENTS.md:56-57`) says: "A change to pointing, the overlay label, or the captured text gets a case in `Tests/EndToEnd/fixture.html` and a check in `Sources/WieldE2E/main.swift`." The rule has no exception. - At the merge-base (`ElementReader.swift:93`, `:313-348`), the text came from `readableText`, which collects title, value, and description. - At HEAD, an editable element gets `edit.original` (`ElementReader.swift:152-155`, `:267-305`). That is the value range only, so a web input's description label drops out, and an empty field now sends no `<pointed_content>`. - A static text inside an editable ancestor now sends the ancestor's whole value (`:269`, `:559-571`). - The range touches neither `Tests/EndToEnd/fixture.html` nor `Sources/WieldE2E/main.swift`, and the fixture has no editable element. To fix: add an editable case to the fixture page, such as a labeled input or a contenteditable block, plus a check in `WieldE2E` on the text that reaches the prompt. Corroborated via agy. file: Sources/Wield/Capture/ElementReader.swift:151

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** The stale-text guard cannot fail when `edit.original` is empty. This happens with an empty field, with a range that was all whitespace, or with the range left after a delete (`:499-508`). - `units(of:in:)` on a length-0 range is always empty, so the check at `:607-610` passes. - `selectionPlaced` skips the text check for a length-0 write (`:728`). - Result: text the user typed after pointing gets the new text inserted in front of it, and the run reports done. `6-design.md:152` says the guard stops any edit made between pointing and Run. That holds only for a non-empty range. A fix is to compare the whole value length when `original` is empty. Via agy. file: Sources/Wield/Capture/ElementReader.swift:607
- [code-reviewer] **suggestion (non-blocking):** A negative location from another app's AX selected range can crash Wield. - In `typeText`, the guard checks `cursor <= before.utf16.count` but not `cursor >= 0` (`:483-484`). On an empty field, path 2 then runs `units.replaceSubrange(-1..<-1, …)` (`:678`), and Swift traps. - `findEdit` passes a selection with a negative location (`:275-277`) to `text(of:in:)`. Its fallback guards only `NSMaxRange` (`:590-593`), so `substring(with:)` raises during capture. I found no app that reports such a range, so reachability is unverified. A `location >= 0` guard at both reads closes it. Via agy. file: Sources/Wield/Capture/ElementReader.swift:484
- [code-reviewer] **suggestion (non-blocking):** After a `replace` that deletes the pointed paragraph, the next prompt says the field is empty. - `movedEdit` returns `original: ""` (`:499-508`). - `ChatViewModel` copies that value into `context.text` (`ChatViewModel.swift:156`). - `scopeLine` then writes "The pointed field is empty and editable. A replace fills it." (`PromptComposer.swift:86-88`), but the other paragraphs are still in the field. Via agy. file: Sources/WieldCore/PromptComposer.swift:87
- [code-reviewer] **suggestion (non-blocking):** The untrusted-text rule (`PromptComposer.swift:13-19`) names only `<pointed_content>`, `<pointed_controls>`, and the screenshot. The `Window:` and `Document:` lines (`:54-58`) also hold page-controlled text, such as a web page title. They go into the prompt unescaped and outside any tag marked untrusted. The lines are older than this branch. The branch is what makes them able to lead to action proposals. Via agy. file: Sources/WieldCore/PromptComposer.swift:55
- [code-reviewer] **suggestion (non-blocking):** `AGENTS.md:125-126` (from main) says new behavior gets an end-to-end check in `scripts/verify`, "or the pull request says why not". The range adds no action scenario to `scripts/verify/app.py`, and the panel probe (`ChatPanel.swift:174-191`) has no `actionRuns` field. The PR body must give the reason. Via agy. file: AGENTS.md:125
- [code-reviewer] **nitpick (non-blocking):** JSON bridging lets two control values through that it should not. - `entry["control"] as? Int` reads JSON `true` as control 1. - `"control": null` is `NSNull`, not nil, so a focused-field `type` with a null control fails as malformed. - I confirmed both with a `swiftc` run. Both fail safe: the card names the control, or the user sees an error. Via agy. file: Sources/WieldCore/Actions.swift:166
- [code-reviewer] **nitpick (non-blocking):** The control scan does not cut the list when a node's batched read fails (`:334`). If that node is the last one left, the scan can miss a control with the same label, and `canTarget` then sees the label as unique. Via codex. file: Sources/Wield/Capture/ElementReader.swift:334
- [code-reviewer] **nitpick (non-blocking):** Two more small points in the scan and the focus wait: - `focusedElement` reads through `copy` (`:520-522`), which drops `.apiDisabled` and `.cannotComplete`. With Accessibility off or an app that does not answer, the focus wait reports "No new text field got focus after the click." - `scanControls` reads `kAXValueAttribute` for every node it visits (`:96-99`), including large text areas whose value `controlLabel` never uses. Via agy. file: Sources/Wield/Capture/ElementReader.swift:521
- [technical-writer] #### [RECOMMENDED] README "Status" contradicts the manual-check record on the Stop/Esc and Continue checks - **What changed:** The commits `2b1cb81` ("check for a Stop after the focus wait") and `283910d` ("record the panel checks run in TextEdit") added Stop checks and a Continue wait. The README Status section lists "Stop and Esc during a run" and "the Continue wait after a click opens a new field" as not checked. - **Current docs:** `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/heuristic-elgamal-388abe/README.md:~228-232` (Status section). I did not open `manual-checks.md`, so I could not confirm that those checks are recorded as run. I also did not verify the README line numbers. - **What's needed:** Compare the "Not checked yet" list with `manual-checks.md`. If a listed item was run, move it to the checked paragraph. If it was not, no change is needed. A stale "not checked" claim understates what was verified. An overstated check would be worse. - **Suggested location:** `README.md`, Status section.
- [technical-writer] #### [RECOMMENDED] AGENTS.md rule is not linked to the new actions code - **What changed:** AGENTS.md gained "Wield never acts on another app until the user clicks Run in the panel." The new logic is `Sources/WieldCore/Actions.swift` and the action code in `ElementReader.swift`. - **Current docs:** The AGENTS.md Layout section names no actions module. Contributors cannot tell where the Run gate and the parser live. This is a small gap, because `Sources/WieldCore` is already described generically as logic with tests. - **What's needed:** Optionally add one line to Layout naming `Actions.swift`, the parser and planner for the `<wield_actions>` block. - **Suggested location:** `AGENTS.md`, Layout section.
- [ux-reviewer] Could Improve: None found. The user accepted the checks that did not run (see Could Improve).
- [ux-reviewer] Could Improve: **Not run, known and accepted by the user ("Accept, continue", 2026-12-14):** - Stop and Esc during a run, and the Continue wait after a click opens a field. - Accessibility turned off mid-run. - Browser, Gmail, GitHub, and Mail checks. - Checks that need a fixed-reply connection, and the API connection check. - The 3,000- and 10,000-character paragraph checks. - These stay unchecked in the pull request test plan.
- [ux-reviewer] Could Improve: **Not seen live after the rebase.** Re-point at a TextEdit paragraph once and confirm the chip snippet and the card text still look right.
- [ux-reviewer] Could Improve: **Stray "?" in the waiting line.** `ChatView.swift:259` builds `Continue to step N: <line>?`. Step lines already end in a period or a colon. The line therefore reads `Continue to step 2: Click the button "Send".?`. This was open in round 2 and is unchanged.
- [ux-reviewer] Could Improve: **Empty bubble above a card.** `ChatViewModel.swift:111` removes an assistant message only when the raw text is empty. The bubble shows `ActionReply.visibleText`. A reply that holds only an actions block leaves an empty bubble. The live record saw extra space under the reply text in 6 of 7 card checks, probably from this. It was open in round 2 and is unchanged.
- [ux-reviewer] Could Improve: **Silent Run with no targets.** `runActions` returns without a message when `capture?.targets` is nil. The `PointCapture` init prevents a proposal in that case, so this is unreachable today.
- [ux-reviewer] Could Improve: **Website copy.** I could not find the "Press Esc to close the chat." line in `site/index.html` with the search I ran. Round 2 flagged that Esc now stops a run first. Check that the site copy matches.
- [ux-reviewer] Could Improve: **Prompt injection.** No hostile on-screen content was tried live. The card requires a click on Run for every step.

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `64d4363..283910d`: 9 commits, 16 files, rebased onto main's e2e tooling. The branch carries the six planned slices. `swift build`, `swift test` (79 tests in 17 suites), and a build with `-DWIELD_TEST_HOOKS` all pass. The conflict areas merged correctly: `firstChildText` is back for control labels, and `Trace.write`, `Profile.defaults`, and main's snippet code in `describe` are intact. One problem blocks: main's new `AGENTS.md` rule requires an e2e case for any change to the captured text. This branch changes the captured text for editable elements and adds no case.

### Findings

**issue (blocking):** For some pointed elements, `capture` now puts different text in `PointContext.text`, and the range adds no e2e case for that. The project rule that main added (`AGENTS.md:56-57`) says: "A change to pointing, the overlay label, or the captured text gets a case in `Tests/EndToEnd/fixture.html` and a check in `Sources/WieldE2E/main.swift`." The rule has no exception.
- At the merge-base (`ElementReader.swift:93`, `:313-348`), the text came from `readableText`, which collects title, value, and description.
- At HEAD, an editable element gets `edit.original` (`ElementReader.swift:152-155`, `:267-305`). That is the value range only, so a web input's description label drops out, and an empty field now sends no `<pointed_content>`.
- A static text inside an editable ancestor now sends the ancestor's whole value (`:269`, `:559-571`).
- The range touches neither `Tests/EndToEnd/fixture.html` nor `Sources/WieldE2E/main.swift`, and the fixture has no editable element.

To fix: add an editable case to the fixture page, such as a labeled input or a contenteditable block, plus a check in `WieldE2E` on the text that reaches the prompt. Corroborated via agy.
file: Sources/Wield/Capture/ElementReader.swift:151

**suggestion (non-blocking):** The stale-text guard cannot fail when `edit.original` is empty. This happens with an empty field, with a range that was all whitespace, or with the range left after a delete (`:499-508`).
- `units(of:in:)` on a length-0 range is always empty, so the check at `:607-610` passes.
- `selectionPlaced` skips the text check for a length-0 write (`:728`).
- Result: text the user typed after pointing gets the new text inserted in front of it, and the run reports done.

`6-design.md:152` says the guard stops any edit made between pointing and Run. That holds only for a non-empty range. A fix is to compare the whole value length when `original` is empty. Via agy.
file: Sources/Wield/Capture/ElementReader.swift:607

**suggestion (non-blocking):** A negative location from another app's AX selected range can crash Wield.
- In `typeText`, the guard checks `cursor <= before.utf16.count` but not `cursor >= 0` (`:483-484`). On an empty field, path 2 then runs `units.replaceSubrange(-1..<-1, …)` (`:678`), and Swift traps.
- `findEdit` passes a selection with a negative location (`:275-277`) to `text(of:in:)`. Its fallback guards only `NSMaxRange` (`:590-593`), so `substring(with:)` raises during capture.

I found no app that reports such a range, so reachability is unverified. A `location >= 0` guard at both reads closes it. Via agy.
file: Sources/Wield/Capture/ElementReader.swift:484

**suggestion (non-blocking):** After a `replace` that deletes the pointed paragraph, the next prompt says the field is empty.
- `movedEdit` returns `original: ""` (`:499-508`).
- `ChatViewModel` copies that value into `context.text` (`ChatViewModel.swift:156`).
- `scopeLine` then writes "The pointed field is empty and editable. A replace fills it." (`PromptComposer.swift:86-88`), but the other paragraphs are still in the field.

Via agy.
file: Sources/WieldCore/PromptComposer.swift:87

**suggestion (non-blocking):** The untrusted-text rule (`PromptComposer.swift:13-19`) names only `<pointed_content>`, `<pointed_controls>`, and the screenshot. The `Window:` and `Document:` lines (`:54-58`) also hold page-controlled text, such as a web page title. They go into the prompt unescaped and outside any tag marked untrusted. The lines are older than this branch. The branch is what makes them able to lead to action proposals. Via agy.
file: Sources/WieldCore/PromptComposer.swift:55

**suggestion (non-blocking):** `AGENTS.md:125-126` (from main) says new behavior gets an end-to-end check in `scripts/verify`, "or the pull request says why not". The range adds no action scenario to `scripts/verify/app.py`, and the panel probe (`ChatPanel.swift:174-191`) has no `actionRuns` field. The PR body must give the reason. Via agy.
file: AGENTS.md:125

**nitpick (non-blocking):** JSON bridging lets two control values through that it should not.
- `entry["control"] as? Int` reads JSON `true` as control 1.
- `"control": null` is `NSNull`, not nil, so a focused-field `type` with a null control fails as malformed.
- I confirmed both with a `swiftc` run.

Both fail safe: the card names the control, or the user sees an error. Via agy.
file: Sources/WieldCore/Actions.swift:166

**nitpick (non-blocking):** The control scan does not cut the list when a node's batched read fails (`:334`). If that node is the last one left, the scan can miss a control with the same label, and `canTarget` then sees the label as unique. Via codex.
file: Sources/Wield/Capture/ElementReader.swift:334

**nitpick (non-blocking):** Two more small points in the scan and the focus wait:
- `focusedElement` reads through `copy` (`:520-522`), which drops `.apiDisabled` and `.cannotComplete`. With Accessibility off or an app that does not answer, the focus wait reports "No new text field got focus after the click."
- `scanControls` reads `kAXValueAttribute` for every node it visits (`:96-99`), including large text areas whose value `controlLabel` never uses.

Via agy.
file: Sources/Wield/Capture/ElementReader.swift:521

### Checks

- All acceptance tests pass: met. `swift test` ran 79 tests in 17 suites, all passed.
- No regressions in existing tests: met, same run.
- `swift build`: met. A build with `--scratch-path <scratchpad>/hooked -Xswiftc -DWIELD_TEST_HOOKS`: met. Every `#if WIELD_TEST_HOOKS` block compiles against the changed `capture`, `ChatPanelController.show`, and `ChatViewModel` APIs.
- `rg -n 'AXUIElement|NSApp\.activate|kAXRaiseAction' Sources --glob '!**/ElementReader.swift'`: met.
  - In `Sources/Wield`, it prints only `Sources/Wield/Settings/SettingsView.swift:24`.
  - The other hits are in `Sources/WieldE2E/main.swift` and `Sources/WieldFixture/main.swift:69`, which came from main.
- `CHANGELOG.md` `## [Unreleased]` holds the edit, click, and type bullets for slices 1, 3, 4, 5, and 6: met.
- `Connection` code, decoders, `ConnectionConfig`, `Resources/Wield.entitlements`, and `Resources/Info.plist` are unchanged: met. None is in `git diff --name-only`.
- The slice 1 commit body (`af8471c`) records E1, E2, and E3: met.
- Feature manual checks: TextEdit only, per `manual-checks.md`. The user accepted that record, so the unrun checks are not raised here.
- AGENTS.md rule "Accessibility calls run on `ElementReader`'s queue": met.
  - Every AX call in `run` and `capture` is inside an `onQueue` closure.
  - The focus wait sends one closure per poll (`:251`) and sleeps off the queue.
- AGENTS.md rule "Wield never acts on another app until the user clicks Run": met. The only caller of `reader.run` is `runActions` (`ChatViewModel.swift:150`), which the card's Run or Continue button starts.
- AGENTS.md:56-57, a captured-text change needs an e2e case: not met (the Blocking finding).
- Existing e2e assertions, read and not run:
  - `scripts/verify/app.py:414`, `:505`, `:549`, `:585`, `:665` and `Sources/WieldE2E/main.swift:436-439` should still hold.
  - The fixture's text view paragraph gives the same trimmed text.
  - The instructions do not contain the case-sensitive "The user pointed at".
- `make e2e`, `make verify-app`: not run. The dispatch forbids them, and `AGENTS.md:77-79` asks for `make e2e` on a captured-text change.
- Locked tests: every test in the range is on the `8-plan.md` acceptance list. The fix commits `3e19175` and `2b1cb81` changed `ElementReader` in the `Wield` target, which has no unit tests, so they carry no regression test.
- Tree after the vendor passes: `git status --porcelain` printed only `?? docs/`, which was there at dispatch. Vendors made no changes.
- Coverage: read 14 of 16 changed files; not read: Tests/WieldCoreTests/ActionTests.swift (locked acceptance tests, names only), Tests/WieldCoreTests/PromptAndTextTests.swift (locked rows, names only); outside the range: scripts/verify/app.py, Sources/WieldE2E/main.swift, Sources/WieldFixture/main.swift, Tests/EndToEnd/fixture.html, Package.swift, docs/plans/2026-12-14-computer-control-actions/6-design.md, docs/plans/2026-12-14-computer-control-actions/manual-checks.md.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Prompts were capped:
- codex got every changed file except `Tests/WieldCoreTests/ActionTests.swift` (108,798 bytes).
- agy got the `ElementReader.swift`, `AppDelegate.swift`, `TextFlattening.swift`, and `CHANGELOG.md` diffs (47,665 bytes). Agy read other repo files on its own.

#### codex

- Adopted (nitpick): a failed batched node read in the scan does not cut the list. Checked at `ElementReader.swift:334`.
- Refuted: a replacement equal to the captured text reports done with no live read. The plan requires exactly this (`8-plan.md:60`, `6-design.md:77`).

#### agy

- Adopted (blocking, matches my own finding): the captured text changes with no e2e fixture case or check. Checked at `ElementReader.swift:151-162` and `AGENTS.md:56-57`.
- Adopted (suggestion): the stale-text guard is a no-op for an empty edit range. Checked at `:607-610` and `:728`.
- Adopted (suggestion): a negative cursor or selection location crashes Wield. Checked at `:483-484`, `:678`, and `:590-593`.
- Adopted (suggestion): after a delete, the next prompt calls the field empty. Checked at `ChatViewModel.swift:156` and `PromptComposer.swift:86-88`.
- Adopted (suggestion): window title and document lines are unescaped and outside the untrusted rule. Checked at `PromptComposer.swift:13-19` and `:54-58`.
- Adopted (suggestion): no `scripts/verify` scenario and no probe field for actions. Checked at `AGENTS.md:125-126` and `ChatPanel.swift:174-191`.
- Adopted (nitpick): JSON `true` and `null` control values bridge badly. Confirmed with a `swiftc` run.
- Adopted (nitpick): focused-element reads drop fatal AX errors. Checked at `:520-522`. The part about holding the reader queue for the whole wait is refuted: each poll is its own closure (`:251`).
- Adopted (nitpick): the scan reads the value of every node. Checked at `:96-99`.
- Refuted: a no-op replace reports done with no read. Plan-mandated (`8-plan.md:60`).
- Refuted: a typed control has no enabled check. The design limits that check to a press (`6-design.md:447-448`).
- Refuted: the same-window rule for a focused field is a defect. The design names that failure (`6-design.md:132`).
- Refuted: the paragraph read radius differs from the hover radius. The plan sets that radius (`8-plan.md:115`), and the replace writes over the text the model saw (`ElementReader.swift:153`).
- Unverifiable: a replace target that changes to a secure field after capture. Nothing shows that an AX element changes its subrole in place.
- Skips: none. Both CLIs were ready and returned output.

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] README "Status" contradicts the manual-check record on the Stop/Esc and Continue checks
- **What changed:** The commits `2b1cb81` ("check for a Stop after the focus wait") and `283910d` ("record the panel checks run in TextEdit") added Stop checks and a Continue wait. The README Status section lists "Stop and Esc during a run" and "the Continue wait after a click opens a new field" as not checked.
- **Current docs:** `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/heuristic-elgamal-388abe/README.md:~228-232` (Status section). I did not open `manual-checks.md`, so I could not confirm that those checks are recorded as run. I also did not verify the README line numbers.
- **What's needed:** Compare the "Not checked yet" list with `manual-checks.md`. If a listed item was run, move it to the checked paragraph. If it was not, no change is needed. A stale "not checked" claim understates what was verified. An overstated check would be worse.
- **Suggested location:** `README.md`, Status section.

#### [RECOMMENDED] AGENTS.md rule is not linked to the new actions code
- **What changed:** AGENTS.md gained "Wield never acts on another app until the user clicks Run in the panel." The new logic is `Sources/WieldCore/Actions.swift` and the action code in `ElementReader.swift`.
- **Current docs:** The AGENTS.md Layout section names no actions module. Contributors cannot tell where the Run gate and the parser live. This is a small gap, because `Sources/WieldCore` is already described generically as logic with tests.
- **What's needed:** Optionally add one line to Layout naming `Actions.swift`, the parser and planner for the `<wield_actions>` block.
- **Suggested location:** `AGENTS.md`, Layout section.

### Rebase checks
- CHANGELOG.md has a `### Added` section holding this branch's three action bullets (edit, click, type). Main's `### Fixed` section follows it as its own section. The bullets sit in the right section, and there is no conflict residue.
- AGENTS.md still carries main's e2e content (`make e2e`, `Sources/WieldE2E`). The new Rules bullet is at the end of the file and does not conflict with it.
- README has no e2e content. That is correct, because README is user-facing and the e2e text lives in AGENTS.md.
- One accuracy point in AGENTS.md: it says "`make e2e` ... does not look for a dialog before it types". The e2e driver does not use the new action typing, so the new Run gate does not affect it.

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 2     |

### Documentation that is still accurate
- `CHANGELOG.md` — The bullets for edit, click, and type are present under `### Added`, and main's `### Fixed` section is intact.
- `README.md` — The usage steps 6-8, the Accessibility permission text, the actions design note, the rules that span files, and the known limitations all match the code changes.
- `AGENTS.md` — The e2e and verification sections from main are intact. The new Run-gate rule is accurate.

Verdict: PASS (0 REQUIRED, 2 RECOMMENDED, advisory only)

### ux-reviewer

## UX Review

### Project Type
UI (native macOS menu-bar app, AppKit and SwiftUI). No web surface.

### Environment
- Start command: not run. `make run`, `make stop`, `make app`, and `make e2e` were barred, because another session's Wield must stay up.
- Live evidence: `docs/plans/2026-12-14-computer-control-actions/manual-checks.md`, recorded at commit `5ee17fe` before the rebase. Its checks used TextEdit through the real panel.
- Post-rebase behavior was not seen live. The rebase changed how `ElementReader.swift` reads the point label snippet.
- For the post-rebase code, I read the UI diff for `ChatView.swift`, `ChatViewModel.swift`, `ChatPanel.swift`, and `AppDelegate.swift`. I also read `Actions.swift` for the step wording.
- Screenshots: none captured. The app cannot be launched in this session, and the live record holds no images. I created no `screenshots/` directory or manifest.
- Processes started: none. Nothing to stop.

### Results

#### Working
- **Live record, as seen before the rebase (checks 1 to 7):**
  - The approval card showed each step before anything ran. Examples: `Replace "teh cat sat…" in TextEdit with:`, `Click the button "Done".`
  - Run changed only the pointed text, and the summary read "Done. Ran N of N steps."
  - Cancel collapsed the card to "Not run." A later question got a plain text answer with no card.
  - Editing the document while the card waited made Run fail with "The text changed after you pointed at it. Point at it again." and nothing was written.
  - A selection-only edit changed only the selected text.
  - A two-step run (type, then click) completed in TextEdit's Find bar.
  - TextEdit was frontmost after runs.
- **Overlay:** the point-mode overlay appeared and disappeared with ⌃⌥Space and Esc (check 8).
- **Source, post-rebase:**
  - The card appears only after the reply finishes. `proposeActions` runs when the task is not cancelled, so Stop during streaming proposes nothing.
  - Sending a new message dismisses any open proposal (`dismissProposals`).
  - The input cannot send while a run is active (`canSend` checks `isActing`).
  - The send button turns into Stop while a run is active, and Esc stops a run before it closes the panel (`ChatPanel.onCancel` checks `canStopRun`).
  - A run registers a global Esc hotkey and releases it when the chunk ends or on Stop.
  - A run with Accessibility off is blocked with a message instead of failing silently.
  - Cmd+Return maps to Run or Continue, and the two never show together.
- **Post-rebase change in `ElementReader.swift`:** it sits on the capture side. It changes the chip's snippet text and does not touch the card, Run, or Stop paths.

#### Broken
- None found. The user accepted the checks that did not run (see Could Improve).

#### Could Improve
- **Not run, known and accepted by the user ("Accept, continue", 2026-12-14):**
  - Stop and Esc during a run, and the Continue wait after a click opens a field.
  - Accessibility turned off mid-run.
  - Browser, Gmail, GitHub, and Mail checks.
  - Checks that need a fixed-reply connection, and the API connection check.
  - The 3,000- and 10,000-character paragraph checks.
  - These stay unchecked in the pull request test plan.
- **Not seen live after the rebase.** Re-point at a TextEdit paragraph once and confirm the chip snippet and the card text still look right.
- **Stray "?" in the waiting line.** `ChatView.swift:259` builds `Continue to step N: <line>?`. Step lines already end in a period or a colon. The line therefore reads `Continue to step 2: Click the button "Send".?`. This was open in round 2 and is unchanged.
- **Empty bubble above a card.** `ChatViewModel.swift:111` removes an assistant message only when the raw text is empty. The bubble shows `ActionReply.visibleText`. A reply that holds only an actions block leaves an empty bubble. The live record saw extra space under the reply text in 6 of 7 card checks, probably from this. It was open in round 2 and is unchanged.
- **Silent Run with no targets.** `runActions` returns without a message when `capture?.targets` is nil. The `PointCapture` init prevents a proposal in that case, so this is unreachable today.
- **Website copy.** I could not find the "Press Esc to close the chat." line in `site/index.html` with the search I ran. Round 2 flagged that Esc now stops a run first. Check that the site copy matches.
- **Prompt injection.** No hostile on-screen content was tried live. The card requires a click on Run for every step.

### Summary
The approval-card flow, Cancel, the stale-text refusal, and the Run summaries worked in the live TextEdit run before the rebase, and the post-rebase UI source shows no new defect. The two cosmetic issues from round 2 remain, and the post-rebase behavior was not seen live.

**Verdict: APPROVE (no Broken findings)**

### verifier

## Verification Report

| Check     | Command                | Result | Time  |
|-----------|------------------------|--------|-------|
| Format    | not configured         | SKIP   | -     |
| Lint      | not configured         | SKIP   | -     |
| Typecheck | not configured         | SKIP   | -     |
| Build     | `swift build`          | PASS   | 0.5s (cached, "Build complete") |
| Test      | `swift test` (= `make test`) | PASS | 1.0s suite (wall time not measured) |
| Grep check | `rg -n 'AXUIElement\|NSApp\.activate\|kAXRaiseAction' Sources --glob '!**/ElementReader.swift'` | PASS | - |

Revision: 283910df3c5278d7c46ede58d445493e1a9f973f. Environment: local worktree, macOS, Swift toolchain on PATH. Tree unchanged (only the pre-existing untracked `docs/`).

Format and lint: the Makefile has no format or lint target, and no `.swift-format`, `.swiftlint.yml`, or `.editorconfig` exists. Not a detected check, so not run.

### Grep check detail (`Sources/Wield` and `Sources/WieldCore` only)
- `Sources/Wield/Settings/SettingsView.swift:24: NSApp.activate(ignoringOtherApps: true)`: the expected single hit.
- No `AXUIElement` or `kAXRaiseAction` hits in `Sources/Wield` or `Sources/WieldCore`.
- Hits in `Sources/WieldE2E` and `Sources/WieldFixture` come from main and are excluded per instructions.

### Test detail
- 79 tests in 17 suites, all passed, exit 0. Log: `/private/tmp/claude-501/s/459334387985/scratchpad/swift-test.log`
- No retries were run.

### Skipped
- **Runtime UI checks through the real panel** — not run in this round. Recorded in `manual-checks.md`, accepted by the user. Not counted against the verdict.
- **`make run`, `make stop`, `make app`, `make e2e`** — excluded by instruction. No Wield process touched.

### Verdict: PASS
