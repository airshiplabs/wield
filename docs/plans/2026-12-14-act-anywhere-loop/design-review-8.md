---
topic: act-anywhere-loop
date: 2026-12-14
phase: design-review
verdict: COMMENT
---
**Verdict: 💬 COMMENT**

### Summary

I reviewed `6-design.md` revision 7 for the act-anywhere loop. Revision 7 makes three changes: `canStopRun` now reads the loop, a new table gives each panel predicate a value per loop phase, and `isStreaming` is now true in `thinking`. The design is approvable, and I found no blocking issue. Every section the template requires is present, and each decision names its rejected alternatives, its trade-off and the files that change with it. The edge cases cover boundary values, invalid input, failure paths, concurrency, authorization and resource limits. The citations I checked match the code. One small missing edit and one wording gap remain, and neither blocks.

### Findings

**suggestion (non-blocking):** The `.stopping` comparison in the card's "Not run" mark is missing from the list of phase matches that must change. Decision 19 says `stop()` and `runChunkEnded` (`ChatViewModel.swift:120`, `123`, `255`) must match a phase by its case, because `waiting`, `stopping` and `stopped` now carry values. It does not list `ChatView.swift:298`, which compares `run.phase != .stopping`. With `stopping(StopReason)`, that comparison no longer compiles. The fix is obvious, and the compiler will flag it. Still, the decision says its predicate grep gives a complete list, so this line belongs in its "match by case" sentence. This is an Explicit Error Handling and Low Coupling gap: the enumeration is incomplete.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:933 (cites `Sources/Wield/Panel/ChatView.swift:298`)

**nitpick (non-blocking):** The "User message" column does not say what `loop` holds during the request from a later user message. The Ownership table keeps a loop "until the next `send()`" (line 504). The column covers "while no loop is live" (line 909). The predicate values come out the same whether `loop` is nil or an old `ended` loop, so nothing breaks. One clause saying whether `send()` sets `loop` to nil would remove the ambiguity.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:909

### Checks

- Template walk: every required section is present. The conditional sections apply and are present: Caller examples and Interface (new reply format and `ElementReader.run` signature), Experiments (E1 to E4, five fields each), and Surfaces (three entry modes, two connection kinds, six execution paths, with each `no` explained). Risks has the compatibility, performance, rollout, operations and production-signal bullets.
- Decision audit: decisions 19 and 34, which revision 7 touched, each name rejected alternatives and give the reason. Each is marked "Assumption — chosen without user review" and lists the surfaces that change with it. Decision 6 is a one-way door and has a weighted scorecard: Risk and Reversibility together weigh 57, and the sensitivity test is stated.
- Edge cases: Esc or ⌘W at the key panel while paused (line 113), the `ended` column timing for a cancelled chunk (lines 909 and 930), and a second Esc closing the panel are all walked. `act_interrupt` tests Esc at the key panel while paused (line 1018) and in `thinking` (line 1015).
- Surfaces: the new rules reach both the transition table (line 380) and the Surfaces row (line 1287).
- Citations I checked, all correct:
  - `ChatViewModel.swift:48-58`, `87`, `93`, `107-112`, `143`, `155-157`, `268-271`
  - `ChatPanel.swift:30-36`, `52-54`, `102-104`, `155`, `193`
  - `ChatView.swift:94`, `127`, `129-133`, `166-175`, `238-274`, `321`
  - `ElementReader.swift:74`, `80`, `88`, `94-95`, `179-244`, `193-196`, `220-225`, `248-256`, `399-422`, `520`, `542`, `559`, `573`, `734`, `781`, `809`, `904-905`
  - `Actions.swift:115`, `133-140`, `242`, `396-446`, `489`
  - `HotKey.swift:99-126`
  - `README.md:103-104`, `119-120`, `203-206`
  - `AGENTS.md:157-164`
  - `CHANGELOG.md:25-35`
- Enumeration commands: I ran three of the design's greps. Decision 1's grep lists the four files it names. Decision 2's `imagePNG` grep lists the six files and lines it names. Decision 19's predicate grep returns only matches the table or the line 933 note accounts for, except `ChatView.swift:298` (first finding).
- Scope: the design stays in one repository, `airshiplabs/wield`. No `4-repos.md` exists.
- Tool deviation: the session had no Grep tool. I used Bash for read-only `ls`, `grep` and `sed` only, and changed no files.

### Refuted by verification

- I checked whether the panel Esc and the run hotkey could both call `stop()` and close the panel on one Esc. Line 932 states that ordering as unproven (moderate confidence), `act_interrupt` tests it, and decision 19 gives a fallback. Line 1340 in Risks records it. It is already deferred, so it is not a defect.
- I checked whether a paused run that ignores Esc in another app breaks `3-prd.md` criterion 12. Decision 34 records this on purpose, with rejected alternatives and a reason, at lines 1205-1207. Esc at the key panel still stops a paused run (decision 19). Nothing is left unstated.

### Cross-model disposition

Round 8, codex: skip, prompt over cap. No claims to judge.
Round 8, agy: skip, prompt over cap. No claims to judge.

COMMENT
