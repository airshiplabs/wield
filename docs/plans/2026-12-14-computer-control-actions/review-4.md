---
topic: computer-control-actions
date: 2026-12-14
phase: review
verdict: PASS
---

## Scope

home: 64d4363227e17e1c6472b19a97530bb2989d8842..374f428725ffab78994f0e3e65bad871d7c1ad66

## Depth

depth=deep
base_depth=deep
lines=2541
files=18
areas=6
risk=sensitive-path

## Tier sort

### Blocking

None.

### Major

None.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** The new e2e case covers only one changed capture path: a single-line `<input>` whose own value is the edit range. - No case covers the ancestor path (`ElementReader.swift:559-571`). In that path, a static text inside an editable ancestor sends the ancestor's value. This is the `contenteditable` case, which is how Gmail composes mail. - No case covers the empty-field path, which now sends no `<pointed_content>`. - The user accepted skipping the browser manual checks (`manual-checks.md`), so nothing tests the ancestor path in a browser. - `AGENTS.md:56-57` asks for "a case", and the branch now has one, so this does not block. - To close the gap: add a `<div contenteditable>` paragraph to the fixture, and check that `<pointed_content>` equals its text. Corroborated via agy. file: Tests/EndToEnd/fixture.html:18
- [code-reviewer] **nitpick (non-blocking):** Step 7 drops the `hover(...)` result (`main.swift:462`). It also takes `7-text-field.png` and presses Escape as soon as the prompt file holds `</conversation>` (`:477-490`). Step 6 waits for the reply in the panel first (`:444`). - The step-7 screenshot can show the panel before the reply arrives. - A failed hover does not let the case pass wrongly, because the `context` check at `:470` still compares the captured text with the value. Via agy. file: Sources/WieldE2E/main.swift:462
- [code-reviewer] **nitpick (non-blocking):** `blockBody` ends the block at the first `</wield_actions>` after the open tag (`Actions.swift:206`). So a `replace` or `type` whose JSON `text` contains that literal string gets cut short. The user then sees "cannot read the actions" and no card. This fails safe, and it needs a reply that writes the tag itself. Via codex. file: Sources/WieldCore/Actions.swift:206
- [technical-writer] #### [RECOMMENDED] The "about 20 seconds" pointer-takeover figure is likely stale - **What changed:** Commit 374f428 adds step 7 to `Sources/WieldE2E/main.swift`. It moves the pointer, presses the hotkey, hovers, clicks, types a question, and polls up to 10 s for the saved prompt. The driver now runs a second point-and-ask round, and it saves one more screenshot, `7-text-field.png`. - **Current docs:** `AGENTS.md` (End-to-end check, "takes over the pointer for about 20 seconds"). `scripts/e2e.sh` line 5 says the same. `.claude/skills/verifying-changes/SKILL.md:19` gives "1 min" for `make e2e`. - **What's needed:** I did not run `make e2e`, so I could not time it. The added step has fixed waits of 0.6 s and 0.2 s plus polls. It probably adds a few seconds, so the 20 s figure is likely too low. Re-time one run and update both places if the total is now clearly above 20 s. The SKILL.md "1 min" figure holds either way. - **Suggested location:** `AGENTS.md` (End-to-end check, bullet 1) and `scripts/e2e.sh:5`.
- [ux-reviewer] Could Improve: None found.
- [ux-reviewer] Could Improve: Not seen live in a full run after the rebase: re-point at a TextEdit paragraph once and confirm the chip snippet and card text look right. This is unchanged from round 3.
- [ux-reviewer] Could Improve: No action card (Run, Stop, Continue) was exercised in the e2e run. The checks cover capture, prompt, and reply only. The user accepted the unrun manual checks, so this is not Broken.
- [ux-reviewer] Could Improve: No screenshot capture this round. The dispatch forbids launching the app and no UI source changed. I wrote no `screenshots/` directory or manifest. The e2e PNGs in `build/e2e/` are the only visuals.
- [ux-reviewer] Could Improve: Round 3 items that stay open (not re-argued): - The stray "?" in the waiting line (`ChatView.swift:259`). - The empty bubble above a card (`ChatViewModel.swift:111`). - The website Esc copy.

## Reports

### code-reviewer

**Verdict: 💬 COMMENT**

### Summary

I reviewed `64d4363..374f428`. Since round 3, one commit was added: `374f428`, which changes `Tests/EndToEnd/fixture.html` and `Sources/WieldE2E/main.swift`. It closes round 3's Blocking finding. The fixture page now has a labeled `<input>`. WieldE2E points at that input, sends a question, and checks three things:
- The captured text is the value only.
- `<pointed_content>` holds only the value.
- The prompt has the editable line.

The latest `make e2e` report passes all 17 checks, including the 3 new ones. The case can fail on old code: the merge-base `collectText` (`ElementReader.swift` at `64d4363`, about line 340) reads title, value, and description. Chrome exposes "Call sign" in one of those, because the saved prompt lists `1. text field: Call sign`. So the old capture would include the label. No Blocking findings remain. The findings below are non-blocking.

### Findings

**suggestion (non-blocking):** The new e2e case covers only one changed capture path: a single-line `<input>` whose own value is the edit range.
- No case covers the ancestor path (`ElementReader.swift:559-571`). In that path, a static text inside an editable ancestor sends the ancestor's value. This is the `contenteditable` case, which is how Gmail composes mail.
- No case covers the empty-field path, which now sends no `<pointed_content>`.
- The user accepted skipping the browser manual checks (`manual-checks.md`), so nothing tests the ancestor path in a browser.
- `AGENTS.md:56-57` asks for "a case", and the branch now has one, so this does not block.
- To close the gap: add a `<div contenteditable>` paragraph to the fixture, and check that `<pointed_content>` equals its text.

Corroborated via agy.
file: Tests/EndToEnd/fixture.html:18

**nitpick (non-blocking):** Step 7 drops the `hover(...)` result (`main.swift:462`). It also takes `7-text-field.png` and presses Escape as soon as the prompt file holds `</conversation>` (`:477-490`). Step 6 waits for the reply in the panel first (`:444`).
- The step-7 screenshot can show the panel before the reply arrives.
- A failed hover does not let the case pass wrongly, because the `context` check at `:470` still compares the captured text with the value.

Via agy.
file: Sources/WieldE2E/main.swift:462

**nitpick (non-blocking):** `blockBody` ends the block at the first `</wield_actions>` after the open tag (`Actions.swift:206`). So a `replace` or `type` whose JSON `text` contains that literal string gets cut short. The user then sees "cannot read the actions" and no card. This fails safe, and it needs a reply that writes the tag itself. Via codex.
file: Sources/WieldCore/Actions.swift:206

### Checks

- All acceptance tests pass: met. `swift test` ran 79 tests in 17 suites at `374f428`, and all passed.
- No regressions in existing tests: met. Same run.
- `swift build`: met. All targets built, including `WieldE2E`.
- `rg -n 'AXUIElement|NSApp\.activate|kAXRaiseAction' Sources --glob '!**/ElementReader.swift'`: met.
  - In `Sources/Wield`, the only hit is `Sources/Wield/Settings/SettingsView.swift:24`.
  - The other hits are main's helpers in `Sources/WieldE2E` and `Sources/WieldFixture`. The new lines add no hit.
- CHANGELOG bullets, unchanged `Connection` files, decoders, entitlements, and `Info.plist`, and the E1/E2/E3 record in the slice 1 commit body: met. `374f428` touches none of these, so round 3's checks still hold.
- `AGENTS.md:56-57` (a captured-text change gets a fixture case and a WieldE2E check): met.
  - `fixture.html:18` adds the case. `main.swift:450-490` adds 3 checks.
  - `build/e2e/report.md` shows them as PASS. Expected and actual values are both `sierra tango uniform`, and the prompt has the editable line.
  - `build/e2e/prompt.txt` and `trace.jsonl` agree with the report.
- E2E report freshness:
  - The report was written at 14:18:26, the app binary at 14:18:08, and commit `374f428` at 14:18:41.
  - The run came 15 s before the commit. That fits a run on the committed tree, but I cannot prove the files were the same. I did not run `make e2e`, because the dispatch forbids it.
- The new case can fail: checked by reading the merge-base `readableText` and `collectText`. The old capture would add the title or description. The editable-line check fails at the merge-base no matter what, because this branch adds that line.
- Browser launch: `--app=` mode (`main.swift:306`) has no address bar. So `descendants(page).first { AXTextField }` finds the fixture input. The trace frame `[218,437,174,22]` confirms it.
- Feature manual checks: TextEdit only, per `manual-checks.md`. The user accepted this record, so I did not raise the unrun checks.
- Locked tests: `374f428` changes no unit test. The WieldE2E check is new, it is not on the `8-plan.md` acceptance list, and the implementer can edit it.
- Tree after the vendor passes: `git status --porcelain` printed only `?? docs/`, which was there at dispatch. HEAD is unchanged at `374f428`.
- Coverage: read 5 of 18 changed files; not read: AppDelegate.swift, ChatPanel.swift, ChatView.swift, ChatViewModel.swift, Permissions.swift, SettingsView.swift, Models.swift, PromptComposer.swift, TextFlattening.swift, CHANGELOG.md, README.md, ActionTests.swift, PromptAndTextTests.swift (unchanged since round 3, which reviewed them); partial reads: Sources/Wield/Capture/ElementReader.swift, Sources/WieldCore/Actions.swift, AGENTS.md; outside the range: build/e2e/report.md, build/e2e/prompt.txt, build/e2e/trace.jsonl, 64d4363:Sources/Wield/Capture/ElementReader.swift, docs/plans/2026-12-14-computer-control-actions/8-plan.md, docs/plans/2026-12-14-computer-control-actions/6-design.md, docs/plans/2026-12-14-computer-control-actions/review-3.md, docs/plans/2026-12-14-computer-control-actions/manual-checks.md.

### Refuted by verification

Not run: no Blocking-tier findings.

### Cross-model disposition

Both prompts were capped. Codex got every changed file except `Tests/WieldCoreTests/ActionTests.swift` (112,126 bytes). Agy got the diffs of `ElementReader.swift`, `WieldE2E/main.swift`, and `fixture.html` (43,908 bytes).

#### codex

- Adopted as a nitpick: the first close tag ends the actions block. Checked at `Actions.swift:206`.
- Refuted: a replacement equal to the captured text reports done without reading the field again. The plan requires this (`8-plan.md:60`), and round 3 refuted the same claim.

#### agy

- Adopted as a suggestion, matching my own finding: the e2e case covers only the `<input>` value path. Checked at `fixture.html:18` and `ElementReader.swift:559-571`.
- Adopted as a nitpick: step 7 drops the hover result and does not wait for the reply. Checked at `main.swift:462` and `:477-490`.
- Refuted: the new value-only checks could pass on old code because Chrome might expose the label only through `AXTitleUIElement`. The saved prompt lists `1. text field: Call sign`. `controlLabel` reads only title, description, and placeholder (`ElementReader.swift:353-354`), so Chrome exposes the label in a field that the old `collectText` also read. The editable-line check fails on old code anyway.
- Refuted: pointing at a child control of an editable field takes the field's text. The design requires a climb of up to 3 ancestors (`6-design.md:473`), and the card shows the replaced text before Run (`:480`).
- Refuted: `listCut` is set when the scan reaches 100 controls and nodes are left. The function documents this conservative stop (`ElementReader.swift:317`), and a cut list only makes Wield refuse more.
- Unverifiable:
  - A checkbox or slider with a settable `AXValue` ends the focus wait early (`:573-576`). I found no AppKit or Chrome checkbox with a settable value. The outcome is a step failure, not a wrong write.
  - Focus goes back to the old field between the last poll and `typeAtFocus` (`:451-470`). I found no app that does this.
  - Reading the children a second time in `firstChildText` costs scan budget. No timing evidence was given.
- Not repeated, because round 3 already recorded them and the code is unchanged:
  - a negative cursor or selection location
  - the empty or whitespace-only stale-text guard
  - the scan dropping a node whose read failed
  - the scan reading every node's value
  - no enabled check on a typed control
  - no action scenario in `scripts/verify`
- Skips: none. Both CLIs were ready and returned output.

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] The "about 20 seconds" pointer-takeover figure is likely stale
- **What changed:** Commit 374f428 adds step 7 to `Sources/WieldE2E/main.swift`. It moves the pointer, presses the hotkey, hovers, clicks, types a question, and polls up to 10 s for the saved prompt. The driver now runs a second point-and-ask round, and it saves one more screenshot, `7-text-field.png`.
- **Current docs:** `AGENTS.md` (End-to-end check, "takes over the pointer for about 20 seconds"). `scripts/e2e.sh` line 5 says the same. `.claude/skills/verifying-changes/SKILL.md:19` gives "1 min" for `make e2e`.
- **What's needed:** I did not run `make e2e`, so I could not time it. The added step has fixed waits of 0.6 s and 0.2 s plus polls. It probably adds a few seconds, so the 20 s figure is likely too low. Re-time one run and update both places if the total is now clearly above 20 s. The SKILL.md "1 min" figure holds either way.
- **Suggested location:** `AGENTS.md` (End-to-end check, bullet 1) and `scripts/e2e.sh:5`.

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 1     |

### Documentation that is still accurate
- `AGENTS.md` End-to-end check intro: "checks the label and outline Wield showed, the text Wield captured, the prompt that reached the command" covers the new text-field checks.
- `AGENTS.md` bullet "Results go to `build/e2e`... a screenshot per step": step 7 adds a screenshot, which fits.
- `AGENTS.md` rule "A change to pointing, the overlay label, or the captured text gets a case in `fixture.html` and a check in `main.swift`": the range now follows it.
- `AGENTS.md` "Accessibility", "quits the running Wield", and "WIELD_APP" bullets: unchanged behavior.
- `scripts/e2e.sh` exit codes, `WIELD_APP`, and output files: unchanged.
- `.claude/skills/verifying-changes/SKILL.md` row for `make e2e` (1 min) and the pointer-takeover warning: still fine.
- `README.md` has no e2e content, which is correct for a user-facing doc.

Verdict: PASS (0 REQUIRED, 1 RECOMMENDED)

### ux-reviewer

## UX Review

Verdict: APPROVE. Nothing broken. Review was read-only per the dispatch. I did not launch the app. I judged round 4 from the `make e2e` output on HEAD 374f428.

### Project Type
UI (native macOS menu-bar app, AppKit and SwiftUI). Not React Native or Expo. The e2e harness drives a Chrome fixture page.

### Environment
- Start command: not run, per dispatch (`make run`, `make e2e`, `make stop` not used)
- Evidence read:
  - `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/heuristic-elgamal-388abe/build/e2e/report.md`
  - `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/heuristic-elgamal-388abe/build/e2e/prompt.txt`
  - `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/heuristic-elgamal-388abe/build/e2e/7-text-field.png`
- Delta since round 3: commit 374f428 changes `Sources/WieldE2E/main.swift` (+42) and `Tests/EndToEnd/fixture.html` (+1). No UI source changed.
- Servers or processes started: none, so none to stop.

### Results

#### Working
- The e2e run on HEAD shows 17 of 17 checks passing. The three new checks cover an editable web text field:
  - The captured text is the field's value only: `sierra tango uniform`.
  - The `<pointed_content>` in the prompt is that value only.
  - The prompt says: "The text in <pointed_content> is editable. A replace swaps all of it."
- The new checks close round 3's one blocking item: no e2e case for editable-element capture. The fixture now has a labeled input and `WieldE2E` checks the text that reaches the prompt.
- `prompt.txt` is well formed for the editable case:
  - The element line reads "text field".
  - `<pointed_controls>` lists `1. text field: Call sign`, so the label is kept even though `<pointed_content>` is the value only.
  - The untrusted-data rule and the action-proposal rules are present.
- The screenshot `7-text-field.png` shows the chat panel under the field, the Chrome chip with the field's value, the "What is this?" bubble, the `E2E-REPLY-OK` reply, and the "Ask, or say what to do…" input. The panel looks correct and nothing overlaps.
- The earlier pointing and capture checks still pass: bulleted, inline-code, numbered, one-line fragment, and wrapped items, plus the panel send and reply.

#### Broken
- None found.

#### Could Improve
- Not seen live in a full run after the rebase: re-point at a TextEdit paragraph once and confirm the chip snippet and card text look right. This is unchanged from round 3.
- No action card (Run, Stop, Continue) was exercised in the e2e run. The checks cover capture, prompt, and reply only. The user accepted the unrun manual checks, so this is not Broken.
- No screenshot capture this round. The dispatch forbids launching the app and no UI source changed. I wrote no `screenshots/` directory or manifest. The e2e PNGs in `build/e2e/` are the only visuals.
- Round 3 items that stay open (not re-argued):
  - The stray "?" in the waiting line (`ChatView.swift:259`).
  - The empty bubble above a card (`ChatViewModel.swift:111`).
  - The website Esc copy.

### Summary
The new editable-field e2e checks pass on HEAD (17 of 17), the prompt and panel look right for a web text field, and nothing is broken from a user's view.

### verifier

## Verification Report

| Check | Command | Result | Time |
|-------|---------|--------|------|
| Build | `swift build` | PASS | not captured (incremental, reported complete) |
| Test | `swift test` | PASS (79 tests, 17 suites) | 1.0s test run |
| Boundary | `rg -n 'AXUIElement\|NSApp\.activate\|kAXRaiseAction' Sources --glob '!**/ElementReader.swift'` | PASS (only expected hit) | <1s |
| E2E (recorded, not run) | `make e2e` by implementer on HEAD 374f428 | 17 PASS, 0 FAIL in `build/e2e/report.md` | n/a |

Revision checked: HEAD `374f428725ffab78994f0e3e65bad871d7c1ad66`. Working tree clean apart from untracked `docs/`.

Boundary hits in `Sources`:
- `Sources/Wield/Settings/SettingsView.swift:24`: `NSApp.activate(ignoringOtherApps: true)`. Expected.
- `Sources/WieldE2E/main.swift` (AXUIElement calls, lines 56–255): test tooling from main. Allowed.
- `Sources/WieldFixture/main.swift:69`: `NSApp.activate`. Test tooling from main. Allowed.
- No `kAXRaiseAction` hits.

Not run, per instructions: `make run`, `make stop`, `make app`, `make e2e`, `make verify*`. Runtime panel checks are in `manual-checks.md` and accepted by the user, so not failed here.

### Failures

None.

### Skipped
- **Format, lint, typecheck** — no such targets detected in the checked scope. Not run.

### Notes
- The e2e counts come from the implementer's report at `build/e2e/report.md`. I did not run it.

### Verdict: PASS
