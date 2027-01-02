---
topic: act-anywhere-loop
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `6-design.md` revision 6 against the design template, the decision-record rules, and the code it cites. The structure is complete, and the round 6 fixes are consistent across the transition table, rules B and C, Ownership, and decisions 13, 16, 17, and 34. One blocking gap remains. The design never redefines `ChatViewModel.canStopRun`, and that predicate decides what the panel's own Esc does while the panel holds the keyboard. Under the `paused(.wieldHasKeys)` pause, the panel holds the keyboard by definition. There, Esc closes the panel. The transition table says Esc changes nothing.

### Findings

**issue (blocking):** The panel's own Esc path is not walked for a paused run, and `canStopRun` has no new definition. The transition table says Esc on a `paused` loop is "same: Wield holds no Esc, so the key goes to the front app". Decision 34 says "Esc does not stop it, and Stop does." In `paused(.wieldHasKeys)`, a Wield window is key (decision 28, line 1063), and the run Esc hotkey is released (line 1179). So Esc reaches `ChatPanel.sendEvent`, which calls `onCancel` (`ChatPanel.swift:30-36`). `onCancel` calls `model.stop()` when `canStopRun` is true, and `close()` otherwise (`ChatPanel.swift:102-104`). Today `canStopRun` reads only the `ActionRun` phases `.running` and `.waiting` (`ChatViewModel.swift:56-58`). A paused run's `ActionRun` is `stopped(.paused)`, so a literal port gives false, and Esc closes the whole panel with its transcript. That contradicts the table row. Also, `.waiting` gains associated values (line 285), so the current expression does not compile, and you must invent a rule. The rule must reach three surfaces: the panel Esc (`ChatPanel.swift:102-104`), the input bar Stop (`ChatView.swift:129`), and the `ended` row's "second Esc closes it". It must also say what Esc at the key panel does in `paused`. Recurring class: view-model predicates built on `ActionRun` phases. Decision 19 (line 908) redefines `isActing` only. `canStopRun` and `ChatView.canStop` (`ChatView.swift:127-129`) get no rule. With `isActing` true while paused, the input bar shows a Stop button that `canStop` disables. Decision 19 and Armstrong (failure isolation): a keystroke in the draft destroys the session.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:381

**suggestion (non-blocking):** State whether `isStreaming` turns on while a loop turn streams (`thinking`). The design does not say. That flag drives the input bar's Stop (`ChatView.swift:127-129`) and the bubble's waiting spinner (`ChatView.swift:94`). If it stays off, the input bar Stop is disabled during `looking` and `thinking`, unless the `canStopRun` rule from the blocking finding covers those phases. Clear Naming and Explicit Error Handling: the implementer has to guess which control stops a loop turn.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:908

### Checks

- Template sections present: Current state, Desired end state with edge cases, Caller examples, Interface, Patterns to follow, Decisions made, Experiments (E1 to E4, with all five fields), Out of scope, Surfaces (entry modes and execution paths, each `no` with its reason), Open questions (deferred), Risks (compatibility, performance, rollout, operations, production signals). Met.
- Decision audit: each decision names its rejected alternatives, its trade-off, and the surfaces that change together. Decision 6 carries a scored heuristic, with Risk and Reversibility weighted 57 of 100. Assumptions are marked. Met.
- Edge cases: boundary values, invalid inputs, failure paths, concurrency, authorization, and resource limits are all walked. One gap: the panel Esc in `paused` (blocking finding).
- Rule reach: the Surfaces tables map every safeguard. The panel's local Esc handler is a surface the tables omit.
- Scope: one repository, as `5-research.md` implies. Met.
- Spot-checked citations, all accurate: `ChatViewModel.swift:48-58`, `93`, `107-112`, `128-161`, `143`, `157`, `211-252`, `268-271`; `ElementReader.swift:74`, `80`, `88`, `94-95`, `191-196`, `220-225`, `248-256`, `399-412`, `421-422`, `451-470`, `472-488`, `520-522`, `532-548`, `559-576`; `Actions.swift:115`, `136-140`, `242-295`, `396-446`, `487-495`; `ChatPanel.swift:30-36`, `155`, `183-201`; `ChatView.swift:238-263`; `HotKey.swift:31`, `71-101`, `112-126`; `AppDelegate.swift:72`, `84`, `88-107`; `AGENTS.md:145-146`, `152-164`.

### Refuted by verification

- A possible finding was that a loop built paused under a look blocker has no defined Continue. Refuted: rule C (lines 394-398) ends it as `cannotLook`, and the table test arguments cover it (line 423).
- A possible finding was that the Esc hotkey stays unheld after Approve. Refuted: `holdsEsc` is true in `asking` and `acting` (lines 404-405), so Approve changes nothing.
- A possible finding was that decision 2 miscounts the `imagePNG` sites. Refuted: `AppDelegate.swift:84` and `102` match the cited lines.

### Cross-model disposition

Round 7:

- codex: skip, prompt over cap. No call was made.
- agy: skip, prompt over cap. No call was made.

REQUEST CHANGES
