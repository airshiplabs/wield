---
topic: computer-control-actions
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `docs/plans/2026-12-14-computer-control-actions/6-design.md` against the design template, the decision-record rules, and the cited code. Every section the template requires is present. The citations I checked match the code, and the D14 call-site list matches the `rg` output exactly. Four blocking defects remain, and all four are in the text write path (D6 and D7). As written, the design can write to the wrong text or overwrite text the user did not point at. In both cases the step can still report "Done".

### Findings

**issue (blocking):** D6 uses a paragraph range that the current code has already cut to 4,000 characters. As a result, the `.tooLong` refusal at `6-design.md:67` can never happen for a single long paragraph. `paragraphTarget` searches only ±2,000 characters around the hit (`ElementReader.swift:128-130`) and builds `absolute` inside that window (`:137-147`). Take a 6,000-character paragraph with no line breaks. `HoverTarget.paragraphRange` (`6-design.md:214`) covers at most 4,000 characters and starts and ends mid-paragraph. D6 step 3 (`6-design.md:303`) makes that cut range the edit range. Step 5 (`:305`) then measures the cut text, so it never exceeds 4,000 characters. The model sees a fragment that starts mid-word and is not told so. The "rest of the field unchanged" guarantee then applies to an arbitrary window, not to the paragraph the user pointed at. The design must either record that the range was cut (a cut range gives `.tooLong`) or find the full paragraph range before it applies the limit. This was found independently and confirmed via codex.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:303

**issue (blocking):** D7 counts any change in the value as success. Path 1 sets the selected range and then the selected text (`6-design.md:314`). Nothing reads the selected range back. An app that accepts the range write but ignores it will write the new text over the old selection or at the old caret. The value changes, so the step reports "Done" (`:316`). D3 gives the read-back as the protection against apps that ignore AX writes (`:267`). That only works for writes that change nothing, not for writes that land in the wrong place. The decision rejects an exact compare because of non-breaking spaces (`:318`). It does not consider a normalized compare of prefix + new text + suffix, or a check that the selected range really moved. The consequence is silent damage to the user's document, which breaks the PRD criterion that the rest of the field stays unchanged (`3-prd.md:29`). This was confirmed via codex, and my check added the missing read-back of the selected range.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:316

**issue (blocking):** For `type`, path 1 "sets the selected text at the caret" (`6-design.md:315`). That line also claims Wield "never overwrites text the user did not point at". The claim depends on the selection being empty, and the design does not make sure of that. A listed text control or a newly focused field can hold a selection that is not empty. Many fields select all their contents when they get focus. Setting `kAXSelectedTextAttribute` replaces that selection, the value changes, and the step reports "Done". The design must say where the insertion point is, for example by collapsing the selected range before the write, or by refusing when the selection is not empty. That rule then reaches E2 and the wording on the card.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:315

**issue (blocking):** D6 step 1 can choose an editable ancestor up to 3 levels above the pointed element (`6-design.md:301`). Steps 2 and 3 then apply `paragraphRange` and the selection overlap test to that element (`:302-303`). `paragraphRange` is a UTF-16 offset into the pointed `AXTextArea` (`ElementReader.swift:118`, `:144-147`), not into an ancestor's value. The design gives no rule for mapping those offsets, and it does not say to drop `paragraphRange` when the editable element is not the pointed element. An implementer has to invent that rule. Applied as written, the read-back and the write target a different substring than the one the user pointed at. This was confirmed via codex. The path is rare, because only a pointed `AXTextArea` gets a `paragraphRange`.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:301

**suggestion (non-blocking):** D11 refreshes `EditTarget` and `context.text` only after a `replace` that finishes (`6-design.md:356`). A `type` into the edit element (a listed control, or the focused field when that field is the edit element) changes its value. The next `replace` then fails the stale-text guard (`:313`), and the next turn's prompt shows old text. The failure is loud and writes nothing, so this is not blocking. A refresh after either text action would match the reason D11 gives for itself at `:358`. Via codex.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:356

**suggestion (non-blocking):** `ActionRun.record` moves the phase to `.waiting` from inside the `report` callback (`6-design.md:207`), and Continue is accepted in `.waiting` (`:99`). `ElementReader.run` returns the updated targets only after that point (`:219`), and the run task's `defer` unregisters the run's Esc hotkey (`:332`). A Continue that lands in that window would start the next chunk with old targets. The first task's `defer` could also unregister the hotkey that Continue just registered. The window is very short. Saying that the phase moves to `.waiting` only after the chunk's `run` returns and its targets are stored would close it. Via codex.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:207

**suggestion (non-blocking):** `PointCapture.targets` is optional (`6-design.md:217`), and the parser checks steps only against `ActionScope`. No line says that an `.element` scope always comes with targets that are not nil. If capture builds an `.element` scope but no targets, the card can show Run for steps that `ElementReader.run` cannot take (`:442`). State that invariant, or map a nil `targets` to `.unavailable`.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:217

**nitpick (non-blocking):** The edge cases cover a stopped stream that holds a partial block (`6-design.md:73`). They do not say whether a full block that arrived before the user pressed Stop shows a card.
file: docs/plans/2026-12-14-computer-control-actions/6-design.md:73

### Checks

- Template sections. All are present: Current state, Desired end state with edge cases, Caller examples, Interface, Patterns to follow, Decisions made, Experiments, Out of scope, Surfaces, Open questions (deferred), and Risks. The Risks section covers compatibility, performance, rollout, operations, and production signals.
- Decision audit. D2 through D13 each name a losing alternative, a risk with a mitigation, and the surfaces that change with them. D4 is a one-way door with a scorecard. I recomputed its totals (71, 84, 87, 50) and its sensitivity threshold (Effort weight above 12.5), and both are correct. Risk plus Reversibility weigh 60, which is over 50. D7 is missing a considered alternative, the normalized compare (see Findings).
- Edge-case enumeration. Present across boundary values, invalid input, failure paths, concurrency, authorization, and resource limits. The gaps are the write-path findings above.
- Surfaces. The table maps every safeguard across the three entry modes, and every "no" gives a reason.
- Citations I checked against the code, all accurate: `ElementReader.swift:10-17`, `:32-43`, `:81-93`, `:95-99`, `:128-147`, `:170-178`, `:210-236`, `:262-293`; `AppDelegate.swift:41-56`, `:72-97`, `:111-121`; `ChatPanel.swift:30-36`, `:52-55`, `:84-99`, `:145`; `ChatViewModel.swift:26-89`; `PointModeController.swift:54`, `:69-70`, `:80-93`, `:114-124`, `:136-140`; `Models.swift:3-9`, `:55-58`, `:64-87`; `PromptComposer.swift:10-18`, `:36-40`; `PromptAndTextTests.swift:14-16`, `:26-31`, `:36`; `OwnWindows.swift:4-6`; `Wield.entitlements:5-6`; `SettingsView.swift:24`, `:38`; `ChatView.swift:105-114`, `:121`, `:150-160`, `:174-211`; `Log.swift:11-35`; `AGENTS.md:27-36`; `README.md:45`, `:58`, `:98-123`, `:162-179`; `site/index.html:111-112`.
- D14 closed set. I ran `rg -n 'contextTask|capture\(|chatPanel\.show|onCancel|PointContext\(' Sources Tests`. The output matches the listed call sites and the `ShellEnvironment.capture` exclusions exactly.
- Test compatibility. `OpenAIConnectionTests.swift:93-109` checks only substrings, so the new prompt lines do not break it.
- Scope. One repo, consistent with `1-task.md` and with `4-repos.md` being absent. No silent expansion.

### Refuted by verification

- Via codex, the refresh-after-`type` claim was filed as blocking. I downgraded it to a suggestion. The stale guard at `6-design.md:313` turns the stale state into a named failure with no write, so no wrong result follows.
- Via codex, the Continue-before-targets claim was filed as blocking. I downgraded it to a suggestion. The window between the last `report` hop and `run` returning is too short for a person to click in, and the consequence is a loud stale-guard failure.

### Cross-model disposition

Round 1.

codex:
- Adopted, blocking: read-back accepts any change as success (confirmed at `6-design.md:314-318`, extended with the missing read-back of the selected range).
- Adopted, blocking: paragraph range cut before the length check (confirmed at `ElementReader.swift:128-147` against `6-design.md:67`, `:303`, `:305`).
- Adopted, blocking: ancestor element paired with offsets from the pointed element (confirmed at `6-design.md:301-303` and `ElementReader.swift:118`, `:144-147`).
- Adopted as a suggestion, downgraded from blocking: refresh only after `replace` (`6-design.md:356`, `:313`).
- Adopted as a suggestion, downgraded from blocking: `.waiting` set before the targets come back (`6-design.md:207`, `:219`, `:99`).
- Refuted: none. Unverifiable: none.

agy:
- Skipped: the prompt was over its size cap. No claims to judge.

REQUEST CHANGES
