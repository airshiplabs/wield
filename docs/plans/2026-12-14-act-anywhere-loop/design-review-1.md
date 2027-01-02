---
topic: act-anywhere-loop
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `docs/plans/2026-12-14-act-anywhere-loop/6-design.md` against the design template, the decision-record rules, and the cited source. The design has every required section, records the alternatives for each decision, and walks edge cases in detail. Its citations matched in every spot-check. Six safety and contract gaps block approval. A coordinate `type` clicks with no classification. The `press` fallback clicks with no re-check of the label. An approval is tied to a step index, not to a target. Typing while the panel has keyboard focus is checked only for `key` steps. The dragged-region path has no executor targets. A pause during typing contradicts decision 13. Five of these touch the consequential-step pause or the rule that Wield posts no input onto its own windows. All are in scope for the design author.

### Findings

**issue (blocking):** Decision 6 fails the "names its blast radius" criterion. `typeAt` clicks the point before it types (6-design.md:454). But the `StepRisk.approvalReason` rules classify a click only for `click` and `press` (rule 5, 6-design.md:495-500). They classify `typeAt` only when its text holds a line break (rule 3, 6-design.md:493). So a `typeAt` with one line of text at a point over a "Send" button falls through every rule and runs. Its first event is an unclassified click on Send. This breaks the guarantee at 6-design.md:86 and `3-prd.md` criteria 6 and 8. The design must classify the implicit click with the rule 5 target rules, or refuse `typeAt` when the target is not a text field, text area, or combo box. Via codex, confirmed at the cited lines.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:493

**issue (blocking):** Decision 10 relies on a guarantee that the code does not give. The gate classifies a `press` from the label scanned at point time (6-design.md:532), and that label can be several turns old (Out of scope, 6-design.md:703). The Accessibility path is safe because `checkedFields` reads the label again and refuses a changed control (`ElementReader.swift:530-546`). But `press` throws `press-action` at `ElementReader.swift:409-410`, before `checkedFields` runs at line 412. The fallback at 6-design.md:540 and 6-design.md:61 then clicks the frame center with no label check and no new classification. `press-action` is the Chrome web-button case, which is the main purpose of this fallback. A wizard button scanned as "Next" that now reads "Submit" gets a real click with no pause. The fallback must run the label check, or hit-test the frame center and send that target through the gate again. Via codex, confirmed at the cited lines.
file: Sources/Wield/Capture/ElementReader.swift:409

**issue (blocking):** Decisions 11 and 20 tie an approval to a step index, not to the target the user approved. While a run waits, the input watcher is off (6-design.md:348, `watchesInput` at 6-design.md:249). The user can therefore switch apps or the page can change, and nothing pauses the run. After Approve, the new chunk re-reads the target, but "the gate told the step is approved" (6-design.md:628) lets the step go with no comparison. A coordinate click then lands on whatever is at x, y now, possibly in another app. A `key` step then goes to whichever app now has keyboard focus. The existing code guards the Accessibility case with the message "changed after you approved the step" (`ElementReader.swift:541-546`). The coordinate path has no such guard. The design must say what Wield compares after Approve (target kind, label, app) and what happens on a mismatch, such as asking again. Via codex, confirmed, and extended here to `key` steps.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:628

**issue (blocking):** A rule reaches one surface and not the others, with no reason given. The check that a Wield window has keyboard focus covers only `key` steps (6-design.md:64). Line 6-design.md:79 lets the user click the panel during a run with no pause. Two other paths post keyboard events: the 12 ms per character `typeAt` (6-design.md:454 and 6-design.md:93, up to 12 s) and the keyboard fallback for `type` (6-design.md:540). If the user clicks the panel during either one, the remaining characters go to the panel's draft. A line break in approved text then sends that draft as a new message. This breaks "Wield never posts input onto its own windows" (6-design.md:84 and the new `AGENTS.md` rule at 6-design.md:678). The design must apply the `panel-has-keys` check before typing and between characters, or state why it does not. Via codex, in a narrower form. The part of that claim about "another app" is refuted below.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:64

**issue (blocking):** Two contracts conflict on the dragged-region surface. The Surfaces table promises coordinate steps for a dragged region (6-design.md:720). The executor needs a non-optional `ActionTargets` (6-design.md:291-292), and `ActionTargets` needs a `pid` (`ElementReader.swift:38-43`). The region capture returns `targets: nil` and has an optional `ownerPID` (`AppDelegate.swift:88-106`). The region scope reason also still tells the model to "Tell the user to point at the element instead" (`AppDelegate.swift:95-97`). The prompt renders that text as "Wield cannot act here" (`PromptComposer.swift:83-84`). The implementer must invent both the executor targets and the new prompt text. The design must state how a region run gets its targets, or make `targets` optional for coordinate steps, and rewrite the region reason. Via codex for the targets. The prompt-reason gap is my own finding.
file: Sources/Wield/AppDelegate.swift:106

**issue (blocking):** The design contradicts itself on a pause during typing. On an interrupt, a coordinate `type` "fails with 'Stopped after typing N of M characters'" (6-design.md:72). Every failed step ends the run (6-design.md:68, decision 23 at 6-design.md:650). But decision 13 says a pause ends the `ActionRun` as `stopped(.paused(why))`, and Continue looks again (6-design.md:565-571). `3-prd.md` criterion 10 needs Continue or Stop after a pause. When the user moves the mouse during a 12 s `typeAt`, the design gives two outcomes: the run fails, or the run pauses. The design must state which one wins, and the `ActionRun` and `TaskLoop` transitions for it.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:72

**suggestion (non-blocking):** Three questions can be answered by observation: marker survival in `NSEvent.cgEvent` (decision 12), key status after `releaseKeyboard()` (decision 14), and `CGPreflightPostEventAccess` following the Accessibility grant (decision 17). The Risks section defers each one with a fallback (6-design.md:747-748), so this does not block. An `## Experiments` record per question, with all five fields, would make slice 1's proof explicit.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:747

**nitpick (non-blocking):** In decision 6, the sensitivity line says A beats C "only when the Risk weight falls under 5". With the other weights fixed, the two totals are equal near a Risk weight of 4.25. The conclusion does not change.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:486

### Checks

- Template sections: Current state, Desired end state with edge cases, Caller examples, Interface, Patterns to follow, Decisions made, Out of scope, Surfaces, Open questions, and Risks are all present. Experiments is absent, and the Risks section defers each observable question (see the suggestion). Met.
- Decisions: each decision names rejected alternatives and changes-together lists. Decision 6 uses a one-way door scorecard. I recomputed the totals 50.4, 67.8, and 75.0, and Risk plus Reversibility is 57 of 100. Met, except for the blast-radius gaps in findings 1 to 3.
- Edge cases: boundary values, invalid inputs, failure paths, concurrency, authorization, and resource limits are enumerated at 6-design.md:37-95. There are gaps at findings 3, 4, and 6.
- Surfaces: the table exists. The dragged-region column has a promise with no executor support (finding 5).
- Citations spot-checked and accurate: `Actions.swift:115` and `487-495`, `ElementReader.swift:74`, `88`, `94-95`, `384-397`, `409-422`, `530-546`, `778-792`, `905`, `1113-1154`, `Screenshotter.swift:6` and `25-28`, `ChatPanel.swift:30-36` and `155`, `Permissions.swift:10-16`, `AGENTS.md:157-164`, `README.md:119-120` and `203-206`, `OwnWindows.swift:4-6`, `ScreenGeometry.swift:15-22`.
- Enumeration commands: the `imagePNG` grep gives the six files that decision 2 lists. The decision 1 grep gives the four files it lists. The same grep over `scripts` and `.claude/skills` finds nothing more.
- Scope: one repository, `airshiplabs/wield`, as `1-task.md` and `5-research.md` imply. No scope creep. Met.

### Refuted by verification

- The codex claim that the keyboard fallback can send text into another app: when the user switches apps by click or keystroke, that input reaches the global monitor (6-design.md:556) and pauses the run, and a coordinate `type` stops between characters (6-design.md:72). The design covers the other-app part. Only the Wield-panel part stands, as finding 4.

### Cross-model disposition

Round 1

- codex
  - Adopted, blocking: the implicit click in `typeAt` is unclassified. Confirmed at 6-design.md:454 and 6-design.md:493-501 (finding 1).
  - Adopted, blocking: the `press` fallback skips the label check. Confirmed at `ElementReader.swift:409-412` and `546` (finding 2).
  - Adopted, blocking: an approval does not bind to the re-read target. Confirmed at 6-design.md:628 and 6-design.md:348. Extended to `key` steps (finding 3).
  - Adopted in part, blocking: keyboard posting while the Wield panel has keys. Confirmed at 6-design.md:64 and 6-design.md:79 (finding 4). The "another app" part is refuted against 6-design.md:556 and 6-design.md:72.
  - Adopted, blocking: region captures have no `ActionTargets` for the executor. Confirmed at `AppDelegate.swift:106` and `ElementReader.swift:38-43` (finding 5).
- agy
  - Skip: the prompt was over the agy size cap, so no call was made.

REQUEST CHANGES
