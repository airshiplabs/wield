---
topic: act-anywhere-loop
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed revision 5 of `/Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/docs/plans/2026-12-14-act-anywhere-loop/6-design.md` against the design template, the decision-record rules, and the code-standards review lens. The design is complete in structure. Its decisions name alternatives and blast radius, and every citation I checked is accurate. One blocking gap is left: Continue on a paused run has no defined path when Wield cannot look. The `TaskLoop` interface forces a look turn there that decision 17 says never exists. The other findings are non-blocking.

### Findings

**issue (blocking):** Decisions 13, 17, and 34, plus the `TaskLoop` interface, do not cover Continue when a look blocker applies. The implementer must invent the transition, the status text, and the test.
- `resume()` always moves paused to looking (`6-design.md:345`). Only `batchEnded` takes `lookBlocker` (`6-design.md:341`, `808-809`).
- Both blockers can meet a paused run:
  - With Screen Recording off, an Accessibility-only batch runs while the watcher is live (`6-design.md:807`, `1203`).
  - With an API connection that has `acceptsImages: false`, the run gets "its one batch" (`6-design.md:539`, `1186`).
  - Decision 34 builds a run already paused, before any batch, for either connection (`6-design.md:1099`).
- With `.connection`, Continue starts a look turn with a look note and no picture. Decision 17 says "no such turn exists" (`6-design.md:811`).
- With `.screenRecording`, no `TaskLoop` method moves looking to `ended(.cannotLook)`. `fail(_:)` gives `.failed` instead.
- The pause status line still promises "Continue looks at the screen again." (`6-design.md:164`).
- ADR criterion: blast radius. The "Changes together" line of decision 17 (`6-design.md:812`) leaves out `resume`, the Continue path, and a `TaskLoopTests` case for a pause under each blocker.

file: /Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/docs/plans/2026-12-14-act-anywhere-loop/6-design.md:345

**suggestion (non-blocking):** The Interface does not say how `describe` words a `.wholeDisplay` picture for a command connection. Today `.file` reads "A screenshot of what they pointed at is saved at <path>" (`PromptComposer.swift:75-76`). The design gives only the "is attached" sentence for `.wholeDisplay`. A command connection needs the path. Give the `.file` wording for both coverages.

file: /Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/docs/plans/2026-12-14-act-anywhere-loop/6-design.md:361

**suggestion (non-blocking):** Decision 16 does not cover a run that pauses with `stepsTaken == 20`. An interrupted step counts (`6-design.md:1015`), so a pause during the 20th step leaves `stepsLeft` at 0. Continue then spends a model turn on a reply whose steps cannot run. State whether that run ends at the limit or still offers Continue, and add the `TaskLoopTests` case.

file: /Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/docs/plans/2026-12-14-act-anywhere-loop/6-design.md:798

**nitpick (non-blocking):** The Ownership row for the global monitor stops it on "a reply with no steps". Decision 34 item 3 also stops it on a parse error, a connection error, and Stop during the first request (`6-design.md:1101`). Make the row match.

file: /Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/docs/plans/2026-12-14-act-anywhere-loop/6-design.md:446

**nitpick (non-blocking):** Decision 14 calls `releaseKeyboard()` "at loop start" (`6-design.md:774`). Decision 34 builds some loops already paused (`6-design.md:1099`). It is not stated whether a loop built paused releases the keyboard, or waits for Continue to do it (`6-design.md:1010`).

file: /Users/matthew/code/airshiplabs/wield/.claude/worktrees/busy-moore-5e9788/docs/plans/2026-12-14-act-anywhere-loop/6-design.md:774

### Checks

- Template sections:
  - Present: Current state, Desired end state with edge cases, Caller examples, Interface, Patterns to follow, Decisions made, Experiments, Out of scope, Surfaces, Open questions (deferred), and Risks.
  - Caller examples and Interface are required, because the reply format, `ElementReader.run`, and the verify interfaces change.
  - Surfaces is required for three entry modes and two connection kinds. Each `no` gives a reason.
  - Experiments E1 to E4 each have all five fields.
  - Risks covers compatibility, performance, rollout, and operations, with log signals.
- Decisions: met, except the blast-radius gap in the blocking finding.
  - All 34 decisions name rejected alternatives and trade-offs, and they mark assumptions.
  - I recomputed decision 6's one-way-door scorecard. Totals are 50.4, 67.8, and 75.0. Risk plus Reversibility weigh 57 of 100. The A and C tie at a Risk weight of 4.25 is correct.
- Edge cases: the design covers boundary values, invalid inputs, failure paths, concurrency, authorization, and resource limits. The gap is Continue under a look blocker (blocking finding).
- Rules on every surface: both Surfaces tables map each safeguard to each mode and execution path, with reasons.
- Citations spot-checked, all accurate:
  - `ChatViewModel.swift`: 48-50, 69-114, 93, 107-112, 128-161, 143, 157, 211-252, 268-271.
  - `ElementReader.swift`: 38-43, 49-58, 74-95, 179-256, 399-436, 451-470, 481-484, 520-576.
  - `Actions.swift`: 115, 133-180, 396-495.
  - `AppDelegate.swift`: 72, 84, 88-107, 128, 142, 153, 163.
  - `Models.swift`: 3-28. `PromptComposer.swift`: 10-35, 52, 83-84, 116-129. `HotKey.swift`: 31, 71-101, 112-126.
  - `InputSynthesizer.swift`: 6, 31-53, 68-93. `app.py`: 689-692, 735-745. `SettingsView.swift`: 38, 47, 148, 184.
  - `README.md`: 45-48, 59-69, 103-107, 119-124, 135-139, 203-210, 223-232. `AGENTS.md`: 145-146, 152-153, 157-164. `SKILL.md`: 33-40, 70, 73-74.
- Scope: the design stays in one repository (`airshiplabs/wield`), and no `4-repos.md` exists. I found no scope creep.
- I did not run decision 1's and decision 2's enumeration greps, because this review allowed no shell.

### Refuted by verification

- Possible finding: a paused run holds no Esc, which breaks `3-prd.md` criterion 12. Refuted. Decision 34 records this as a decision, with the rejected alternative and the reason (`6-design.md:1104-1107`).
- Possible finding: decision 25's README and SKILL line ranges are wrong. Refuted. Each cited range holds the claim the design names.
- Possible finding: the line "A key event while a Wield window is key pauses the run" leaves out the `key` target read. Refuted. Decision 32 covers it at `6-design.md:1057`.

### Cross-model disposition

Round 6:
- codex: skipped. The prompt was over the size cap, so no call was made. I judged no claims.
- agy: skipped. The prompt was over the size cap, so no call was made. I judged no claims.

REQUEST CHANGES
