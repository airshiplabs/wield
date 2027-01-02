---
topic: computer-control-actions
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
### Summary

I reviewed revision 2 of `6-design.md` against `1-task.md`, `2-questions.md`, and `5-research.md`. The document has every section the template needs. Its decisions name their alternatives, and the file citations I checked are accurate. Two blocking defects remain. A Stop lets a second run start while the stopped run's task is still alive. The Risks section also claims that path 1 cannot lose input silently, and one case shows that claim is false. The design author owns both fixes.

### Findings

**issue (blocking):** Stop turns Send and Run back on before the stopped run's task ends, so two run tasks can overlap and the old task can release the new run's Esc hotkey. Principle: Armstrong, failure isolation.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:301

- `isActing` comes from the run's phase only (`:301`). `stop()` moves the run to `stopped` at once (`:266`, `:304`). `canSend` adds only `!isActing` (`:130`).
- The step in flight runs to its end (`:132`). In a hung app, each AX call waits for the system default timeout (`:586`). During that time, the user can send, get a new proposal, and click Run.
- `runActions` then writes a new token into the single `runEscToken` slot and starts a second `runTask` (`:302`).
- When the old task ends, it unregisters `runEscToken`, which now holds the new run's token, and sets it to nil (`:303`). It also stores its targets and `context.text` "in any phase", over the new run's state.
- The AX calls of the two tasks can interleave on one field. Each `onQueue` call is a separate `queue.async` (`Sources/Wield/Capture/ElementReader.swift:95-99`).
- D9 lists this same token loss as the revision 0 defect it fixed (`:443`). The claim at `:128` covers Continue only. The concurrency list (`:124-138`) does not cover a new Run after a Stop.
- The design needs a rule for this case, or a recorded decision with its consequence. Found via codex, and I confirmed it at the lines above.

**issue (blocking):** The guarantee that path 1 never loses input silently is false. This is a consequential unsupported guarantee about data loss.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:583

- Take a change inside the edit range that keeps the text the same length. It happens after the V0 read (D7 step 2, `:406`) and before the selected-text write (step 4, `:408`). An example: the user selects one character in the range and types another, or the app autocorrects one.
- The V0 offsets still match. Wield selects the range, the read-back is equal, and Wield writes the new text.
- V1 then equals V0 with the range replaced, so `WriteVerdict.compare` gives `.applied` (`:248`). The card reads "Done", and the user's change is gone.
- A change outside the range, or one that changes the length, does give `.unexpected`. The defect covers only the case above.
- The same false claim appears at `:136` ("A change before the V1 read gives `.unexpected`"). The Authorization bullet at `:147` names only the path 2 gap.
- The design needs a constraint, a test, or an explicit deferral for this gap, as it already has for path 2. Found via codex, and I confirmed it at the lines above.

**suggestion (non-blocking):** The rule "A step that has not made its first AX write does not start" (`:132`) is stronger than the mechanism at `:294` can give.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:294

- `run` checks `Task.isCancelled` in its async code. A closure already sent to the queue still runs after a cancel (`ElementReader.swift:95-99`).
- While the panel is open, the run is the only user of the queue, so the window is short. `run` reports that step, so the summary stays correct.
- Two fixes would work: define "started" as "sent to the queue", or check a cancel flag inside the queue closure. Found via codex. I downgraded it from blocking to non-blocking.

**suggestion (non-blocking):** The start of a text step is unclear when `kAXFocusedAttribute` cannot be set.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:294

- `:294` says that a step starts at "the focus write in D7 step 1".
- D7 step 1 makes that write only "when it is settable" (`:405`). When it cannot be set, the first write is the selected-range write in step 4.
- The design does not say which write marks the start, or where the cancel check goes then. The implementer has to guess.

### Checks

- **Template sections:** all present. These are Current state, Desired end state, Caller examples, Interface, Patterns to follow, Decisions made, Experiments, Out of scope, Surfaces, Open questions (deferred), and Risks.
- **Conditional sections:** all triggered and present.
  - Caller examples and Interface, because the change alters `ElementReader.capture` and `PointContext`.
  - Surfaces, because there are three selection modes.
  - Experiments E1 to E3, for questions only a run can answer.
- **Decision audit:** D1 to D15 each name the lost alternatives, the risk and its fix, and the surfaces that change together.
  - D4 is a one-way door with a scorecard. Risk and Reversibility weigh 60 of 100.
  - I recomputed the D4 sensitivity claim. D leads B while the Effort weight is above 12.5 (0.4w > 5), which matches the design.
  - D14 lists the closed set of call sites with the commands that found them.
- **Edge-case enumeration:** the design covers boundary values, invalid inputs, failure paths, concurrency, authorization, and resource limits (`:69-160`). Two concurrency gaps remain. Both are blocking findings above.
- **Surfaces:** each `no` in the safeguard table gives a reason. The region and ask modes say what keeps them separate (`:569`).
- **Citation spot-check:** I checked these citations, and all are accurate.
  - `ElementReader.swift`: `:10-17`, `:32-43`, `:63-67`, `:81-93`, `:95-99`, `:128-147`, `:160-166`, `:173-176`, `:210-222`, `:232-237`, `:262-274`, `:278-293`
  - `ChatViewModel.swift`: `:26`, `:32-35`, `:43-89`
  - `ChatPanel.swift`: `:7`, `:30-36`, `:52-55`, `:84-99`, `:144-150`
  - `AppDelegate.swift`: `:41-56`, `:72-97`, `:111-121`, `:133-135`
  - `HotKey.swift`: `:71-97`
  - `PointModeController.swift`: `:54`, `:64-74`
  - `Models.swift`: `:3-9`, `:55-58`, `:64-87`
  - `PromptComposer.swift`: `:10-18`, `:36-40`
  - `PromptAndTextTests.swift`: `:14-16`, `:26-31`, `:36`
  - `ChatView.swift`: `:121`, `:150-160`
  - `SettingsView.swift`: `:24`, `:38`
  - `AGENTS.md`: `:27-36`
  - `OwnWindows.swift`: `:4-6`
  - `site/index.html`: `:111-112`
- **Scope discipline:** the design stays in one repo, `wield`, as `1-task.md` and `5-research.md` say. `site/` is out of scope with a reason. There is no scope creep.
- **Code-standards lens:** WieldCore keeps the pure logic, and `ElementReader` keeps the AX code (functional core, imperative shell). The design adds no parallel queue (D8). The limits are named constants (D12).

### Refuted by verification

- **Claim refuted: the codex cancellation claim is blocking.** I confirmed the mechanism at `ElementReader.swift:95-99`: a closure already sent to the queue still runs after a cancel. The blocking tier does not hold. The run is the only user of the queue while the panel is open, and `run` reports the step that ran, so the summary stays correct. I kept it as a non-blocking suggestion.

### Cross-model disposition

**Round: current design-review round**

**codex**
- **Adopted, blocking:** Stop turns Send and Run back on while the stopped run's task is still alive. As a result, the old task can release the new run's Esc token and write over newer targets. I confirmed it at `6-design.md:301-304` and `:128`, and at `ElementReader.swift:95-99`.
- **Adopted, non-blocking (downgraded from blocking):** the cancel check does not reach a closure already on the reader queue. I confirmed the mechanism at `ElementReader.swift:95-99`. The blocking tier is refuted for the reason under "Refuted by verification".
- **Adopted, blocking:** the path 1 guarantee is false for a same-length change inside the edit range after V0. I confirmed it at `6-design.md:583`, `:136`, `:248`, and `:406-409`.
- **Refuted:** none outright.
- **Unverifiable:** none.

**agy**
- **Skipped:** the prompt was over the size cap, so agy made no call.

REQUEST CHANGES
