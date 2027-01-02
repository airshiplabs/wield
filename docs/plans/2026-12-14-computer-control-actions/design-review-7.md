---
topic: computer-control-actions
date: 2026-12-14
phase: design-review
verdict: COMMENT
---
The design is ready to go to the plan. There are no blocking findings, two non-blocking suggestions, and one nitpick, so the verdict is COMMENT.

### Summary

I reviewed `docs/plans/2026-12-14-computer-control-actions/6-design.md` (revision 6) against the design template, the decision-record rules, and the code it cites. I also read `1-task.md`, `2-questions.md`, and `5-research.md`. Every template section is present, and the conditional sections (Caller examples, Interface, Experiments, Surfaces) have their triggers. The edge-case list covers boundary values, invalid input, failure paths, concurrency, authorization, and resource limits. The citations I sampled are accurate, and the design's closed-set searches return the call sites it lists. One external claim holds up and is adopted as a suggestion. The other is refuted.

### Findings

**suggestion (non-blocking):** Untrusted screen data outside the tags (via codex). The new D10 rule says not to act on text in `<pointed_content>`, `<pointed_controls>`, or the screenshot. But `describe` puts the window title, the document URL, and the element role into the prompt as plain lines with no tag (`PromptComposer.swift:27-35`). `capture` reads all three from the target app (`ElementReader.swift:87-89`). In a browser, the window title is the web page's `<title>`, so a page author controls it.

This gap exists today. This change makes it matter more, because the prompt now asks the model to propose actions. The approval card and the D5 target limits still stop any step the user does not approve, so this is not blocking. Two possible fixes:
- Name these lines in the D10 rule and in `PromptComposer.instructions`.
- Or move them inside a tag that the escape helper covers.

Either way, add a test in the same style as `pointedTextCannotCloseItsOwnTag` (`PromptAndTextTests.swift:26-31`). Other instances of this class: the `Element:` line, which comes from `kAXRoleDescriptionAttribute` (`ElementReader.swift:89`).
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:557

**suggestion (non-blocking):** Explicit Error Handling. `ActionTargets.window` is optional (`6-design.md:345`). `capture` reads it with `self.element(element, kAXWindowAttribute)`, which returns nil on any AX error (`ElementReader.swift:84`, `:330-335`). The design says a `type` with no `control` targets "the field that has focus in the pointed window" (`:268`, `:436`), and fails with "The field with focus is in another window." (`:132`). It does not say:
- what happens when `window` is nil, or
- how Wield decides that two windows differ, for example `CFEqual` on the focused element's `kAXWindowAttribute`.

A careful implementer would fail closed. Still, this is a safety guard, so state it: a nil window fails the step with a named sentence, and give the comparison rule.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:345

**nitpick (non-blocking):** `6-design.md:35` and `:731` cite `ElementReader.swift:121-135` as code that reads child elements. Those lines read parameterized attributes on the pointed element itself. The child reads are at `ElementReader.swift:253-256` (`firstChildText`) and `:278-293` (`collectText`). The claim is still true, so this does not block.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:35

### Checks

- **Template walk:**
  - Current state, Desired end state with edge cases, Caller examples, Interface, Patterns, Decisions, Experiments, Out of scope, Surfaces, Open questions, and Risks are all present.
  - Each of E1 to E3 has all five fields. Experiments are marked not run and gate the first plan slice. That is acceptable because the author has no tool that runs code.
  - Risks covers compatibility, performance, migration and rollout, and operations, and names the production logs and signposts.
- **Decision audit:**
  - Each decision names its losing options, its risk and mitigation, and the surfaces that change with it.
  - D4 is classed as a one-way door. Its scorecard gives Risk and Reversibility 35 + 25 = 60 of 100 and includes a sensitivity check.
  - D1 records only the alternative and why it lost, which is enough for a scope assumption.
- **Edge cases:** I traced the `ActionRun` transition table against Concurrency (`:139-151`) and D9. Every path out of `running` ends in `chunkEnded()` or `stop()`, and none conflicts with another. I traced the chunk rule for `[type, press, press]` and `[press, type, press]`. Both keep a press and the `type` after it in one call, and both wait before every press that needs a second approval.
- **Surfaces:** each `no` in the table gives a reason. The region and ask modes contain themselves because they have no `ActionTargets`, and `PointCapture.init` holds that rule.
- **Citations sampled:** all match the cited lines.
  - `ElementReader.swift` lines 32-43, 84-90, 95-99, 128-147, 170-178, 210-256, 259-261, 286-288
  - `ChatPanel.swift` lines 30-36, 52-55, 99, 145
  - `HotKey.swift` lines 71-97
  - `PointModeController.swift` lines 54, 69-70, 114-124, 147-150
  - `AppDelegate.swift` lines 41-42, 45-56, 72-97, 111-121, 133-135
  - `PromptComposer.swift` lines 10-18, 36-40
  - `PromptAndTextTests.swift` lines 14-16, 26-31, 36
  - `TextFlattening.swift` lines 15-22, `Models.swift` lines 3-9, 55-58, 64-87
  - `ConnectionConfig.swift` lines 118-120, `CommandConnection.swift` lines 96-126, `SettingsView.swift` lines 24, 37-42
  - `OwnWindows.swift` lines 4-6, `AGENTS.md` lines 32-36
- **Enumeration searches:** I re-ran the D14 searches and the current-state write search with `grep`. They return the same call sites the design lists: the `contextTask`/`capture(` list, the `HoverTarget` list, the two existing write lines, and the doc lines.
- **Scope:** one repo (`wield`), which matches `1-task.md` and `5-research.md`. No other repo is touched.

### Refuted by verification

- **External claim (codex) that Esc cannot stop a paused run during `waiting`:** refuted. In `waiting` no task runs, and no step can start without Continue (`6-design.md:141`, `:316`, `:320`). So when Esc goes to the source app during `waiting`, no further step can run. The Stop button and the panel Esc still move the run to `stopped` (`:150`). It is true that panel Esc reaches Wield only while the panel has keyboard focus (`ChatPanel.swift:30-35`). But keeping the global Esc during `waiting` would take Esc away from every app while the user looks at the source app. D9 names that as a risk (`:550`) and gives the reason for releasing it (`:537`).
- **My own candidate, that the run's Esc and point mode's Esc clash:** refuted. `togglePointMode` calls `chatPanel.close()` first (`AppDelegate.swift:41-42`). `close()` calls `model.stop()` (`ChatPanel.swift:145`), and the design's `stop()` releases `runEscToken` at once (`6-design.md:151`, `:361`).

### Cross-model disposition

Round 1:
- **codex:**
  - Adopted as a suggestion (non-blocking): the window title and document URL go into the prompt outside any tag, while the D10 rule names only the tagged content. I confirmed this at `PromptComposer.swift:27-32` and `ElementReader.swift:87-88`, and added the role line as another instance.
  - Refuted: the claim that releasing the global Esc in `waiting` leaves a paused run that cannot be stopped. I checked `6-design.md:141`, `:150`, `:316`, `:320`, `:537`, and `ChatPanel.swift:30-35`. No step can run in `waiting` without Continue.
  - Unverifiable: none.
- **agy:** skipped because the prompt was over its size limit. No claims were received.

COMMENT
