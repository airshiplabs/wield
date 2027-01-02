---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: FAIL
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..7908c15b6487043f3d8a4accb2907c3b40b87ac3

## Depth

depth=deep
base_depth=deep
lines=10470
files=46
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

- [code-reviewer] **issue (blocking):** The done criterion "`make verify-app` passes" is not met at HEAD. file: build/verify/evidence/20261215T155509Z-7908c15-app/report.md:171
- [code-reviewer] **issue (blocking):** When `press` falls back to a pointer click, Wield never reads the control's label again after the pointer arrives. file: Sources/Wield/Capture/ElementReader.swift:574
- [code-reviewer] **issue (blocking):** A `key` step can post after a Stop or a pause cancels the run. file: Sources/Wield/Capture/ElementReader.swift:463

### Major

- [ux-reviewer] Broken: The same 3 checks fail in both runs, so the failure repeats. I have no evidence that timing causes it.
- [ux-reviewer] Broken: `act_approval` check 153: "a typeAt into the text view types all 20 characters and the loop ends done" - Expected: `"Wield typed this ok." in the text view, panel.loop.end "done"` - Observed (both runs): `0 new characters, {'canContinue': False, 'phase': 'asking', 'status': 'Waiting for you. Wield took 0 steps.', 'stepsTaken': 0}`
- [ux-reviewer] Broken: `act_approval` check 154: "the text view gained exactly 20 characters, with no pause" - Expected: `20 new characters, no pause` - Observed (both runs): `0, pause None`
- [ux-reviewer] Broken: `act_interrupt` check 217: "the typeAt starts typing" - Expected: `new characters in the text view` - Observed (both runs): `none` What the logs show:
- [ux-reviewer] Broken: In run 1, the typeAt into the text view ended `action-run steps=1 kinds=typeAt outcome=halted before step 1` at 08:56:09.296. About 10 s later: `act-loop turns=1 steps=0 outcome=stopped`. Phase "asking" with 0 steps means Wield stopped to ask before typing into the native text view. The verifier expects it to type with no ask.
- [ux-reviewer] Broken: In `act_interrupt`, the typeAt into the same text view never started typing. I did not trace that to its cause.
- [ux-reviewer] Broken: The report does not record the ask text for check 153. I do not know which rule produced the ask, so the cause is unknown.
- [ux-reviewer] Broken: The AGENTS.md rule says Wield asks before a web page field the first time, and before an app other than the one pointed at. The text view is a native field in the app the user pointed at. If the ask comes from the owner decision (first click or scroll on each web page), or from another new rule, it is applying where the verifier and the AGENTS.md rules do not expect it. If the ask is intended, the verifier is stale. Either way the range and its verifier disagree.
- [ux-reviewer] Broken: I did not diff against merge-base 0c2d254, so I cannot say if the range introduced the failure. The failing checks exercise the range's approval rules, so I treat it as in scope. Quoted log lines, all inside the allowed scenarios:
- [ux-reviewer] Broken: Run 1, `act_secure_input`: `08:55:39.941 ... secure-input on=true` and `08:55:42.942 ... secure-input on=false`.
- [ux-reviewer] Broken: Run 1, `act_hover_swap`: three lines at 08:58:13.791, 08:58:13.905 and 08:58:14.012, each `pointer-reread changed=label kind button>button place web>web hitTestFailed=false`.
- [ux-reviewer] Broken: Run 2, `act_secure_input`: `09:43:16.073 ... secure-input on=true` and `09:43:19.072 ... secure-input on=false`.
- [ux-reviewer] Broken: Run 2, `act_hover_swap`: three `pointer-reread changed=label kind button>button ...` lines at 09:45:50.336, 09:45:50.443 and 09:45:50.555. The log cuts the rest of each line. I did not read the end of it.

### Minor and below

- [code-reviewer] **suggestion (non-blocking):** `InputWatcher.start` can leave an orphaned repeating timer. via agy file: Sources/Wield/Act/InputWatcher.swift:51
- [code-reviewer] **suggestion (non-blocking):** Nothing checks again that the app getting the keys is still the app Wield read. via codex file: Sources/Wield/Capture/ElementReader.swift:861
- [code-reviewer] **suggestion (non-blocking):** When a pause lands between a failed step and the end of its chunk, the run hides the failure and the task does not end. via agy file: Sources/WieldCore/Actions.swift:825
- [code-reviewer] **suggestion (non-blocking):** The re-read after the pointer arrives compares the whole `StepTarget`, frame included. file: Sources/Wield/Capture/ElementReader.swift:716
- [code-reviewer] **suggestion (non-blocking):** `FieldSnapshot` can split a surrogate pair at a window edge, and decoding then replaces the half with U+FFFD. via codex file: Sources/WieldCore/Actions.swift:629
- [code-reviewer] **nitpick (non-blocking):** The label word match splits on any character that is not a letter or a digit, and it keeps format characters. via agy file: Sources/WieldCore/StepRisk.swift:352
- [ux-reviewer] Could Improve: `act_approval` check 153 does not record the ask text when it fails. The report would show the cause if the check captured the ask row and the reason.
- [ux-reviewer] Could Improve: The `act_hover_swap` click retries 3 times, about 110 ms apart, before it fails. That works as designed. The label change `button>button` is the same each time.
- [technical-writer] #### [RECOMMENDED] README step 7 packs the whole ask policy into one list item - **What changed:** Step 7 grew from one sentence to about 12. It now covers clicking, the approve/stop card, the repeat-screenshot loop, other-app asks, per-page asks, and the no-screenshot fallback. - **Current docs:** `README.md` steps 7 to 9 under "Use" (diff hunk at about line 58). - **What's needed:** Break the item into short steps or sub-bullets, one topic each. This breaks the `Plain language` and `Format only for structure` rules, and the `STE-flavored` rule of six sentences or fewer per paragraph. A reader looking for "when does Wield ask me?" cannot find it quickly. The ask rules appear three times: step 7, step 8, and "Rules that span files". Point step 7 to the rules section instead of restating them (`Remove incidentals`: restatement). - **Suggested location:** `README.md` "Use" steps 7 to 9.
- [technical-writer] #### [RECOMMENDED] Ambiguous pronoun in the Continue description - **What changed:** Pause and Continue behavior. - **Current docs:** `README.md` step 9: "Continue takes a new screenshot and asks the model again. It is off until the step Wield was taking has ended." `CHANGELOG.md` has the same wording ("Continue looks at the screen and asks again. It is off until..."). "It" can mean the task or Continue. The `.claude/skills/driving-the-app/SKILL.md` `canContinue` row says the button is off while the paused turn's step or reply has not returned. - **What's needed:** Name the subject, for example "The Continue button is off until...". This follows the `Name the concrete subject` rule. - **Suggested location:** `README.md` step 9 and the matching `CHANGELOG.md` entry.
- [technical-writer] #### [RECOMMENDED] `driving-the-app` fixture-element sentence is hard to parse - **What changed:** The fixture gained `send`, `note`, `renameSend`, `showCover`, `cover`, `pointerOnly`, `noFocus`, `slider`, `scrollText`, `sliderValue`, and `clicks`. - **Current docs:** `.claude/skills/driving-the-app/SKILL.md` lines 32 to 46. One sentence chains three "and" clauses, and a stray ", and `pointerOnly`" follows a closing parenthesis. The `clicks` line wraps early. - **What's needed:** Make this a short list, one element per item with its purpose. This follows the `Format only for structure` rule, because the content is real hierarchy. The element names and their meanings are correct, so keep them as they are. - **Suggested location:** The `WieldFixture` bullet in `.claude/skills/driving-the-app/SKILL.md`.
- [technical-writer] #### [RECOMMENDED] `AGENTS.md` Layout omits the new `Act/` directory - **What changed:** `Sources/Wield/Act/` (`InputPoster.swift`, `InputWatcher.swift`) is new. `README.md` lists it, but the `AGENTS.md` Layout section does not. - **Current docs:** `AGENTS.md` "Layout". It names `Capture` only through the `ElementReader` rule and lists no `Act/` entry. - **What's needed:** One line saying `Act/` posts Wield's clicks and keys and watches for user input. Contributors need this because the new `AGENTS.md` rules (own windows, input pausing) depend on it. - **Suggested location:** `AGENTS.md` "Layout".

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `0c2d254..7908c15` (73 commits: the 12 commits of #31, then 61 commits for this topic) against `1-task.md` and `8-plan.md`. `make test` passes. Three Blocking findings stop approval:

- The newest app verifier run at HEAD fails 3 checks that passed in every earlier run.
- When `press` falls back to a pointer click, Wield does not read the control's label again after the pointer arrives.
- A `key` step can post after a Stop or a pause. The skeptic pass confirmed all three.

### Findings

**issue (blocking):** The done criterion "`make verify-app` passes" is not met at HEAD.
file: build/verify/evidence/20261215T155509Z-7908c15-app/report.md:171
- The only app run at 7908c15 fails checks 153 and 154 (`act_approval`) and check 217 (`act_interrupt`).
- In each, a `typeAt` into the fixture's native text view asks (`phase: asking`, 0 steps) or types nothing. The log shows `kinds=typeAt outcome=halted before step 1` at `wield-66056.log:169` and `:295`.
- The same check passed in all 16 earlier runs that included it. The last was `20261215T142758Z-8075cfb-app`.
- Only f40ed2c, 04826bd, and 7908c15 came after it. The run between them (04826bd, 70 checks) did not include this check.
- Likely cause: f40ed2c, moderate confidence. A failed read now gives `unread` (`Sources/WieldCore/TargetPlace.swift:84-92`, `Sources/Wield/Capture/ElementReader.swift:877`, `:898`), and an unread target makes a `typeAt` ask (`Sources/WieldCore/StepRisk.swift:186-190`). That commit says its goal was "so plain native targets do not start asking".
- No log line names which read failed. Add the failed attribute to the log, then fix whichever read fails on `NSTextView` or its `AXScrollArea` children.

**issue (blocking):** When `press` falls back to a pointer click, Wield never reads the control's label again after the pointer arrives.
file: Sources/Wield/Capture/ElementReader.swift:574
- The gate at `:551` judges the target read before `InputPoster.move` at `:565`.
- The re-reads at `:574-589` compare only the hit element's identity and the frame centre (`uncoveredCentre`, `:616-639`). The click at `:603` follows with no new verdict.
- A web button whose own text changes on mouseenter (for example "Archive" to "Delete") gets clicked with no ask. A click at a point catches this, because `pointerArrived` compares the full `StepTarget`, label included, and runs the gate again (`:716`, `:741`).
- `README.md:193-196` says a `press` reads the label again "right before it acts". The fallback click does not.
- The fixture's hover swap (`Sources/WieldFixture/main.swift:156`) swaps in a different element, so no check covers a label change on the same element.
- Class: a re-read after the pointer moves that checks less than the gate judged. This is the only instance in the range. `pointerArrived` covers click, `typeAt`, and scroll.

**issue (blocking):** A `key` step can post after a Stop or a pause cancels the run.
file: Sources/Wield/Capture/ElementReader.swift:463
- After the last cancel check at `:373`, the key branch awaits `onQueue { focusHeld }`. That is a cross-process Accessibility read with a 0.5 s timeout.
- `InputPoster.press` then awaits `MainActor.run` (`Sources/Wield/Act/InputPoster.swift:71`).
- Neither checks `Task.isCancelled` before the key events post at `InputPoster.swift:80-88`.
- An Esc or a pointer move during those awaits cancels `runTask` (`ChatViewModel.swift:176`, `:303`), and the key, possibly an approved Return, still posts.
- This breaks the invariant in the doc comment at `:284-286` and the task rule "Esc stops it".
- Class: an await between the last cancel check and an input post. Both instances are in this branch: `ElementReader.swift:463` and `InputPoster.swift:71`.

**suggestion (non-blocking):** `InputWatcher.start` can leave an orphaned repeating timer. via agy
file: Sources/Wield/Act/InputWatcher.swift:51
- `checkSecureInput` runs before `secureInputTimer` is set.
- A change it reports calls `keysHiddenChanged` (`ChatViewModel.swift:284`). That sets `loop.keysHidden`, whose `didSet` (`:43-45`, `:471`) calls `start` again. The inner call makes a timer, and the outer call overwrites it.
- `stop()` never invalidates the orphan, which polls 4 times a second until the process exits.
- It happens when secure input changed while the watcher was stopped (at an ask or a pause) and the loop then resumes. Set the timer before the first check.

**suggestion (non-blocking):** Nothing checks again that the app getting the keys is still the app Wield read. via codex
file: Sources/Wield/Capture/ElementReader.swift:861
- `focusHeld` checks the focused element of `pin.pid` only, not that `pin.pid` is still the frontmost app.
- `InputPoster.type` checks only for a cancel and Wield's key windows before each character (`InputPoster.swift:50-51`).
- An app that comes to the front on its own between the read and the post (a late activation after a click) gets the key or the typed text with no ask.
- Compare `keyboardApp()` with the target pid right before each post.

**suggestion (non-blocking):** When a pause lands between a failed step and the end of its chunk, the run hides the failure and the task does not end. via agy
file: Sources/WieldCore/Actions.swift:825
- The `.stopped(.paused)` summary and history note (`:825-827`, `:842-843`) drop `firstFailure`.
- `ChatViewModel.chunkEnded` (`:405-408`) returns before rule B, so a later Continue looks and asks again.
- Rule B says a failure ends the task. The window is short.

**suggestion (non-blocking):** The re-read after the pointer arrives compares the whole `StepTarget`, frame included.
file: Sources/Wield/Capture/ElementReader.swift:716
- A web button whose hover style moves or resizes its box never matches, so its click always fails with "changed when the pointer moved there".
- The press fallback compares the recomputed centre (`:578`) and has the same gap.
- The safety check needs the element and its label, not its exact frame. A tolerance, or comparing everything but the frame, keeps hover-styled buttons clickable.
- Not measured on a real site.

**suggestion (non-blocking):** `FieldSnapshot` can split a surrogate pair at a window edge, and decoding then replaces the half with U+FFFD. via codex
file: Sources/WieldCore/Actions.swift:629
- `isHeld` (`:641-645`) then never matches, and `replace` fails with `stale-text` on unchanged text.
- It needs a field over 4,000 UTF-16 units with an emoji at the edge. It fails safe.

**nitpick (non-blocking):** The label word match splits on any character that is not a letter or a digit, and it keeps format characters. via agy
file: Sources/WieldCore/StepRisk.swift:352
- A label "S\u{200B}end" splits into "s" and "end", so it shows as "Send" but makes no ask.
- A page that can set its own labels can also set its own click handlers, so the gain is small.
- Drop Unicode format (Cf) characters before the split.

### Checks

- `make test`: PASS, 145 tests in 24 suites, exit 0 (run this round).
- Done criterion "all acceptance tests for every slice pass": not met.
  - The unit acceptance tests exist and pass: `coordinateStepsBecomeScreenPointsOrSayWhyNot`, `theFirstMatchingRuleDecidesEachStep`, `eachEventMovesEachPhaseToThePhaseInTheTable`, `eachPhaseShowsItsStatusLineAndInputFlags`, `anApprovalCoversOneStepAndTheTargetWieldShowed`, `eachKeyPostsItsMacOSKeyCode`.
  - In the HEAD app run, `act_approval` and `act_interrupt` fail (Finding 1). `act_click_loop`, `act_step_limit`, `act_region_click`, and `act_accessibility_first` pass.
- Done criterion "no regressions in existing tests": not met. Finding 1 is a verifier regression since 8075cfb.
- Done criterion "`make test`, `make verify-app`, and `make e2e` pass, and the hand runs match": partly met.
  - `make test` passes.
  - `make verify-app` fails at HEAD: 365 passed, 3 failed.
  - The site and script verifiers at 7908c15 pass (43 and 36 checks).
  - `build/e2e/report.md` is from 13:19 UTC, before HEAD. I did not run `make e2e` or `make verify-app`, because the dispatch forbids them.
  - I did not check the hand runs in Chrome and Safari.
- Done criterion "the docs agree with the behavior": met except `README.md:193-196` for the press fallback (Finding 2).
- Done criterion "no hook code outside `#if WIELD_TEST_HOOKS`, no new `NSApp.activate`": met for the files I read.
  - The hook commands sit inside `AppDelegate.swift:246-385`.
  - `targetReadDelay` sits inside `ElementReader.swift:123`.
  - `NSApp.activate` appears only in `SettingsView.swift:24` (from before this branch) and the fixture.
- IMPLEMENT complete: all 10 `**Commit:**` subjects in `8-plan.md` match branch commit subjects.
- Owner decision of 2026-12-15 (ask per page): present in `StepRisk.pageAsk` (`StepRisk.swift:259-266`) and `TaskLoop.approvedPages`.
- Locked tests: the lock source is the acceptance lists in `8-plan.md`. I flagged no locked test, and the changed tests I read (`RereadTests`) pass the testing rules.
- Coverage: read 18 of 46 changed files; not read: .claude/skills/driving-the-app/SKILL.md (not reached this round), AGENTS.md (read only as loaded project rules, not its diff), Sources/Wield/Panel/ChatPanel.swift (not reached), Sources/Wield/Panel/ChatView.swift (not reached), Sources/Wield/Permissions.swift (not reached), Sources/Wield/PointMode/OverlayWindow.swift (not reached), Sources/Wield/PointMode/PointModeController.swift (not reached), Sources/Wield/Settings/SettingsView.swift (grep only), Sources/WieldCore/Connections/CommandConnection.swift (not reached), Sources/WieldCore/Connections/ConnectionConfig.swift (not reached), Sources/WieldCore/Connections/OpenAICompatibleConnection.swift (not reached), Sources/WieldCore/Models.swift (not reached), Sources/WieldCore/PromptComposer.swift (prompt text read in the verifier report only), Sources/WieldCore/TextFlattening.swift (not reached), Sources/WieldE2E/main.swift (not reached), Sources/WieldFixture/main.swift (grep only), Tests/EndToEnd/act.html (not reached), Tests/EndToEnd/fixture.html (not reached), Tests/WieldCoreTests/ActionTests.swift (grep only), Tests/WieldCoreTests/CommandConnectionTests.swift (not reached), Tests/WieldCoreTests/FieldSnapshotTests.swift (not reached), Tests/WieldCoreTests/OpenAIConnectionTests.swift (not reached), Tests/WieldCoreTests/PromptAndTextTests.swift (not reached), Tests/WieldCoreTests/StepRiskTests.swift (grep only), Tests/WieldCoreTests/TargetPlaceTests.swift (not reached), Tests/WieldCoreTests/TaskLoopTests.swift (grep only), scripts/verify/harness.py (not reached), scripts/verify/stub-model.py (not reached); outside the range: none.
- Tree check after the vendor pass: `git status` shows only the untracked `docs/` from before the pass. No file under `docs/` is newer than the prompt files. HEAD is still 7908c15.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 9. Both prompts were capped. The codex prompt held the diffs of `ElementReader.swift`, `ChatViewModel.swift`, `InputPoster.swift`, and `Reread.swift` (122,960 bytes). The agy prompt held `StepRisk.swift`, `TaskLoop.swift`, `TargetPlace.swift`, `InputWatcher.swift`, `ScreenPicture.swift`, and `OwnWindows.swift` (44,792 bytes). Each prompt named the files it dropped.

#### codex

- Adopted, Blocking: the press fallback compares only the element and its centre after the pointer moves, so a label change on that element is not judged. I confirmed it at `ElementReader.swift:551`, `:565`, and `:574-603`. Finding 2.
- Adopted, Blocking: a key posts after a cancel during the focus read or the main-actor hop. I confirmed it at `ElementReader.swift:463` and `InputPoster.swift:71-88`. Finding 3.
- Adopted, suggestion: the key recipient's app is not checked again before the post. Confirmed at `ElementReader.swift:861-868`.
- Adopted, suggestion: a surrogate pair split at a snapshot edge fails `replace` on unchanged text. Confirmed at `Actions.swift:629` and `:641-645`.
- Unverifiable, folded into the recipient suggestion: a `typeAt` whose typing follows focus to another field. Page scripts can move focus on their own, and I could not show an effect beyond what the page already sees.

#### agy

- Adopted, suggestion: `start` re-enters itself and orphans the secure-input timer. Confirmed at `InputWatcher.swift:50-56` and `ChatViewModel.swift:43-45`, `:284`, `:471`.
- Adopted, suggestion: a paused run hides an earlier step failure. Confirmed at `Actions.swift:825-827`, `:842-843`, and `ChatViewModel.swift:405-408`.
- Adopted, nitpick: format characters split label words. Confirmed at `StepRisk.swift:352`.
- Refuted: `type` and `replace` write into secure fields because the gate checks `isSecure` only for `typeAt`. The scan skips secure fields (`ElementReader.swift:1120`), `checkedFields` refuses them (`:1350`), `isEditable` refuses them (`:1380-1386`), and `replace` checks its snapshot first (`:1417`).
- Refuted: Settings steps get stuck in a loop of pauses because the own-window refusal is never reached. A pause over Wield's own window is the stated rule (AGENTS.md rules, `StepRisk.swift:130-135`).
- Refuted: `start` drops new closures and nothing removes the monitors on deinit. Each caller passes the same weak-self forwarder (`ChatViewModel.swift:140-141`, `:471`).
- Refuted: `ScreenPicture` lacks size guards. The picture sizes come from the captured image, and the capture refuses an empty area (`Screenshotter.swift:45`, `:75-76`). `pixelRect` checks the rect size (`ScreenPicture.swift:42`).
- Unverifiable: a scroll area that holds both an element and another web area gives the wrong page. This depends on Accessibility tree shapes I cannot print here (`TargetPlace.swift:56-60`).
- Unverifiable: reading the role of every child of a scroll area is slow on large native scroll views. Not measured.
- Unverifiable: an address scheme other than `about` (data, blob, javascript) gives a page grant that is too wide or a false host name (`StepRisk.swift:273-276`). A document address cannot use the javascript scheme, and two data frames that share an address up to the `#` both come from the same holder.
- Unverifiable: the pointer test for Wield's windows uses the current pointer position, not the event's position (`InputWatcher.swift:94`). This depends on timing.

### technical-writer

## Documentation Review

### Gaps Found

#### [RECOMMENDED] README step 7 packs the whole ask policy into one list item
- **What changed:** Step 7 grew from one sentence to about 12. It now covers clicking, the approve/stop card, the repeat-screenshot loop, other-app asks, per-page asks, and the no-screenshot fallback.
- **Current docs:** `README.md` steps 7 to 9 under "Use" (diff hunk at about line 58).
- **What's needed:** Break the item into short steps or sub-bullets, one topic each. This breaks the `Plain language` and `Format only for structure` rules, and the `STE-flavored` rule of six sentences or fewer per paragraph. A reader looking for "when does Wield ask me?" cannot find it quickly. The ask rules appear three times: step 7, step 8, and "Rules that span files". Point step 7 to the rules section instead of restating them (`Remove incidentals`: restatement).
- **Suggested location:** `README.md` "Use" steps 7 to 9.

#### [RECOMMENDED] Ambiguous pronoun in the Continue description
- **What changed:** Pause and Continue behavior.
- **Current docs:** `README.md` step 9: "Continue takes a new screenshot and asks the model again. It is off until the step Wield was taking has ended." `CHANGELOG.md` has the same wording ("Continue looks at the screen and asks again. It is off until..."). "It" can mean the task or Continue. The `.claude/skills/driving-the-app/SKILL.md` `canContinue` row says the button is off while the paused turn's step or reply has not returned.
- **What's needed:** Name the subject, for example "The Continue button is off until...". This follows the `Name the concrete subject` rule.
- **Suggested location:** `README.md` step 9 and the matching `CHANGELOG.md` entry.

#### [RECOMMENDED] `driving-the-app` fixture-element sentence is hard to parse
- **What changed:** The fixture gained `send`, `note`, `renameSend`, `showCover`, `cover`, `pointerOnly`, `noFocus`, `slider`, `scrollText`, `sliderValue`, and `clicks`.
- **Current docs:** `.claude/skills/driving-the-app/SKILL.md` lines 32 to 46. One sentence chains three "and" clauses, and a stray ", and `pointerOnly`" follows a closing parenthesis. The `clicks` line wraps early.
- **What's needed:** Make this a short list, one element per item with its purpose. This follows the `Format only for structure` rule, because the content is real hierarchy. The element names and their meanings are correct, so keep them as they are.
- **Suggested location:** The `WieldFixture` bullet in `.claude/skills/driving-the-app/SKILL.md`.

#### [RECOMMENDED] `AGENTS.md` Layout omits the new `Act/` directory
- **What changed:** `Sources/Wield/Act/` (`InputPoster.swift`, `InputWatcher.swift`) is new. `README.md` lists it, but the `AGENTS.md` Layout section does not.
- **Current docs:** `AGENTS.md` "Layout". It names `Capture` only through the `ElementReader` rule and lists no `Act/` entry.
- **What's needed:** One line saying `Act/` posts Wield's clicks and keys and watches for user input. Contributors need this because the new `AGENTS.md` rules (own windows, input pausing) depend on it.
- **Suggested location:** `AGENTS.md` "Layout".

### Summary

| Classification | Count |
|---------------|-------|
| REQUIRED      | 0     |
| RECOMMENDED   | 4     |

### Documentation that is still accurate
- `README.md` "Permissions" section and `Sources/Wield/Settings/SettingsView.swift` match: both say Accessibility covers clicking and typing, and both say screenshots show only the pointed-at app.
- `README.md` states "up to 3 times, 100 ms apart", which matches `rereadAttempts = 3` and `rereadGap = 100 ms` in `Sources/Wield/Capture/ElementReader.swift:678`.
- `README.md` and `CHANGELOG.md` state the 20-step limit, which matches `TaskLoop.stepLimit` in `Sources/WieldCore/TaskLoop.swift:7`.
- `.claude/skills/driving-the-app/SKILL.md` documents the state fields that `AppDelegate` reports (`inputPosting`, `panel.loop`, `panel.runs`, `panel.buttons`, `panel.wieldKeyWindow`).
- `CHANGELOG.md` has `## [Unreleased]` entries for the user-visible changes, as `AGENTS.md` requires.
- The new `AGENTS.md` rules match the behavior that `README.md` and `CHANGELOG.md` describe.
- `README.md` "Known limits" and "Status" correctly list what was and was not checked by hand.

### ux-reviewer

## UX Review

### Project Type
UI (native macOS menu-bar app). I drove it through the hooked build, `make verify-app`, against the fixture window and stub models.

### Environment
- Start command: `make verify-app` (HEAD 7908c15, run twice in a row, one at a time)
- Server URL: none. The app drives a fixture window, not a server.
- Run time: about 4 minutes per run. Each run waited for `wait-idle.sh` first (exit 0 both times).
- Run 1: `build/verify/evidence/20261215T155509Z-7908c15-app/report.md`, result `app: FAIL (365 passed, 3 failed, 0 blocked)`.
- Run 2: `build/verify/evidence/20261215T164245Z-7908c15-app/report.md`, result `app: FAIL (365 passed, 3 failed, 0 blocked)`.
- Working tree note: the report shows 1 uncommitted path, which is `docs/`.
- Screenshots: none captured by me. The verifier's pictures are in `screens/` under each evidence folder, for example `screens/18-approval-asks.png` and `screens/20-interrupt-paused.png`.

### Results

#### Working
- 365 of 368 checks pass in both runs. No check ended BLOCKED.
- `act_secure_input` passes. The status shows "Another app turned on secure keyboard entry, so Wield cannot see your key presses." while a helper holds secure input, and the message clears when the helper lets go. The task then ends done.
- `act_hover_swap` passes.
  - The scroll on page two asks first.
  - The ask says "can see each click, scroll, and key." and names `two.wield.test`.
  - After Approve, the click at Next fails with "What is at 204, 820 changed when the pointer moved there, so Wield did not click."
  - Skip and the rest of page two get 0 clicks.
- `act_web_field` checks 304, 308, 309 and 314 pass. The first typeAt into the web field "Search" asks. After Approve, the second typeAt into Search runs with no ask, and Comment asks. A new task asks again.
- `act_approval` passes these checks:
  - Esc at the Send ask stops the loop with 0 clicks on Send.
  - typeAt at the Send button is refused as not a text field, with 0 clicks.
  - typeAt at No Focus fails with the no-field-focus message.
  - typeAt at the slider asks.
- The panel keeps WieldFixture frontmost and active the whole time (0 focus losses).
- The shipped build has no test hooks, and its signature verifies.
- Log lines: I found no `pointer-reread` or `secure-input` lines outside `act_hover_swap` and `act_secure_input`. Those lines are quoted below.

#### Broken
The same 3 checks fail in both runs, so the failure repeats. I have no evidence that timing causes it.

1. `act_approval` check 153: "a typeAt into the text view types all 20 characters and the loop ends done"
   - Expected: `"Wield typed this ok." in the text view, panel.loop.end "done"`
   - Observed (both runs): `0 new characters, {'canContinue': False, 'phase': 'asking', 'status': 'Waiting for you. Wield took 0 steps.', 'stepsTaken': 0}`
2. `act_approval` check 154: "the text view gained exactly 20 characters, with no pause"
   - Expected: `20 new characters, no pause`
   - Observed (both runs): `0, pause None`
3. `act_interrupt` check 217: "the typeAt starts typing"
   - Expected: `new characters in the text view`
   - Observed (both runs): `none`

What the logs show:
- In run 1, the typeAt into the text view ended `action-run steps=1 kinds=typeAt outcome=halted before step 1` at 08:56:09.296. About 10 s later: `act-loop turns=1 steps=0 outcome=stopped`. Phase "asking" with 0 steps means Wield stopped to ask before typing into the native text view. The verifier expects it to type with no ask.
- In `act_interrupt`, the typeAt into the same text view never started typing. I did not trace that to its cause.
- The report does not record the ask text for check 153. I do not know which rule produced the ask, so the cause is unknown.
- The AGENTS.md rule says Wield asks before a web page field the first time, and before an app other than the one pointed at. The text view is a native field in the app the user pointed at. If the ask comes from the owner decision (first click or scroll on each web page), or from another new rule, it is applying where the verifier and the AGENTS.md rules do not expect it. If the ask is intended, the verifier is stale. Either way the range and its verifier disagree.
- I did not diff against merge-base 0c2d254, so I cannot say if the range introduced the failure. The failing checks exercise the range's approval rules, so I treat it as in scope.

Quoted log lines, all inside the allowed scenarios:
- Run 1, `act_secure_input`: `08:55:39.941 ... secure-input on=true` and `08:55:42.942 ... secure-input on=false`.
- Run 1, `act_hover_swap`: three lines at 08:58:13.791, 08:58:13.905 and 08:58:14.012, each `pointer-reread changed=label kind button>button place web>web hitTestFailed=false`.
- Run 2, `act_secure_input`: `09:43:16.073 ... secure-input on=true` and `09:43:19.072 ... secure-input on=false`.
- Run 2, `act_hover_swap`: three `pointer-reread changed=label kind button>button ...` lines at 09:45:50.336, 09:45:50.443 and 09:45:50.555. The log cuts the rest of each line. I did not read the end of it.

#### Could Improve
- `act_approval` check 153 does not record the ask text when it fails. The report would show the cause if the check captured the ask row and the reason.
- The `act_hover_swap` click retries 3 times, about 110 ms apart, before it fails. That works as designed. The label change `button>button` is the same each time.

### Summary
REQUEST CHANGES: `make verify-app` fails the same 3 checks in both runs at 7908c15 (`act_approval` 153 and 154, `act_interrupt` 217), because a typeAt into the fixture's native text view stops to ask instead of typing. The cause is unknown.

### verifier

## Verification Report

| Check | Command | Result | Time |
|-------|---------|--------|------|
| Syntax | `python3 -m py_compile scripts/verify/*.py` | PASS | 0.1s |
| Build | `swift build` | PASS | 4.1s |
| Build (test hooks) | `swift build -Xswiftc -DWIELD_TEST_HOOKS` | PASS | 22.5s |
| Test | `make test` (`swift test`) | PASS | 19.7s |
| Scripts | `make verify-scripts` | PASS | 6.5s |
| Site | `make verify-site` | PASS | 22.6s |

Revision: 7908c15. Environment: local macOS worktree, default build directory. Each check ran once. No check failed, so no retries.

Counts:
- `make test`: 145 tests in 24 suites, all passed.
- `verify-scripts`: 36 passed, 0 failed, 0 blocked. Report at `build/verify/evidence/20261215T154831Z-7908c15-scripts/report.md`.
- `verify-site`: 43 passed, 0 failed, 0 blocked. Report at `build/verify/evidence/20261215T154838Z-7908c15-site/report.md`.

### Skipped
- **Format** — No format config or script detected.
- **Lint** — No lint config or script detected. The repo has no linter or formatter config.
- **Coverage** — No coverage tool configured.
- **`make verify-app`, `make e2e`, `make verify-up`/`verify-down`** — Not run. The dispatch excludes them because they take the real pointer and keyboard. Pointing, overlay label, and captured-text behavior therefore have no evidence in this report.

### Verdict: PASS
