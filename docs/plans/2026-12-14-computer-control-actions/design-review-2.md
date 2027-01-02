---
topic: computer-control-actions
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
I found 4 blocking issues in `6-design.md`, so the verdict is REQUEST CHANGES.

### Summary

I reviewed revision 1 of `6-design.md` against `1-task.md`, `2-questions.md`, and `5-research.md`. Every design template section is present. The citations I checked are accurate. The D4 scorecard arithmetic and sensitivity are correct, and the design stays in the one repo, `wield`.

The 4 blocking issues are these:
- The `ActionRun` state machine contradicts itself.
- Path 2 of D7 can erase user input and still report the step as done.
- D7 normalization breaks the D11 range math.
- The E2 fallback widens the D5 target set.

All four are corroborated by codex. I confirmed each one at a `file:line`.

### Findings

**issue (blocking):** The `ActionRun` phase contract contradicts itself.
- `chunkEnded()` "is the only method that moves the phase out of `running`" (6-design.md:238).
- `stop()` (6-design.md:239, :262) must move the phase to `stopped`, because the summary after a Stop is "Stopped. Ran k of n" (6-design.md:125).
- If `stop()` cannot leave `running`, the run task's last call to `chunkEnded()` (6-design.md:261) moves a stopped run to `finished`. When the next step is a press after run-time typing, it moves the run to `waiting`, and the card offers Continue after the user pressed Stop.
- Neither reading of the contract gives the behavior that 6-design.md:125 promises.
- The design does not define `block(reason:)`, or which phase it sets for "Accessibility is off at Run" (6-design.md:103).
- It does not say if Esc in the panel during `.waiting` counts as "a run" (6-design.md:383) or closes the panel.

The D9 decision fails the ADR criterion that its blast radius is complete: `ActionRun.stop` is a surface D9 names but does not specify. Liskov (honor contracts): an implementer must invent the transitions.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:238 (corroborated via codex)

**issue (blocking):** Path 2 of D7 can erase user input and still report `.applied`.
- Path 2 sets `kAXValueAttribute` to "V0 with the write range replaced" (6-design.md:364), but it does not read the field again right before this write.
- Text the user types in the source app after V0 (or after V1) and before this write is overwritten.
- The next compare builds its expected value from V0, so the compare reports `.applied` and the step reads "Done".
- This breaks two stated guarantees: "The whole-field compare (D7) fails the step when any other text changed" (6-design.md:139), and the concurrency case at 6-design.md:128.
- The window can be seconds long, because child elements use the default AX timeout (6-design.md:526, ElementReader.swift:173).

This is a data-loss defect under concurrency. D7 must give path 2 a fresh read that has to equal V0, or record the remaining risk in `## Risks` and weaken the guarantee at :139.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:364 (corroborated via codex)

**issue (blocking):** D7 normalization accepts a write that changes the field's length, but D11 assumes that it did not.
- `WriteVerdict.compare` maps CRLF and CR to LF in all three values before it compares (6-design.md:245). An app that changes line endings anywhere in the field therefore still gets `.applied`.
- D11 then calculates the new range with `EditRange.afterWrite` in V0 coordinates and reads its text "from V1" (6-design.md:409). When V1 is shorter, that range points at the wrong text, or past the end of the value.
- That wrong text becomes `EditTarget.original` and `context.text`. On the next `replace`, the stale-text guard (6-design.md:361) compares the field against this same wrong text, so the guard passes and Wield replaces text the user did not point at.
- This contradicts "emoji and combining marks keep ranges exact" (6-design.md:84).

D7 and D11 fail the ADR criterion of a named risk and mitigation for this interaction. The design must either refuse to accept a write that changes the length, or calculate D11 offsets from V1.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:245 (corroborated via codex)

**issue (blocking):** The E2 fallback leaves the closed D5 target set without reopening D4.
- D5 allows typing only into "a text field that gets focus in the pointed window" (6-design.md:335). The card wording for that case is "the field with focus in <app>" (6-design.md:241).
- The E2 fallback (6-design.md:468) is "the new-editable scan inside the pointed window, under the same D5 limits". A field that a scan finds but that does not have focus is outside D5.
- That makes the card wording false, and it adds a target that the user cannot see at approval time.
- D4 is reasoned from "the only target that Wield resolves at run time is the field that gets focus after a click" (6-design.md:313).
- If E2 fails, the plan slice adopts the fallback without any rule for focus, wording, or a new D4 score.

The fallback must either set and read back focus on the scanned field before typing, or reopen D4 and D5.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:468 (corroborated via codex)

**suggestion (non-blocking):** D6 checks for a cut paragraph (step 3) before it checks the selection (step 4). As a result, a short selected sentence inside a paragraph of 7,998 units or more gives `.tooLong`, though step 4 already accepts a selection "when no paragraph exists".

The result is a safe refusal, not a wrong edit. But the task's own flow, "i select text and say fix the grammar", fails on long paragraphs. One option is to treat `.cut` as "no paragraph" when a selection exists.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:345 (corroborated via codex)

**suggestion (non-blocking):** The performance risk says that a hover waits "for at most the scan budget" (6-design.md:524). The scan checks elapsed time only between AX calls.

A single batched read on a child element uses the default AX timeout, because only app elements get 0.5 s (ElementReader.swift:173, and 6-design.md:526 says the same). One slow call can therefore exceed 300 ms. The effect is on performance only. The bound needs to be weakened, or E3 needs a test against an app that does not respond.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:524 (corroborated via codex)

**suggestion (non-blocking):** `runActions` registers the global Esc hotkey (6-design.md:260), but `HotKeyCenter.register` throws (HotKey.swift:71-86), and point mode ignores that error with `try?` (PointModeController.swift:54). The design does not say if a run starts without the global Esc, or if a failed registration blocks Run.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:260 (via codex)

**nitpick (non-blocking):** The D4 context says the only target resolved at run time is the field that gets focus after a click (6-design.md:313). A `type` with no `control` and no press before it also resolves its target at run time (6-design.md:221). The `needsSecondApproval` rule already covers this case, but the context sentence is wrong.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:313

### Checks

- Design template sections: all present. That includes Caller examples, Interface, Experiments, and Surfaces, whose conditions apply. Every `no` in Surfaces has a reason.
- D4 one-way-door scorecard: 4 criteria, and Risk + Reversibility = 60 of 100. I recomputed the totals (71, 84, 87, 50) and the Effort sensitivity threshold of 12.5. All are correct.
- Citations I spot-checked are accurate:
  - `ElementReader.swift:39`, `:63-67`, `:128-130`, `:137-147`, `:173`, `:176`, `:232-236`, `:286-288`
  - `ChatPanel.swift:30-36`, `:52-55`, `:99`, `:145`
  - `HotKey.swift:92-97`
  - `ChatViewModel.swift:43-89`
  - `AppDelegate.swift:41-42`, `:45-56`, `:72-97`
  - `PromptAndTextTests.swift:14-16`, `:36`
  - `SettingsView.swift:24`, `:38`
  - `PointModeController.swift:54`, `:69-70`
  - D14 call-site list against `AppDelegate.swift`, `ChatPanel.swift`, `ChatViewModel.swift`, and `ElementReader.swift`
- Scope: one repo, consistent with `1-task.md` and `5-research.md`. No other repo is added without a stated reason.
- Edge cases are enumerated for boundaries, invalid inputs, failures, concurrency, authorization, and limits. The gaps are in the findings above.
- Process limit: the Grep tool is not available in this session, so I read the cited files instead of running the design's `rg` commands.

### Refuted by verification

- Codex said that global Esc does not cover the `.waiting` phase. Nothing runs in `.waiting`. D9 turns the hotkey off on purpose there (6-design.md:384), and Stop ends the run (6-design.md:125). Codex is right only about the unclear panel-Esc behavior, which I put in the first finding.

### Cross-model disposition

Round 1, codex:
- Path 2 erases input entered after V0 or V1: adopted, blocking. I checked 6-design.md:364 and :139.
- Length-changing normalization breaks D11 offsets: adopted, blocking. I checked 6-design.md:245 and :409.
- Cancellation state and Esc coverage:
  - The `stop()` and `chunkEnded()` contradiction: adopted, blocking (6-design.md:238).
  - Hotkey registration failure: adopted as a suggestion (HotKey.swift:84-86).
  - Global Esc in `.waiting`: refuted (6-design.md:384).
- The cut paragraph is checked before the selection: adopted, but reduced to a suggestion, because the result is a safe refusal (6-design.md:345).
- The E2 fallback widens the target set: adopted, blocking (6-design.md:468 against :335 and :313).
- The 300 ms hover bound: adopted, but reduced to a suggestion, because the effect is on performance only (6-design.md:524, ElementReader.swift:173).

Round 1, agy: skip, because the prompt was over the size cap.

REQUEST CHANGES
