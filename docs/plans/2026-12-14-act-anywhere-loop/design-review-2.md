---
topic: act-anywhere-loop
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `docs/plans/2026-12-14-act-anywhere-loop/6-design.md` (revision 1) against `1-task.md`, `3-prd.md`, and the cited source. The document has every section the design template requires. The decisions name their alternatives, and the decision 6 scorecard arithmetic is correct. Five safety defects block approval:

- A Stop can come too late to keep a step from starting.
- A model `key` step can fire Wield's own hotkeys.
- The keyboard fallback for `type` can overwrite selected text.
- Experiment E1's fallback turns off the typing interrupt.
- An approval for a target Wield cannot read carries over to a changed target.

Four of the five came from the codex pass, and I confirmed each one in the source.

### Findings

**issue (blocking):** Failure isolation (Armstrong) and PRD criteria 10 and 12. Decision 20 checks for a cancel at step 1, then awaits the target read on the queue (step 2) and the gate on the main actor (step 3). After that it does the step with no second check. The current code puts the check right before the send, because "the send is the last point where a Stop can keep a step from starting" (`ElementReader.swift:191-196`). The target read alone can take several 0.5 s Accessibility timeouts (`ElementReader.swift:74`). `InputPoster.click` and `scroll` do no cancel check (design line 387). As a result, a Stop, an Esc, or a pause that comes during the read or the gate still lets the click post. Step 5 (the fallback gate, then the post) has the same gap. Add a cancel check after each gate call and before each Accessibility send or `InputPoster` call, and add a test that stops during the target read. Via codex.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:732-736

**issue (blocking):** Interface contract (Liskov). A model `key` step can match one of Wield's own Carbon hotkeys. Here is the chain of evidence:

- `InputPoster` copies `InputSynthesizer`, which posts at `.cghidEventTap` (`InputSynthesizer.swift:92`, design line 438).
- A key posted that way fires Wield's Esc hotkey. The scenario at `scripts/verify/app.py:689-692` relies on this to cancel point mode (`PointModeController.swift:54`).
- `HotKeyCenter.fire` dispatches by hotkey id only (`HotKey.swift:98-100`, `110-123`). The marker filter in decision 12 reaches `InputWatcher` only.

So `{"action": "key", "key": "escape"}` runs with no ask under rule 5 (line 562) and fires the run Esc hotkey, which the loop holds (line 410). That calls `stop()`, and the run ends as stopped by the user. The Escape probably never reaches the target app, because a Carbon hotkey takes the event (moderate confidence).

The class is "a model key combination equal to a registered Wield hotkey". The other instances are the defaults ⌃⌥Space and ⌃⌥⇧Space (`HotKey.swift:9-19`). A `space` step with `control` and `option` asks under rule 5, and on Approve it opens point mode instead of reaching the target. A user-set hotkey can be any of the combinations the step format allows. Record a decision for this collision, with a test. The codex pass rated it a non-blocking suggestion. My own check against `app.py:689-692` raises it to blocking.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:562

**issue (blocking):** Consequential unsupported guarantee (data loss). Decision 10 sends key events for a `type` that failed with check `cursor`. The `typeText` contract keeps selected text and adds at the selection's end (`ElementReader.swift:472-473`). Check `cursor` fires in two places:

- At line 484, when Wield cannot read the selection in a field that holds text.
- At line 672, when the app did not move the selection to the cursor.

In both cases the field's live selection is unknown or is not a collapsed cursor. Key events replace a selection that holds text. `README.md:198-199` says Safari and Chrome ignore selection writes in web fields, and caller example 5 is that exact case: a Safari field that holds text. Nothing in the design says where the keys land. Add a constraint (for example, fall back only when a fresh read shows a zero-length selection at the end), an experiment, or an explicit acceptance in `## Risks`. The `not-settable` path is safe, because it comes only after `selectionPlaced` returned true with a zero-length range (`ElementReader.swift:670-673`, `726`). Via codex.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:634

**issue (blocking):** Self-contradiction. Alternative B in E1 ignores every event "while `InputPoster` posts, plus 50 ms". A typing step posts one character every 12 ms (line 519), so each window opens again before it closes. The watcher is then blind for the whole step, up to 12 s for 1,000 characters. Under B, the `act_interrupt` case that presses a key during a 200-character `typeAt` (line 786) cannot pause. The Surfaces row "Stops in the middle on user input" (line 953) and decision 29 also fail. Slice 1 switches to B if E1 fails (line 892), so E1 must say what happens to typing steps under B. One option is to refuse coordinate typing. Another is to accept the gap and record it in `## Risks`. Via codex.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:889

**issue (blocking):** Consequential unsupported guarantee (authorization). Line 110 says an approval "does not carry to ... a changed target", and line 821 says each option "keeps a changed target from running without a new approval". `StepTarget ==` compares only `appPID`, `kind`, `label`, `isSecure`, `isEditable`, and `frame` (lines 272-280). Rule 10 asks exactly when Wield cannot read the target: "Wield cannot tell what is at x, y", or "an element that is not a control" (lines 568-572). Such a target has `kind` nil and `label` nil. Its `frame` is nil or the frame of a container, such as Chrome's web area (Risk line 976). Any other unreadable element of the same app at the point then compares equal, so a page change while Wield waits goes undetected. State this limit and choose a behavior: a constraint, a test, or a deferral in `## Risks`. Via codex, narrowed (see `### Refuted by verification`).
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:823-825

### Checks

- Design template sections are all present: Current state, Desired end state with edge cases, Caller examples, Interface, Patterns, Decisions, Experiments (three records with all five fields), Out of scope, Surfaces (two tables), Open questions, and Risks (compatibility, performance, rollout, operations, metrics). Met.
- Decision audit: every numbered decision names a rejected alternative and a trade-off or risk. Decisions 23 and 25 come from the PRD or `AGENTS.md`, and the document says so. Met.
- Decision 6 is a one-way door. Risk 35 plus Reversibility 22 is 57, which is over 50. I recomputed the totals 50.4, 67.8, and 75.0, and the tie at a Risk weight of 4.25. All are correct. Met.
- Edge-case enumeration covers boundary values, invalid inputs, failure paths, concurrency, authorization, and resource limits. Met, except the gaps in the findings above.
- Rule reach (Surfaces): the cancel gap (finding 1) and the hotkey collision (finding 2) reach the `key` and pointer paths, and the Surfaces table records neither. Not met.
- Citation spot checks are accurate: `ChatViewModel.swift:48-50`, `128-161`, `219-252`; `Actions.swift:115`, `133-142`, `487-495`; `AppDelegate.swift:88-107`, `334-335`; `AGENTS.md:145-146`, `152-164`; `ChatPanel.swift:30-36`, `155`, `185-200`; `ElementReader.swift:74`, `88`, `191-196`, `258-262`, `399-470`, `532-571`, `670-674`, `778-819`, `1113-1140`; `README.md:198-206`.
- Scope: one repository, `airshiplabs/wield`, matching `1-task.md`. Met.

### Refuted by verification

- Codex finding 2 also said that when both target reads return nil, the approval carries to another app. Interface line 340 defines nil as "no window under the point", so neither read has an app. That part is refuted. The same-app part stands as blocking finding 5.
- My own concern was that `InputPoster` cannot see a cancel when it reads `Task.isCancelled` on the main actor. A main-actor hop from inside the run task still reads that task's cancel state. I dropped it.
- My own concern was that the `not-settable` keyboard fallback overwrites a selection. `not-settable` comes only after `selectionPlaced` set a zero-length range (`ElementReader.swift:670-673`, `726`). I dropped it.

### Cross-model disposition

Round 2.

codex:
- Adopted, blocking: the keyboard fallback after a failed selection placement can replace selected text. I confirmed it at `ElementReader.swift:472-484`, `672` and `README.md:198-199` (finding 3).
- Adopted, blocking, narrowed: an approval for a target with no element identity carries to a changed element in the same app (finding 5). The other-app part is refuted at design line 340.
- Adopted, blocking: no cancel check stands between the target read and gate awaits and the step's execution. I confirmed it at `ElementReader.swift:191-196` and design lines 387 and 732-736 (finding 1).
- Adopted, blocking: E1 alternative B suppresses interrupts for a whole typing step. I confirmed it at design lines 519, 786, 889, and 953 (finding 4).
- Adopted, raised from suggestion to blocking: Wield's own posted Escape fires its Carbon hotkey. I confirmed it at `InputSynthesizer.swift:92`, `app.py:689-692`, and `HotKey.swift:98-123`, and I added the ⌃⌥Space instances (finding 2).
- Unverifiable: none.

agy:
- skip: the prompt was over the agy cap of 49,152 bytes, so no call ran.

REQUEST CHANGES
