---
topic: computer-control-actions
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `docs/plans/2026-12-14-computer-control-actions/6-design.md` (revision 4) against `1-task.md`, `2-questions.md`, `5-research.md`, the design template, and the decision-record rules. The design has all the template sections. Its decisions name alternatives and blast radius, and its edge-case lists are long. The D4 scorecard arithmetic and its sensitivity check are correct. The citations I spot-checked match the code. Three gaps remain in what the approval card guarantees, and I confirmed each one in the doc:

- A cached control is not checked again at press time.
- Controls with the same label cannot be told apart.
- In a proposal with more than one text step, the card shows the wrong "replacing" text for the later steps.

Each gap lets the user approve one thing while Wield does another. All three came from codex, and I confirmed each one myself.

### Findings

**issue (blocking):** Authorization, consequential unsupported guarantee (Liskov, interface contracts). The card names a control by kind and label at approval (`6-design.md:151`). The `press` closure checks only `kAXEnabledAttribute` before it presses (`6-design.md:400`, `:556`). The control handles come from one scan at capture (`6-design.md:399`), and no step needs a second approval when a `press` follows a `press` (`6-design.md:395`). A web app can keep an AX element alive and change its role or label after an earlier step, or after a delay before Run. A toggle button such as Mute/Unmute or Archive/Unarchive is one case. The press then runs on a control the user did not approve, and nothing fails. The only stated mitigation, "element errors fail loud" (`6-design.md:519`), covers an invalid element but not a reused one. The D4 Risk score of 5, "never" (`6-design.md:379`, `:389`), relies on this guarantee. Required: read the role and label again in the `press` closure and fail when they differ from the approved `PointControl`, or state the gap in `## Risks` and `## Out of scope` and score D4 again. Via codex, confirmed at the lines above.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:400

**issue (blocking):** Authorization, consequential unsupported guarantee. D5 rejects naming a control in words because "Two buttons with the same label make that ambiguous" (`6-design.md:405`). But each `PointControl` carries only `id`, `kind`, and `label` (`6-design.md:254`). The prompt list shows lines like `3. button: Reply` (`6-design.md:184`), and the card shows only kind and label (`6-design.md:151`, `:262`). With two controls of the same kind and label, the model has nothing to choose between them, and the card gives the user nothing to check. One example is a "Reply" or "Resolve conversation" button on each message in a thread that the user widened to. The numbered list moves the ambiguity from Wield to the model and the user. It does not remove it. The D4 Risk score of 5 (`6-design.md:379`) relies on this guarantee too. Required: give duplicates context that tells them apart (for example the nearest ancestor's text, or a position), or refuse a `press` on a duplicate label, or record the gap as a risk and an out-of-scope item. Via codex, confirmed at the lines above.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:405

**issue (blocking):** Self-contradiction between the card text and what runs. `ActionRun` holds one `replacing` value, set from `context.text` when the proposal arrives (`6-design.md:272`). Every `replace` line on the card gets that value (`6-design.md:262`). But `ElementReader.run` moves `edit` after each done text step within the same call (`6-design.md:312`, `:513`). For example, take `[replace("B"), replace("C")]` against captured text `"A"`:
- Step 2 replaces `"B"`.
- The card shows "Replace "A"" for both steps.

A `type` into the edit element followed by a `replace` has the same problem. This contradicts the Authorization rule that the card line shows the text the step replaces (`6-design.md:149`). Nothing in the parser refuses more than one `replace` (`6-design.md:74`, `:87-98`). Required: work out the expected range text for each step when the proposal arrives, or have the parser refuse a second text step on the edit element. Via codex, confirmed at the lines above.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:272

**nitpick (non-blocking):** Clear Naming. The doc says `<start>` is "the first 48 characters" (`6-design.md:70`, `:149`). `TextFlattening.snippet` collapses all whitespace into single spaces. For text over 48 characters, it keeps 47 and adds "…" (`Sources/WieldCore/TextFlattening.swift:15-22`). The card shows the right text, but the prose should match the function.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:70

### Checks

- Template sections: Current state, Desired end state, Caller examples, Interface, Patterns to follow, Decisions made, Experiments, Out of scope, Surfaces, Open questions (deferred), and Risks are all present. Met.
- Conditional sections: Caller examples and Interface are present because the change alters a shared interface. Surfaces is present because the design has three selection modes, and every `no` gives a reason. Experiments has all five fields for each of E1 to E3. Met.
- Decision records: each decision names its lost alternatives, risk, mitigation, and surfaces. D4 is a one-way door. Risk and Reversibility weigh 60 of 100. The scores add up to 71, 84, and 87, and the sensitivity threshold of Effort weight above 12.5 is correct. Met. The risk scores rest on the guarantees in the first two findings.
- Edge-case enumeration: boundary, invalid input, failure, concurrency, authorization, and resource limits are all walked. The gaps are the three blocking findings.
- Citations spot-checked and accurate:
  - `ElementReader.swift:32-43`, `:81-93`, `:95-99`, `:128-147`, `:170-178`, `:210-236`, `:258-293`
  - `HotKey.swift:71-97`
  - `ChatPanel.swift:30-36`, `:52-55`, `:84-150`
  - `ChatViewModel.swift:26-89`
  - `AppDelegate.swift:41-56`, `:68-121`, `:133-135`
  - `PointModeController.swift:54`, `:64-74`
  - `ConnectionConfig.swift:118-120`
  - `PromptAndTextTests.swift:14-36`
  - `TextFlattening.swift:15-18`
- D14 closed set: I ran the stated pattern with `grep -rnE` over `Sources Tests`. It returns the listed lines exactly, plus the `ShellEnvironment.capture` lines that the doc excludes by name. The `HoverTarget` set also matches. Met.
- Scope: one repo (`wield`), which matches `1-task.md` and `5-research.md`. No scope creep.

### Refuted by verification

The codex claim that removing the global Esc during `waiting` is blocking (`6-design.md:476`, `:136`) is refuted. In `waiting`, no task runs, and no step runs until the user clicks Continue (`6-design.md:136`, `:284`). So an Esc that reaches the source app cannot cause a step to run. The design states the trade-off: it releases the hotkey so that Esc is not taken from every app while the card waits (`6-design.md:476`, `:489`). The Stop button still moves the run to `stopped`.

### Cross-model disposition

Round 1, codex:
- Adopted, blocking: a cached control is pressed with no check of its role or label (`6-design.md:400`, `:519`, `:379`).
- Adopted, blocking: duplicate labels cannot be told apart in the prompt or on the card (`6-design.md:254`, `:405`, `:151`).
- Adopted, blocking: one stored `replacing` value goes stale for later text steps in the same proposal (`6-design.md:272`, `:312`, `:513`, `:149`).
- Refuted: global Esc is released during `waiting`. No step can run without Continue (`6-design.md:136`, `:284`, `:476`, `:489`).

Round 1, agy: skipped because the prompt was over the size cap. No claims to judge.

REQUEST CHANGES
