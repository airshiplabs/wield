---
topic: act-anywhere-loop
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `docs/plans/2026-12-14-act-anywhere-loop/6-design.md`, revision 2, against the design template, the decision-record rules, and the code it cites. The structure is complete, the decision 6 scorecard math is correct, and every citation I checked holds. Two safety guarantees have gaps, and an implementer acting on the text as written would leave both open. First, an approved `key` step can reach a different app. Second, a `typeAt` can type into a control that its click did not focus. Both claims came from codex, and I confirmed each in the design and the code.

### Findings

**issue (blocking):** Decision 27, blast-radius criterion. An approval for a `key` step does not bind the app when Wield cannot read the focused element. `focusTarget(in:)` returns `StepTarget?` (line 354). It is built on `focusedElement(in:)`, which returns nil when the app reports no focused element (`ElementReader.swift:520-522`). For a `key` step the pid comes from the frontmost app (line 636), and that pid lives only inside `StepTarget`. Here is the failure case. App A has no readable focus, so the ask stores `target: nil`. The user switches to app B, which also has no readable focus. The gate compares `nil == nil` (line 767), passes, and posts the approved Return into app B. This breaks the promise at line 867 ("no key reaches the new app") and the authorization rule at lines 111-112 that an approval covers the app. The design never says when `focusTarget` returns nil, and nothing keeps the pid outside the optional. This is a consequential unsupported guarantee. Via codex, confirmed at the lines cited.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:354

**issue (blocking):** Decisions 5 and 6, rule 8. The design assumes that a click at an editable element moves keyboard focus to that element, and nothing checks this. Line 539 states it: "there a click places the cursor." Before each character, `InputPoster.type` checks only for a cancel and for a key Wield window (line 403). It does not check which element has focus. On macOS, the first click on a window of an inactive app can activate the window without focusing the field under the click. The run releases the panel, but it never activates the target app (lines 52, 693). The 1,000 characters then go to the control that already had focus. Line 596 rejects another option because keys "into whatever has focus" can fire single-letter shortcuts, so this path has the hazard the design rejected there. The Risks entry at line 1047 covers only where the cursor lands in Safari and Chrome web fields. It does not cover whether focus moves at all. The design adds no check, test, or deferral for this. The code already polls the focused element after a press (`hasNewFocusedField`, `ElementReader.swift:511-518`), so a check after the click is feasible. Via codex, confirmed at the lines cited.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:538

**suggestion (non-blocking):** A real user's pointer movement pauses the run in two places the design does not walk.
- To type in the panel, the user first moves the pointer across other apps' windows. The global monitor sees those `.mouseMoved` events and pauses the run (line 674). This conflicts with lines 105 and 883, which say "pointer steps keep running" while the user types a draft.
- After Approve or Continue, `approved()` puts the loop back in `acting` (line 319), and the watcher restarts (line 317). If the user moves the mouse off the panel before the approved step posts, the run pauses and drops that step.

The verify cases cannot show either case. `InputSynthesizer.click` warps the cursor straight to the panel point (`InputSynthesizer.swift:44-53`), so the "panel typing, no pause" case at line 819 passes. Record both cases in `## Risks` or `## Open questions (deferred)`. Line 1048 covers only movement while Wield thinks.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:105

**suggestion (non-blocking):** The design does not say how a lone `[{"action": "done"}]` parses with no scope (Ask Without Pointing). Line 62 says that reply ends the task with no step. Line 76 says "any step still throws `.cannotAct`" with no scope. Today the scope check runs on any non-empty list (`Actions.swift:136-140`). If `done` counts as an entry there, a reply that follows the new prompt shows "you did not point at anything" as an error. State that `done` alone parses under every scope.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:76

**suggestion (non-blocking):** Clear Naming. Decision 8 says the rule pauses "after Wield typed text in the task", but it does not say which steps set `typedSinceButton`: `typeAt`, `type` with or without a control, or `replace`. The decision also does not say whether `press` on a button resets it, as a coordinate `click` does. List the steps that set the flag and the steps that reset it, so that `stepTaken` and the `StepRiskTests` agree.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:619

### Checks

- Template sections: all present. Current state, Desired end state with edge cases, Caller examples, Interface, Patterns to follow, Decisions made, Experiments (E1 to E3, each with all five fields), Out of scope, Surfaces, Open questions (deferred), and Risks (compatibility, performance, migration and rollout, operations).
- Decision audit: every decision names an alternative it rejected and what the chosen option gives up. Decision 6 is a one-way door. Its weights sum to 100, and Risk plus Reversibility is 57. I recomputed the totals (50.4, 67.8, 75.0) and the 4.25 tie point, and both match.
- Surfaces: the entry-mode table and the table of six execution paths map each safeguard and give a reason for each "no". The two blocking findings are gaps inside the `key` and `typeAt` columns, not missing columns.
- Citations spot-checked, all accurate: `ChatViewModel.swift:48-54, 107-112, 128-161, 143, 229-252, 268-271`, `ElementReader.swift:179-262, 384-397, 401-412, 421-422, 451-470, 483-484, 520-522, 532-548, 559-571`, `HotKey.swift:31, 71-101`, `Actions.swift:115, 133-180`, `Screenshotter.swift:6, 19-37`, `InputSynthesizer.swift:6, 31-42, 80-93`, `app.py:689-692`, `AGENTS.md:157-164`, `README.md:103-104, 119-120`.
- Scope: one repository, as `5-research.md` implies. I found no scope creep.
- Tool use: at the start I ran one read-only `ls` of the artifact directory through Bash, against the brief's Read/Grep/Glob rule. It changed nothing. All other evidence came from Read.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 3

- codex
  - Adopted, blocking: an approved `key` step can compare two unreadable focus targets as equal across apps, because the pid lives only inside the optional target. I confirmed this at `6-design.md:354`, `636`, `767`, `867` and `ElementReader.swift:520-522`. This is the first finding above.
  - Adopted, blocking: coordinate typing assumes the click focuses the field and checks nothing after the click, so the text can reach the control that had focus before. I confirmed this at `6-design.md:403`, `538-539`, `596`, `1047`. This is the second finding above.
- agy: skip. The prompt was 108,642 bytes, over the 49,152-byte agy cap, so the runner made no call.

REQUEST CHANGES
