---
topic: computer-control-actions
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
### Summary

I reviewed revision 3 of `6-design.md` against `1-task.md`, `2-questions.md`, and `5-research.md`. The verdict is REQUEST CHANGES because of one blocking finding. The design says three times that a `type` never replaces text and that path 1 loses only changes inside the edit range. The write in D7 step 4 does not support either claim. The design has every section the template requires. Its decisions name alternatives, trade-offs, and blast radius. Every citation I spot-checked is correct. The other three findings are non-blocking.

### Findings

**issue (blocking):** The doc states a data-loss guarantee that its own write path does not give. Lines 12 and 148 say a `type` "never replaces text". Line 138 says "A path 1 `type` replaces no text, so it loses nothing there". Line 609 says "On path 1 of a `replace`, only a change inside the edit range is lost." In D7 step 4 (`:413`), Wield sets `kAXSelectedTextAttribute`, and that write replaces whatever is selected when it lands. The batched read before it checks the selection, but the gap at `:416` stays open. If the app or the user moves or widens the selection in that gap, a `type` replaces the selected text. A `replace` overwrites text outside the edit range. The compare then gives `.unexpected`, but only after the text is gone. Line 571 defers the general guarantee. Lines 12, 138, 148, and 609 then assert narrower bounds, and those bounds are false. This is a consequential guarantee that nothing supports, and a reader relies on these bounds for the README Limits text (D13). Fix: in Concurrency, Authorization, and `## Risks`, state that a selection change in the gap can lose text anywhere in the field, for `type` and `replace` alike. Also remove "never replaces text" as an unconditional claim, or add a constraint that makes it true. Corroborated via codex.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:138

**suggestion (non-blocking):** For command agents, the line "Do not use your own tools to act on the user's screen" is the only control on what the agent's own tools can do. The design does not say so. Line 613 says "The approval card is the control that holds", but that card covers only Wield's own steps. The Goose preset runs `goose run --no-session -q ...` (`Sources/WieldCore/Connections/ConnectionConfig.swift:118-120`). Wield launches the agent and writes the prompt before any card can exist (`Sources/WieldCore/Connections/CommandConnection.swift:96-126`). Today's code already has this exposure (`README.md:117-119`), so this change does not add the path. But the design now invites action requests, which makes the path more likely. Name the agent-tool path in the Safety risk, and add "restrict agent tools in `ConnectionConfig`" as a lost alternative in D10, citing `## Out of scope` line 575. Via codex.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:613

**suggestion (non-blocking):** The flow that D4 scores, a `type` followed by `press Send`, may be impossible to build. The control scan keeps enabled nodes only (`:384`), and many chat apps keep Send off until the field holds text. Wield also scans controls once, at capture. In Caller example 2, step 7 (`:184`), Gmail's reply Send button does not exist until after Reply is pressed. So `7. button: Send` cannot be in the list, and the parser refuses the step. D11 already accepts that the control list is stale after a press (`:487`). Either use a caller example whose Send control exists at capture, or keep disabled controls and check that they are enabled at press time. Either way, say which apps can reach the D4 second-approval state. Via codex, extended with the capture-time gap.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:384

**suggestion (non-blocking):** When the edit element is an ancestor, D6 has no rule that the selection must overlap the pointed child. Step 2 gives an ancestor no paragraph (`:394`). Step 4 then makes any non-empty selection the range when no paragraph exists (`:396`). This matches how `readableText` already prefers the selection (`Sources/Wield/Capture/ElementReader.swift:259-261`). But pointing at paragraph A while paragraph B is selected edits B. For an empty `replace`, the card reads "Delete the text you pointed at" (`:70`) and never shows B. Show a snippet of the text being replaced on the card, or require the selection to overlap the pointed child's frame. Via codex.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:396

### Checks

- Template sections: Current state, Desired end state with edge cases, Caller examples, Interface, Patterns to follow, Decisions made, Experiments, Out of scope, Surfaces, Open questions, and Risks are all present. Risks covers compatibility, performance, rollout, operations, and production signals.
- Decision audit: D1 to D16 each name lost alternatives, a risk with mitigation, and surfaces. D4 is classed as a one-way door and has a weighted scorecard and a sensitivity test. Closed sets record their `rg` enumeration commands (D14).
- Edge cases: the doc walks boundary values, invalid inputs, failure paths, concurrency, authorization, and resource limits. Deferrals are in `## Out of scope`.
- Surfaces: three selection modes, with a reason for each `no`. No safeguard reaches one mode and silently misses another.
- Citation spot-checks (all correct): `ElementReader.swift:32-43`, `:55-60`, `:63-67`, `:81-99`, `:117-168`, `:173-176`, `:210-244`, `:258-293`; `ChatPanel.swift:7`, `:30-36`, `:52-55`, `:88-99`, `:144-150`; `HotKey.swift:71-97`; `AppDelegate.swift:41-56`, `:63-121`, `:133-135`; `PointModeController.swift:54`, `:64-74`, `:114-150`; `ChatViewModel.swift:26-89`; `PromptComposer.swift:10-40`; `PromptAndTextTests.swift:14-16`, `:36`; `ChatView.swift:150-160`; `SettingsView.swift:38`; `README.md:45`, `:117-119`; `AGENTS.md:27-36`; `Models.swift:3-9`, `:55-58`, `:64-87`.
- Scope: one repo (`wield`), which matches `1-task.md` and `5-research.md`. `site/` is excluded on purpose.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 3

codex:
- Adopted, blocking: a selection moved between the batched read and the `kAXSelectedTextAttribute` write breaks the stated loss bounds. I confirmed this at `6-design.md:12`, `:138`, `:148`, `:413`, `:416`, and `:609`.
- Adopted, non-blocking: command-agent tools are controlled only by a prompt line, while line 613 calls the approval card the control. I confirmed this at `ConnectionConfig.swift:118-120` and `CommandConnection.swift:96-126`. It is pre-existing exposure and already stated at `README.md:117-119`, so it does not block.
- Adopted, non-blocking: skipping disabled controls blocks the type-then-Send flow. I confirmed this at `6-design.md:384`, and I added the capture-time gap from Caller example 2, step 7.
- Adopted, non-blocking: with an ancestor edit element, a selection that does not overlap the pointed child becomes the range. I confirmed this at `6-design.md:394-396` and `:70`.

agy:
- Skip: the prompt was over agy's size cap, so agy did not run this round.

REQUEST CHANGES
