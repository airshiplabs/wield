---
topic: computer-control-actions
date: 2026-12-14
phase: review
verdict: PASS
---

## Scope

home: 17b0febe233e1a5962884c69782bfbb040dd998c..3f32748f4fe4ef9474a3c6daac15b6eab9284651

## Depth

depth=deep
base_depth=deep
lines=2493
files=16
areas=4
risk=sensitive-path

## Tier sort

### Blocking

None.

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** An edit range of length 0 makes two checks pass for any field value: the stale-text guard (`:603-606`) and the new held-text check in `movedEdit` (`:493`). Wield gets a length-0 range in two cases: - The field was empty at capture (`:286-288`). - The text was only whitespace and trimmed to nothing (`:292`). `units(of:in:)` then returns an empty slice, and an empty slice equals `""`. `selectionPlaced` also skips its text check for a length-0 write (`:724`). Example: the field is empty at capture, and the user types "abc" before clicking Run. A `replace` with "hello" gives "helloabc" and reports Done. `6-design.md:75` says a `replace` fills an empty field, so the user expects "hello" or the stale-text refusal. The fix keeps the user's text, so this is a wrong result, not lost data. Fix: when `edit.original` is empty and the range covers the whole value, require `before` to be empty as well. Via agy. file: Sources/Wield/Capture/ElementReader.swift:604
- [code-reviewer] **suggestion (non-blocking):** Neither round-2 fix has a test that fails on the old code. The held-text check and the length check in `movedEdit` work only on UTF-16 units and `NSRange`. Only the `CFEqual` on the element needs Accessibility. Move that range logic into a pure function next to `EditRange.afterWrite` in WieldCore. Then add test rows for two cases: - A shorter value: "Hello" with edit `{0,5}`, before "", type "x". The result must be nil, not a crash. - A changed value: the text at the edit range differs from the original. The result must leave the edit as it was. This matches the plan's Functional Core checklist item (`8-plan.md:95`, `:245`). file: Sources/Wield/Capture/ElementReader.swift:490
- [code-reviewer] **nitpick (non-blocking):** `readValue` always fails with "<app> does not let Wield read this field, so Wield changed nothing." It also runs after a selected-text write (`:655`) or a value write (`:685`) that the app accepted. If the read after the write fails, the card says nothing changed when the write may have landed. Via agy. file: Sources/Wield/Capture/ElementReader.swift:735
- [code-reviewer] **nitpick (non-blocking):** The parser looks for the block tags with plain string search. Step text that contains the literal open tag gives `moreThanOneList`, and step text that contains the close tag gives `malformed`. Both errors refuse the whole reply, so nothing wrong runs. A user who asks Wield to write about the tag itself gets a refusal. Via codex. file: Sources/WieldCore/Actions.swift:205
- [code-reviewer] **nitpick (non-blocking):** `manual-checks.md:57` says the checks that did not run are listed in the README as not checked. The README lists Stop, Esc, the Continue wait and the API connection. It leaves out three: - Accessibility turned off during a run. - The 3,000- and 10,000-character paragraph checks. - The fixed-reply connection. The pull request test plan must carry these three as unchecked items. file: README.md:228
- [technical-writer] #### [RECOMMENDED] README says the Accessibility write checks were run only by harness, but the Status section also lists "Stop and Esc during a run" only as unchecked - **What changed:** Esc and Stop halt a run between steps. This is a new user-facing behavior, and the changelog and README both document it. - **Current docs:** `README.md` step 5, `CHANGELOG.md` Unreleased. The README Status says this was not checked through the panel. - **What's needed:** Nothing is wrong. The README already discloses the check gap, so this is informational. No edit is needed. - **Suggested location:** none
- [technical-writer] #### [RECOMMENDED] The Settings Accessibility text and the README Permissions text differ - **What changed:** `Sources/Wield/Settings/SettingsView.swift` now says "Lets Wield read the element under your pointer, and act on it when you click Run." `README.md` says "read the text under the pointer, and change it when you click Run." - **Current docs:** The README names only text edits. Clicking controls is also an action, so "change it" understates the README's own step 7. - **What's needed:** Align the README wording with "act on it". This follows the writing standards rule that the same fact should read the same way in each place. - **Suggested location:** `README.md`, Permissions bullet for Accessibility
- [ux-reviewer] Could Improve: None found.
- [ux-reviewer] Could Improve: Not tested live: the Stop and Esc mid-run, the Continue wait after a click opens a field, Accessibility turned off mid-run, the browser, Gmail, GitHub, and Mail checks, and the long-paragraph checks. These are not counted as Broken, per your instruction and the user's recorded "Accept, continue".
- [ux-reviewer] Could Improve: **Waiting line punctuation.** `ChatView.swift:259` builds `Continue to step N: <line>?`, and the step line already ends in a period. It shows `Click the button "Send".?`. This is a round 1 nitpick that is still open.
- [ux-reviewer] Could Improve: **Empty bubble above the card.** `ChatViewModel.swift:111` prunes an assistant message only when `text.isEmpty`. The visible text goes through `ActionReply.visibleText` (`ChatView.swift:219`). A reply that is only an actions block therefore leaves an empty bubble. The live run saw extra space under the reply text in 6 of 7 card checks, which is probably the same cause. This is also a round 1 nitpick that is still open.
- [ux-reviewer] Could Improve: **Prompt-injection behavior.** The approval card gates every step. Nothing hostile was tried against live on-screen content.
- [ux-reviewer] Could Improve: **No screenshots.** See Environment. The proposal, running, stopped, and summary states have no captured images.
- [ux-reviewer] Could Improve: **Website text.** The documentation reviewer noted `site/index.html:217` still says only "Press Esc to close the chat." Esc now stops a run first. I did not re-check this in round 2.

## Reports

### code-reviewer

**Verdict: 💬 COMMENT**

### Summary

I reviewed the full range `17b0febe..3f32748` against `1-task.md` and `8-plan.md`. I looked hardest at the three commits added since round 1: `7f5ec2c`, `5ee17fe` and `3f32748`. Both round-1 code defects are fixed.

- A `type` can no longer crash Wield when the field got shorter after capture.
- A Stop that lands during the last focus poll now stops the run.

The README now matches the manual-check record, and the user accepted the TextEdit-only evidence. No Blocking finding remains. The items below are non-blocking.

### Findings

**suggestion (non-blocking):** An edit range of length 0 makes two checks pass for any field value: the stale-text guard (`:603-606`) and the new held-text check in `movedEdit` (`:493`). Wield gets a length-0 range in two cases:
- The field was empty at capture (`:286-288`).
- The text was only whitespace and trimmed to nothing (`:292`).

`units(of:in:)` then returns an empty slice, and an empty slice equals `""`. `selectionPlaced` also skips its text check for a length-0 write (`:724`).

Example: the field is empty at capture, and the user types "abc" before clicking Run. A `replace` with "hello" gives "helloabc" and reports Done. `6-design.md:75` says a `replace` fills an empty field, so the user expects "hello" or the stale-text refusal. The fix keeps the user's text, so this is a wrong result, not lost data. Fix: when `edit.original` is empty and the range covers the whole value, require `before` to be empty as well. Via agy.
file: Sources/Wield/Capture/ElementReader.swift:604

**suggestion (non-blocking):** Neither round-2 fix has a test that fails on the old code. The held-text check and the length check in `movedEdit` work only on UTF-16 units and `NSRange`. Only the `CFEqual` on the element needs Accessibility. Move that range logic into a pure function next to `EditRange.afterWrite` in WieldCore. Then add test rows for two cases:
- A shorter value: "Hello" with edit `{0,5}`, before "", type "x". The result must be nil, not a crash.
- A changed value: the text at the edit range differs from the original. The result must leave the edit as it was.

This matches the plan's Functional Core checklist item (`8-plan.md:95`, `:245`).
file: Sources/Wield/Capture/ElementReader.swift:490

**nitpick (non-blocking):** `readValue` always fails with "<app> does not let Wield read this field, so Wield changed nothing." It also runs after a selected-text write (`:655`) or a value write (`:685`) that the app accepted. If the read after the write fails, the card says nothing changed when the write may have landed. Via agy.
file: Sources/Wield/Capture/ElementReader.swift:735

**nitpick (non-blocking):** The parser looks for the block tags with plain string search. Step text that contains the literal open tag gives `moreThanOneList`, and step text that contains the close tag gives `malformed`. Both errors refuse the whole reply, so nothing wrong runs. A user who asks Wield to write about the tag itself gets a refusal. Via codex.
file: Sources/WieldCore/Actions.swift:205

**nitpick (non-blocking):** `manual-checks.md:57` says the checks that did not run are listed in the README as not checked. The README lists Stop, Esc, the Continue wait and the API connection. It leaves out three:
- Accessibility turned off during a run.
- The 3,000- and 10,000-character paragraph checks.
- The fixed-reply connection.

The pull request test plan must carry these three as unchecked items.
file: README.md:228

### Checks

- `swift build`: "Build complete!", exit 0.
- `swift test`: 74 tests in 17 suites passed. Met.
- Round-1 blocking issue 1, the crash in `movedEdit` from an old edit range. Fixed by `7f5ec2c`.
  - `movedEdit` keeps the old edit unless the value before the write holds `edit.original` in the edit range. `units(of:in:)` returns nil for an out-of-range edit (`:770`).
  - The moved range is checked against the new value's length before the substring (`:497`).
  - The round-1 example ("Hello", user clears the field, type "x") now returns nil. Met.
- Round-1 blocking issue 2, no Stop check after the focus wait. Fixed by `5ee17fe`.
  - `run` checks `Task.isCancelled` after `.found` and before it sends the `typeAtFocus` closure (`:218-221`). No `await` comes between that check and the send.
  - A cancel during the 20th poll now returns `.cancelled`, not `.timedOut` (`:251`). Met.
- Round-1 blocking issue 3, manual checks. The user accepted the TextEdit evidence (`manual-checks.md:53-58`). The README text at `:224-226` matches checks 1 to 7 in the record. The record does not contradict the code:
  - Check 7 got no Continue, and `needsSecondApproval` waits only after a `type` with no control.
  - Check 4 shows the stale-text guard working.
  - Met by user decision.
- All acceptance tests pass. Met. The locked test files last changed in `8e2d202`, so no locked test was edited.
- No regressions in existing tests. Met.
- `rg -n 'AXUIElement|NSApp\.activate|kAXRaiseAction' Sources --glob '!**/ElementReader.swift'` prints only `Sources/Wield/Settings/SettingsView.swift:24`. Met. Frontmost app: TextEdit stayed frontmost after checks 1, 5 and 6. The user accepted this evidence.
- `CHANGELOG.md` has bullets for edit, click, type, Stop and Esc, and follow-up edits. `git diff --stat` over `Sources/WieldCore/Connections`, `ConnectionConfig.swift` and `Resources` is empty. `ReplyEvent` and `Connection` in `Models.swift` did not change. Met.
- All 9 commits show `%G?` = `G` (good signature). The six `feat:` subjects match the `**Commit:**` lines in `8-plan.md`. Met.
- Round-1 Minor findings are unchanged at HEAD and already recorded in `review-1.md`. I do not repeat them here. Manual check observation 1 confirms the round-1 note about the empty bubble above a card.
- Tree check after the vendor pass: `git status --porcelain --untracked-files=all` prints only `docs/plans/` paths, and HEAD is still `3f32748`. No vendor mutation.
- Coverage: read 15 of 16 changed files; not read: Tests/WieldCoreTests/ActionTests.swift (locked, unchanged since 8e2d202, read lines 420-590 only); outside the range: MacOSX SDK HIServices.framework/Headers/AXUIElement.h.

### Refuted by verification

Not run: no Blocking findings this round.

### Cross-model disposition

Round 2. The full diff was over the 128 KB cap.

**codex.** The prompt held the `Sources/` diff and the round-2 diff. Dropped: both test files, README, CHANGELOG, AGENTS.
- Adopted: step text that contains a block tag fails the parse (nitpick).
- Already recorded in round 1 and still present: a failed node read in the control scan does not cut the list (suggestion, `review-1.md`).
- Refuted: a `replace` equal to the original reports done without a fresh read. The design orders this (`6-design.md:77`, `8-plan.md:60`).
- Refuted: Esc does not work as a global key in phase `waiting`. The design releases the global Esc at chunk end and registers a new one on Continue. In `waiting`, only Stop and the panel's own Esc stop the run (`6-design.md:143`, `:150`, `8-plan.md:216`).

**agy.** The prompt held the `ElementReader.swift` diff and the round-2 `Sources/` diff, 44,548 bytes.
- Adopted: a length-0 edit range makes the stale-text guard and the new held-text check always pass (suggestion). A failed read after a write says nothing changed (nitpick).
- Already recorded in round 1 and still present:
  - Text that trims to empty, and `context.text` past `textLimit` after a run (suggestion).
  - Negative or overflowing ranges from an app (nitpick, unverifiable).
  - `isEditable` accepts settable controls that are not text. Verified, nitpick at most, not listed.
- Refuted:
  - `type` into a control does no enabled check. D5 puts that check on `press` only (`6-design.md:448`).
  - A nil window wastes the 2 s poll and gives the wrong sentence. D5 orders that sentence, as in round 1.
  - Focus moves before the stale-text guard. The plan orders focus first (`8-plan.md:59`).
  - Exactly 100 controls cuts the list. D12 orders this.
  - The 0.5 s timeout covers only app elements. `AXUIElement.h:389-390` confirms this. The design accepts the risk (`6-design.md:731`, `:733`), and the code is unchanged from `17b0febe:Sources/Wield/Capture/ElementReader.swift:173`.
  - The scan reads the value of every node. E3 measured the scan time, as noted in round 1.
- Unverifiable, not listed: an element that gives its text only through range reads gets a `replace` that always fails. I found no app that does this.

Agreement between vendors did not change the verdict.

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] README says the Accessibility write checks were run only by harness, but the Status section also lists "Stop and Esc during a run" only as unchecked
- **What changed:** Esc and Stop halt a run between steps. This is a new user-facing behavior, and the changelog and README both document it.
- **Current docs:** `README.md` step 5, `CHANGELOG.md` Unreleased. The README Status says this was not checked through the panel.
- **What's needed:** Nothing is wrong. The README already discloses the check gap, so this is informational. No edit is needed.
- **Suggested location:** none

#### [RECOMMENDED] The Settings Accessibility text and the README Permissions text differ
- **What changed:** `Sources/Wield/Settings/SettingsView.swift` now says "Lets Wield read the element under your pointer, and act on it when you click Run." `README.md` says "read the text under the pointer, and change it when you click Run."
- **Current docs:** The README names only text edits. Clicking controls is also an action, so "change it" understates the README's own step 7.
- **What's needed:** Align the README wording with "act on it". This follows the writing standards rule that the same fact should read the same way in each place.
- **Suggested location:** `README.md`, Permissions bullet for Accessibility

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 2     |

I could not read the reference files at the relative path in my definition. I read them from `/Users/matthew/.claude/plugins/cache/team-dev/team/0.189.0/skills/team/references/` instead. The writing standards file was not read, so the readability checks above are limited.

### Documentation that is still accurate
- `CHANGELOG.md` — The three Unreleased bullets match the behavior: Run and Cancel, Stop and Esc, follow-up edits, control clicks, and typing with the Continue wait.
- `README.md` — The usage steps 5 to 8 match the UI. The card has Run and Cancel, with ⌘Return as the shortcut for Run and for Continue.
- `README.md` — The design-decision entry on the `<wield_actions>` block matches the design.
- `README.md` — The rules that span files match the new `AGENTS.md` rule.
- `README.md` — The limitations list and Status section disclose what was checked and what was not.
- `AGENTS.md` — The Run-before-acting rule matches the code.

Verdict: PASS (advisory, 0 REQUIRED, 2 RECOMMENDED)

### ux-reviewer

## UX Review

### Project Type
UI (native macOS menu-bar app, AppKit and SwiftUI)

### Environment
- Start command: `make run`. Not run. A foreign Wield process must stay up, so I did not run `make run`, `make stop`, or kill anything.
- Live evidence: `docs/plans/2026-12-14-computer-control-actions/manual-checks.md`. It is a real-panel run in TextEdit at commit 5ee17fe, and the user accepted the checks it did not run.
- Range reviewed: 17b0feb..3f32748. The delta since the round 1 evidence run is `ElementReader.swift` and `README.md` only. The two later commits, 7f5ec2c and 5ee17fe, are fixes for round 1's two blocking code findings.
- Screenshots: none captured. The app cannot be launched, so there is no `screenshots/` directory and no manifest. The branch does change the UI (`ChatView.swift`, `ChatPanel.swift`). `team-pr` should capture, or the manifest would read `status: partial` with the reason "app not launched, another session's Wield running".
- Surface checks I made: read `ChatView.swift`, `ChatViewModel.swift`, `ChatPanel.swift`, and `CHANGELOG.md`.
  - `grep NSApp.activate Sources` finds only `SettingsView.swift:24`, which AGENTS.md allows.
  - `ChatPanel.swift:21` sets `hidesOnDeactivate = false`.

### Results

#### Working
- **Edit in place (live, TextEdit).**
  - With no selection, paragraph 1 was replaced and paragraph 2 was untouched.
  - With a selection, only the selected text was replaced.
  - The follow-up "make it shorter" ran against the new text.
  - Each run ended with "Done. Ran 1 of 1 step.", and TextEdit stayed frontmost.
- **Approval card (live).** The card shows numbered steps in plain words, for example `1. Replace "teh cat sat…" in TextEdit with:` followed by the new text. The user must click Run first.
- **Cancel (live).** The card collapsed to "Not run.", the document was unchanged, and a follow-up question was answered with no card. The model correctly said the step was skipped.
- **Stale-text guard (live).** I tested this by editing the paragraph while the card waited. Run failed with "The text changed after you pointed at it. Point at it again." and nothing was written.
- **Click (live).** `Click the button "Done".` closed TextEdit's Find bar, and TextEdit stayed frontmost.
- **Click then type, multi-step (live).** The card showed "Add this text at the cursor in the text field "Find":" and then "Click the button "Done".". The summary was "Ran 2 of 2 steps", and the field read "saunacat". This is the type path that round 1 flagged as crashing when the field had shrunk. That crash fix (7f5ec2c) came after the commit tested live, and the live run did not exercise the shrunk-field case.
- **Point mode (live).** ⌃⌥Space showed the full-screen overlay and Esc removed it.
- **Questions that need no action** get a text-only answer with no card.
- **Panel focus rule.** Static check only: no new `NSApp.activate` call outside settings.
- **Round 1's blocking items.** The `type` edit-range crash and the missing Stop check after the focus wait were fixed in 7f5ec2c and 5ee17fe. `3f32748` records the live run. I could not see these fixes in a live UI.

#### Broken
- None found.
- Not tested live: the Stop and Esc mid-run, the Continue wait after a click opens a field, Accessibility turned off mid-run, the browser, Gmail, GitHub, and Mail checks, and the long-paragraph checks. These are not counted as Broken, per your instruction and the user's recorded "Accept, continue".

#### Could Improve
- **Waiting line punctuation.** `ChatView.swift:259` builds `Continue to step N: <line>?`, and the step line already ends in a period. It shows `Click the button "Send".?`. This is a round 1 nitpick that is still open.
- **Empty bubble above the card.** `ChatViewModel.swift:111` prunes an assistant message only when `text.isEmpty`. The visible text goes through `ActionReply.visibleText` (`ChatView.swift:219`). A reply that is only an actions block therefore leaves an empty bubble. The live run saw extra space under the reply text in 6 of 7 card checks, which is probably the same cause. This is also a round 1 nitpick that is still open.
- **Prompt-injection behavior.** The approval card gates every step. Nothing hostile was tried against live on-screen content.
- **No screenshots.** See Environment. The proposal, running, stopped, and summary states have no captured images.
- **Website text.** The documentation reviewer noted `site/index.html:217` still says only "Press Esc to close the chat." Esc now stops a run first. I did not re-check this in round 2.

### Summary
The live TextEdit run shows the feature works the way a user would expect: edit in place, click, type, and stay frontmost. The user has accepted the checks that weren't run, and I found no new defect, so the verdict is PASS, with two open cosmetic nitpicks (the "?" after a period and the empty bubble).

Verdict: PASS

### verifier

## Verification Report

| Check     | Command                                                                                     | Result | Time  |
|-----------|---------------------------------------------------------------------------------------------|--------|-------|
| Build     | `swift build`                                                                               | PASS   | 0.7s  |
| Test      | `swift test` (`make test` target)                                                           | PASS   | ~2s   |
| Forbidden API | `rg -n 'AXUIElement\|NSApp\.activate\|kAXRaiseAction' Sources --glob '!**/ElementReader.swift'` | PASS   | <1s   |

Test run: 74 tests in 17 suites, exit 0.

Forbidden API grep output, the single expected match:
```
Sources/Wield/Settings/SettingsView.swift:24:        NSApp.activate(ignoringOtherApps: true)
```
This matches the plan's required output (`8-plan.md` line 50 and 95: must print only `Sources/Wield/Settings/SettingsView.swift:24`).

### Notes
- Runtime UI behavior not re-run, per instruction. Evidence is `manual-checks.md` (commit 5ee17fe), with the user's accepted waiver for unrun checks.
- Worktree state after checks: only the pre-existing untracked `docs/` remains. No files modified.
- Confidence: high. Build, tests, and grep all ran directly at HEAD 3f32748.

### Verdict: PASS
