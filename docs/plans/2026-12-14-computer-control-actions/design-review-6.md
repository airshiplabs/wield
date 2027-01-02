---
topic: computer-control-actions
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `docs/plans/2026-12-14-computer-control-actions/6-design.md` (revision 5) against `1-task.md`, `2-questions.md`, `5-research.md`, the design template, and the decision-record rules. The design is complete. It has every template section, decisions with scored alternatives, a full edge-case walk, five-field experiment records, and accurate citations. One self-contradiction blocks it. The D5 unique-name rule treats controls as different when their kinds differ. But the card wording shows three text kinds with one phrase, so the card cannot name each accepted control alone. The D4 Risk score depends on that guarantee.

### Findings

**issue (blocking):** Interface Integrity (Liskov contract), via codex. The unique-name key and the card wording do not match. `canTarget` calls two controls different when their `Kind` differs (6-design.md:279, :426). But `wording` shows every `type` with `control` as "the text field "<label>"" (6-design.md:285). `Kind` has three text kinds: `textField`, `textArea`, and `comboBox` (6-design.md:276). Take a `textField` "Comment" and a `textArea` "Comment" in one pointed area. Both pass `canTarget`, and both show the same card line. This breaks the stated contract that a step uses a control only "when the card can name it alone" (6-design.md:12). D5 also says the D4 Risk score depends on the card (6-design.md:436). The same gap exists for `press`: the Interface gives no wording per kind, only the example "Click the button "Reply"". The implementer must invent words for `popUpButton`, `menuButton`, `checkBox`, `radioButton`, and `link`, and two kinds can get the same word. Fix it in one of two ways:
- Key `canTarget` on the word that the card shows.
- Make `wording` name each `Kind` with its own word, and list those words in the Interface.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:285

**suggestion (non-blocking):** Clear Naming / ambiguity. D5 says a text control never takes its label from its value (6-design.md:425). Then it says that when the label fields are empty, "the label helper reads child text, as `describe` does" (6-design.md:427). In web text areas and `contenteditable` fields, the child `AXStaticText` nodes hold the value (`firstChildText` at `Sources/Wield/Capture/ElementReader.swift:253-256`). So an unlabeled text control can get its content as its label. The control then passes `canTarget` when it should be refused as `unlabeledControl`. A second `type` into it then fails the D5 check, which D5 lists as a lost alternative (6-design.md:438). State whether the child-text fallback leaves out `takesText` kinds.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:427

### Checks

- Template walk: every section is present and specific. That covers Current state, Desired end state with edge cases, Caller examples, Interface, Patterns to follow, Decisions made, Experiments, Out of scope, Surfaces, Open questions (deferred), and Risks. Risks covers compatibility, performance, migration and rollout, operations, and production signals.
- Decision audit: D1 to D17 each name lost alternatives, a risk with a mitigation, and surfaces. D4 is a one-way door with a weighted heuristic. Reversibility plus Risk is 60 of 100. The totals are correct (71, 84, 87, 50). The sensitivity claim holds: D stays ahead of B while 2E/5 > R/5, so E > 12.5 when R is 25.
- Edge cases: the design walks boundary values, invalid inputs, failure paths, concurrency, authorization, and resource limits. Deferrals appear in Out of scope.
- Surfaces: the table covers three selection modes, and every `no` states a reason.
- Citations spot-checked and accurate:
  - `ElementReader.swift`: 32-43, 81-99, 118, 128-147, 152, 173-176, 210-222, 232-236, 253-261, 286-288
  - `ChatPanel.swift`: 30-36, 52-55, 99, 144-150
  - `HotKey.swift`: 71-97
  - `PointModeController.swift`: 54, 69-70, 147-150
  - `AppDelegate.swift`: 41-42, 45-56, 72-97, 111-121, 133-135
  - `ChatViewModel.swift`: 26-89
  - `ChatView.swift`: 121, 150-160
  - `TextFlattening.swift`: 15-22
  - `PromptAndTextTests.swift`: 14-16, 36
  - `ConnectionConfig.swift`: 106-122
  - `OwnWindows.swift`: 4-6
  - `Models.swift`: 3-9, 55-87
  - `AGENTS.md`: 27-36
  - `README.md`: 45, 58, 111-123, 162-179
  - `SettingsView.swift`: 24, 38
- D14 closed sets: I ran the same patterns again with `grep -rnE`. The `contextTask|capture\(|...` set and the `HoverTarget\(|...` set match the listed lines exactly.
- Scope: the design stays in one repo, `wield`, and adds no other repo. This matches `1-task.md` and `5-research.md`.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 1.

codex:
- Adopted at Blocking: a `textField` and a `textArea` with the same label both pass the unique-name rule, but get the same card wording. I confirmed this at 6-design.md:276, :279, and :285. I also extended it to the `press` wording, which has no per-kind words.
- Refuted as blocking: the claim that removing the global Esc hotkey during `waiting` makes a pending run impossible to stop. In `waiting`, no task runs, and no step can run without a click on Continue (6-design.md:151, :303, :307). So Esc that reaches the source app cannot let any further step run, and the PRD rule "no further step" still holds. The Stop button and the panel Esc still move the run to `stopped`. Holding the hotkey through an open-ended wait would block Esc in every app, which is the risk at 6-design.md:526. D9 states the choice at 6-design.md:513. No finding was emitted.

agy:
- Skip: prompt over cap. No call was made this round.

REQUEST CHANGES
