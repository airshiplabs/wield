---
topic: act-anywhere-loop
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `docs/plans/2026-12-14-act-anywhere-loop/6-design.md` (revision 3) against the design template, the decision rules and the code it cites. The structure is complete, the decisions record their alternatives, and most citations I checked are accurate. Four supported defects block approval:

- The target read skips high-layer windows that the model can see and click.
- `isEditable` accepts controls that do not take text.
- The input watch does not cover the first request.
- The pointed-area line on later turns has no source for its data.

### Findings

**issue (blocking):** Liskov, contract of `StepTarget`. Decision 9 says `target(atTopLeft:)` uses the window lookup of `hit(at:)`. That lookup keeps only windows at layers 0 to 19 (`ElementReader.swift:80`, `904`). It skips the Dock (layer 20), the menu bar, status items, notification banners and other apps' pop-up menus.

The whole-display picture still shows those windows, because `Screenshotter` hides only Wield's own non-pointable windows (`Screenshotter.swift:25-28`, `OwnWindows.swift:4-6`). So the model can click a "Delete" button on a notification banner. The click goes to the banner, but Wield classifies the window under it. If that window holds an editable element, rule 11 runs the click with no ask. That is a missed pause on a delete. Via codex, confirmed at `ElementReader.swift:904`.

The target read must look at the topmost window at the point, at any layer except Wield's own. The design must then decide what happens when such a window covers the point. Related: the window list is reused for 100 ms (`ElementReader.swift:75`, `888`). A target read right after a click that opened another app's window can name the old app. Decision 9 promises a fresh read "right before each step", so it must say whether that reuse is allowed.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:650

**issue (blocking):** Liskov, contract of `isEditable`. The Interface comment (line 295) says `isEditable` means "takes typed text". Rule 8 (line 590) and the focus check in decision 33 (line 972) both depend on that. But `isEditable` (`ElementReader.swift:573-576`) is true for any element whose `AXValue` or `AXSelectedText` can be set. That includes sliders, steppers, date pickers and web range inputs.

`kind(ofRole:)` (`ElementReader.swift:384-397`) does not recognize any of these roles, so rule 4 does not refuse them. Rule 8 then runs the `typeAt` with no ask, and the focus check passes. The keys reach a control that does not take text, which is the hazard decision 6 cites for single-letter web shortcuts. The current Accessibility type path needs a string value as well (`readValue`, `ElementReader.swift:734-741`). This path drops that check. Via codex, confirmed.

Rule 8 and decision 33 need evidence that the element takes text, such as a string `AXValue`, a text role, or a selected text range.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:972

**issue (blocking):** A rule that reaches one surface and not another, with no reason given. The `TaskLoop` exists only after "a reply to a user message has steps" (line 428). `InputWatcher` runs only while the loop's `watchesInput` is true (lines 52, 322). So nothing watches the user's input during the first request, which takes about 15 s. The steps from the first reply then run at once, even if the user moved the pointer or typed in another app meanwhile.

PRD criterion 10 covers "a run in progress". The `## Surfaces` row "Input watch, Esc, step limit" claims the watch on every mode, and line 689 accepts a pause while Wield thinks on later turns. No decision states the exception for turn 1. Record a decision: either watch from the first send, or state why turn 1 is exempt and what makes that safe. Via codex, confirmed.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:428

**issue (blocking):** A missing edit the implementer would have to invent. For a `.wholeDisplay` picture, `describe` must write the pointed-area line (line 346). But `describe(_ context: PointContext, image: ImageLocation)` (`PromptComposer.swift:52`) gets no pointed rect. `PointContext` has none (`Models.swift:3-11`), and the design changes only `imagePNG` to `picture`.

Each look replaces `capture.context.picture` (Ownership, line 426), and that picture's `topLeftRect` is the display. The original rect exists only in `ChatViewModel.init(pointedArea:)` (line 399). The scripted stub depends on this line on every request: `{cx}` and `{point:X,Y}` (lines 446-447). The Interface must name where the pointed rect lives, such as a `PointContext` field or a `describe` parameter. Via codex, confirmed.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:346

**suggestion (non-blocking):** The design does not say what a `look` step does in the middle of a batch. Line 513 says `look` gets the display picture "before any action", and line 1058 talks about a cancelled capture. But line 648 says `look` has no target and posts no input, and decision 22 captures only after the batch. The parser checks the position of `done` only (line 74), so `[look, click]` parses. That click maps correctly against the old picture, so this is not a wrong result. Say whether `look` must be last, ends the batch, or captures by itself. Via codex, at a lower tier.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:513

**suggestion (non-blocking):** A `typeAt` or `click` with no target has no defined app. `target(atTopLeft:)` returns nil when no window is under the point (line 358), and with the first finding that includes every point on the Dock or the menu bar. The ask texts in rules 8 and 11 still say "in <app>". After an Approve, decision 33 polls `focusedElement(in: target.appPID)` (line 971), and there is no target. State the text and the outcome for a nil target.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:971

### Checks

- Design template sections: Current state, Desired end state with edge cases, Caller examples, Interface, Patterns to follow, Decisions made, Experiments (E1 to E3, all five fields), Out of scope, Surfaces, Open questions, and Risks are all present. Risks covers compatibility, performance, rollout, operations, and the production signals.
- Decision records: each decision names its rejected alternatives, its trade-off, and the surfaces that change with it. Decision 6 carries a one-way-door scorecard with Risk and Reversibility weighted 57 of 100. I recomputed the totals (50.4, 67.8, 75.0) and the tie point (Risk weight 4.25), and they are correct. Decision 7 lists 26 words, which matches the stated count.
- Citations I checked and found accurate:
  - `ChatViewModel.swift`: 48-50, 69-114, 107, 128-161, 143, 219-227, 229-236, 238-242, 244-252, 268-271
  - `ElementReader.swift`: 74, 88, 94-95, 179-244, 191-196, 220-225, 248-256, 384-397, 401-403, 409-412, 421-422, 451-470, 520-522, 532-548, 559-571, 573-576, 778-792, 809-819, 905
  - `PromptComposer.swift`: 52, 83-84, 116-129
  - Others: `Models.swift:9`, `Screenshotter.swift:6`, `25-28`, `HotKey.swift:31`, `99-101`, `PointModeController.swift:54`, `AppDelegate.swift:88-107`, `153`, `163`, `ChatPanel.swift:30-36`, `155`, `README.md:119-120`, `203-206`, `AGENTS.md:157-164`
- Scope: one repository, which matches `3-prd.md`. No expansion into other repositories.
- Edge cases: boundary values, invalid inputs, failure paths, concurrency, authorization, and resource limits are listed. The blocking findings above mark the gaps.

### Refuted by verification

- Codex claim 5, at the blocking tier. A `[look, click]` reply maps the click against the picture the model saw, and the target read and the gate still apply before the click. The result is not wrong, so it is kept only as a non-blocking suggestion.

### Cross-model disposition

Round 4

- codex:
  - Adopted, blocking: the target read skips windows at layer 20 and above. Confirmed at `ElementReader.swift:80`, `904` and `Screenshotter.swift:25-28`.
  - Adopted, blocking: `isEditable` accepts settable non-text values on the `typeAt` path. Confirmed at `ElementReader.swift:573-576`, `384-397`, `734-741`.
  - Adopted, blocking: the first request has no input watch. Confirmed at `6-design.md:52`, `322`, `428`.
  - Adopted, blocking: no data path for the pointed-area line on whole-display turns. Confirmed at `PromptComposer.swift:52` and `Models.swift:3-11`.
  - Adopted at a lower tier, as a suggestion: `look` semantics in a batch. Its blocking tier was refuted, because coordinates map against the picture the model saw (`6-design.md:513`, `648`, `799`).
- agy: skip. The prompt was over the agy size cap.

REQUEST CHANGES
