---
topic: computer-control-actions
date: 2026-12-14
phase: cross-model-review
---
> **Design round 1**
>
> ### Cross-model disposition
>
> Round 1.
>
> codex:
> - Adopted, blocking: read-back accepts any change as success (confirmed at `6-design.md:314-318`, extended with the missing read-back of the selected range).
> - Adopted, blocking: paragraph range cut before the length check (confirmed at `ElementReader.swift:128-147` against `6-design.md:67`, `:303`, `:305`).
> - Adopted, blocking: ancestor element paired with offsets from the pointed element (confirmed at `6-design.md:301-303` and `ElementReader.swift:118`, `:144-147`).
> - Adopted as a suggestion, downgraded from blocking: refresh only after `replace` (`6-design.md:356`, `:313`).
> - Adopted as a suggestion, downgraded from blocking: `.waiting` set before the targets come back (`6-design.md:207`, `:219`, `:99`).
> - Refuted: none. Unverifiable: none.
>
> agy:
> - Skipped: the prompt was over its size cap. No claims to judge.

> **Design round 2**
>
> ### Cross-model disposition
>
> Round 1, codex:
> - Path 2 erases input entered after V0 or V1: adopted, blocking. I checked 6-design.md:364 and :139.
> - Length-changing normalization breaks D11 offsets: adopted, blocking. I checked 6-design.md:245 and :409.
> - Cancellation state and Esc coverage:
>   - The `stop()` and `chunkEnded()` contradiction: adopted, blocking (6-design.md:238).
>   - Hotkey registration failure: adopted as a suggestion (HotKey.swift:84-86).
>   - Global Esc in `.waiting`: refuted (6-design.md:384).
> - The cut paragraph is checked before the selection: adopted, but reduced to a suggestion, because the result is a safe refusal (6-design.md:345).
> - The E2 fallback widens the target set: adopted, blocking (6-design.md:468 against :335 and :313).
> - The 300 ms hover bound: adopted, but reduced to a suggestion, because the effect is on performance only (6-design.md:524, ElementReader.swift:173).
>
> Round 1, agy: skip, because the prompt was over the size cap.

> **Design round 3**
>
> ### Cross-model disposition
>
> **Round: current design-review round**
>
> **codex**
> - **Adopted, blocking:** Stop turns Send and Run back on while the stopped run's task is still alive. As a result, the old task can release the new run's Esc token and write over newer targets. I confirmed it at `6-design.md:301-304` and `:128`, and at `ElementReader.swift:95-99`.
> - **Adopted, non-blocking (downgraded from blocking):** the cancel check does not reach a closure already on the reader queue. I confirmed the mechanism at `ElementReader.swift:95-99`. The blocking tier is refuted for the reason under "Refuted by verification".
> - **Adopted, blocking:** the path 1 guarantee is false for a same-length change inside the edit range after V0. I confirmed it at `6-design.md:583`, `:136`, `:248`, and `:406-409`.
> - **Refuted:** none outright.
> - **Unverifiable:** none.
>
> **agy**
> - **Skipped:** the prompt was over the size cap, so agy made no call.

> **Design round 4**
>
> ### Cross-model disposition
>
> Round 3
>
> codex:
> - Adopted, blocking: a selection moved between the batched read and the `kAXSelectedTextAttribute` write breaks the stated loss bounds. I confirmed this at `6-design.md:12`, `:138`, `:148`, `:413`, `:416`, and `:609`.
> - Adopted, non-blocking: command-agent tools are controlled only by a prompt line, while line 613 calls the approval card the control. I confirmed this at `ConnectionConfig.swift:118-120` and `CommandConnection.swift:96-126`. It is pre-existing exposure and already stated at `README.md:117-119`, so it does not block.
> - Adopted, non-blocking: skipping disabled controls blocks the type-then-Send flow. I confirmed this at `6-design.md:384`, and I added the capture-time gap from Caller example 2, step 7.
> - Adopted, non-blocking: with an ancestor edit element, a selection that does not overlap the pointed child becomes the range. I confirmed this at `6-design.md:394-396` and `:70`.
>
> agy:
> - Skip: the prompt was over agy's size cap, so agy did not run this round.

> **Design round 5**
>
> ### Cross-model disposition
>
> Round 1, codex:
> - Adopted, blocking: a cached control is pressed with no check of its role or label (`6-design.md:400`, `:519`, `:379`).
> - Adopted, blocking: duplicate labels cannot be told apart in the prompt or on the card (`6-design.md:254`, `:405`, `:151`).
> - Adopted, blocking: one stored `replacing` value goes stale for later text steps in the same proposal (`6-design.md:272`, `:312`, `:513`, `:149`).
> - Refuted: global Esc is released during `waiting`. No step can run without Continue (`6-design.md:136`, `:284`, `:476`, `:489`).
>
> Round 1, agy: skipped because the prompt was over the size cap. No claims to judge.

> **Design round 6**
>
> ### Cross-model disposition
>
> Round 1.
>
> codex:
> - Adopted at Blocking: a `textField` and a `textArea` with the same label both pass the unique-name rule, but get the same card wording. I confirmed this at 6-design.md:276, :279, and :285. I also extended it to the `press` wording, which has no per-kind words.
> - Refuted as blocking: the claim that removing the global Esc hotkey during `waiting` makes a pending run impossible to stop. In `waiting`, no task runs, and no step can run without a click on Continue (6-design.md:151, :303, :307). So Esc that reaches the source app cannot let any further step run, and the PRD rule "no further step" still holds. The Stop button and the panel Esc still move the run to `stopped`. Holding the hotkey through an open-ended wait would block Esc in every app, which is the risk at 6-design.md:526. D9 states the choice at 6-design.md:513. No finding was emitted.
>
> agy:
> - Skip: prompt over cap. No call was made this round.

> **Design round 7**
>
> ### Cross-model disposition
>
> Round 1:
> - **codex:**
>   - Adopted as a suggestion (non-blocking): the window title and document URL go into the prompt outside any tag, while the D10 rule names only the tagged content. I confirmed this at `PromptComposer.swift:27-32` and `ElementReader.swift:87-88`, and added the role line as another instance.
>   - Refuted: the claim that releasing the global Esc in `waiting` leaves a paused run that cannot be stopped. I checked `6-design.md:141`, `:150`, `:316`, `:320`, `:537`, and `ChatPanel.swift:30-35`. No step can run in `waiting` without Continue.
>   - Unverifiable: none.
> - **agy:** skipped because the prompt was over its size limit. No claims were received.

> ### Cross-model disposition
>
> Round 1. The full diff (138,679 bytes) was over the 128 KB cap.
>
> **codex.** Prompt held only the `Sources/` diff. Dropped: both test files, README, CHANGELOG, AGENTS.
> - Adopted: the crash when `movedEdit` uses a stale range (blocking, merged with my own finding). The missing cancel check after the focus wait (blocking, merged). A failed node read that does not cut the control list (suggestion).
> - Refuted: a `replace` equal to the original reports done without a fresh read. The design orders this behavior (`6-design.md:77`, `8-plan.md:60`), and Wield writes nothing.
>
> **agy.** Prompt held only the `ElementReader.swift` and `ChatViewModel.swift` diffs, 48,201 bytes.
> - Adopted:
>   - The `movedEdit` range crash and the missing cancel check after the wait (blocking, corroborations). This includes the `.timedOut` result on a cancel during the last poll.
>   - A refused block gets no history note (suggestion).
>   - A trimmed-empty range or a post-run deleted range makes the prompt say the field is empty, and `context.text` can pass `textLimit` after a run (suggestion).
>   - Title and URL lines are not escaped (suggestion).
>   - An empty bubble for a block-only reply (nitpick).
> - Unverifiable, reported as a nitpick: negative selection ranges from apps. The code lacks a lower-bound guard. I found no app that sends one.
> - Verified, nitpick at most, not listed as findings: `isEditable` accepts settable non-text controls, which gives a misleading failure sentence. The scan reads `kAXValueAttribute` on every node, but E3 measured 40-74 ms per scan.
> - Refuted, because the design orders the behavior or it predates the branch:
>   - `type` into a control does no enabled check, and `replace` does not check the secure subrole again. D5 puts the enabled check on `press` only (`6-design.md:448`).
>   - A late path 1 write, and no U+00A0 map in the selected-text check. D7 requires an exact match, E1 saw no late path 1 write, and `original` is the app's own text.
>   - Exactly 100 controls cuts the list. D12 and the plan say a stop at 100 controls sets `listCut`.
>   - The selection is read in full before the limit check. D6 trims before it checks the limit.
>   - Stop during capture still sends the request. This is unchanged from `17b0febe:Sources/Wield/Panel/ChatViewModel.swift:66`.
>   - The screenshot is stale after a run (D11 Risk, `6-design.md:582`).
>   - Esc closes the panel in `stopping` (`6-design.md:149`).
>   - The same-window rule and the nil-window sentence (`6-design.md:210` in the plan step, and D5).
>
> Agreement between vendors did not change the verdict.

> ### Cross-model disposition
>
> Round 2. The full diff was over the 128 KB cap.
>
> **codex.** The prompt held the `Sources/` diff and the round-2 diff. Dropped: both test files, README, CHANGELOG, AGENTS.
> - Adopted: step text that contains a block tag fails the parse (nitpick).
> - Already recorded in round 1 and still present: a failed node read in the control scan does not cut the list (suggestion, `review-1.md`).
> - Refuted: a `replace` equal to the original reports done without a fresh read. The design orders this (`6-design.md:77`, `8-plan.md:60`).
> - Refuted: Esc does not work as a global key in phase `waiting`. The design releases the global Esc at chunk end and registers a new one on Continue. In `waiting`, only Stop and the panel's own Esc stop the run (`6-design.md:143`, `:150`, `8-plan.md:216`).
>
> **agy.** The prompt held the `ElementReader.swift` diff and the round-2 `Sources/` diff, 44,548 bytes.
> - Adopted: a length-0 edit range makes the stale-text guard and the new held-text check always pass (suggestion). A failed read after a write says nothing changed (nitpick).
> - Already recorded in round 1 and still present:
>   - Text that trims to empty, and `context.text` past `textLimit` after a run (suggestion).
>   - Negative or overflowing ranges from an app (nitpick, unverifiable).
>   - `isEditable` accepts settable controls that are not text. Verified, nitpick at most, not listed.
> - Refuted:
>   - `type` into a control does no enabled check. D5 puts that check on `press` only (`6-design.md:448`).
>   - A nil window wastes the 2 s poll and gives the wrong sentence. D5 orders that sentence, as in round 1.
>   - Focus moves before the stale-text guard. The plan orders focus first (`8-plan.md:59`).
>   - Exactly 100 controls cuts the list. D12 orders this.
>   - The 0.5 s timeout covers only app elements. `AXUIElement.h:389-390` confirms this. The design accepts the risk (`6-design.md:731`, `:733`), and the code is unchanged from `17b0febe:Sources/Wield/Capture/ElementReader.swift:173`.
>   - The scan reads the value of every node. E3 measured the scan time, as noted in round 1.
> - Unverifiable, not listed: an element that gives its text only through range reads gets a `replace` that always fails. I found no app that does this.
>
> Agreement between vendors did not change the verdict.

> ### Cross-model disposition
>
> Prompts were capped:
> - codex got every changed file except `Tests/WieldCoreTests/ActionTests.swift` (108,798 bytes).
> - agy got the `ElementReader.swift`, `AppDelegate.swift`, `TextFlattening.swift`, and `CHANGELOG.md` diffs (47,665 bytes). Agy read other repo files on its own.
>
> #### codex
>
> - Adopted (nitpick): a failed batched node read in the scan does not cut the list. Checked at `ElementReader.swift:334`.
> - Refuted: a replacement equal to the captured text reports done with no live read. The plan requires exactly this (`8-plan.md:60`, `6-design.md:77`).
>
> #### agy
>
> - Adopted (blocking, matches my own finding): the captured text changes with no e2e fixture case or check. Checked at `ElementReader.swift:151-162` and `AGENTS.md:56-57`.
> - Adopted (suggestion): the stale-text guard is a no-op for an empty edit range. Checked at `:607-610` and `:728`.
> - Adopted (suggestion): a negative cursor or selection location crashes Wield. Checked at `:483-484`, `:678`, and `:590-593`.
> - Adopted (suggestion): after a delete, the next prompt calls the field empty. Checked at `ChatViewModel.swift:156` and `PromptComposer.swift:86-88`.
> - Adopted (suggestion): window title and document lines are unescaped and outside the untrusted rule. Checked at `PromptComposer.swift:13-19` and `:54-58`.
> - Adopted (suggestion): no `scripts/verify` scenario and no probe field for actions. Checked at `AGENTS.md:125-126` and `ChatPanel.swift:174-191`.
> - Adopted (nitpick): JSON `true` and `null` control values bridge badly. Confirmed with a `swiftc` run.
> - Adopted (nitpick): focused-element reads drop fatal AX errors. Checked at `:520-522`. The part about holding the reader queue for the whole wait is refuted: each poll is its own closure (`:251`).
> - Adopted (nitpick): the scan reads the value of every node. Checked at `:96-99`.
> - Refuted: a no-op replace reports done with no read. Plan-mandated (`8-plan.md:60`).
> - Refuted: a typed control has no enabled check. The design limits that check to a press (`6-design.md:447-448`).
> - Refuted: the same-window rule for a focused field is a defect. The design names that failure (`6-design.md:132`).
> - Refuted: the paragraph read radius differs from the hover radius. The plan sets that radius (`8-plan.md:115`), and the replace writes over the text the model saw (`ElementReader.swift:153`).
> - Unverifiable: a replace target that changes to a secure field after capture. Nothing shows that an AX element changes its subrole in place.
> - Skips: none. Both CLIs were ready and returned output.

> ### Cross-model disposition
>
> Both prompts were capped. Codex got every changed file except `Tests/WieldCoreTests/ActionTests.swift` (112,126 bytes). Agy got the diffs of `ElementReader.swift`, `WieldE2E/main.swift`, and `fixture.html` (43,908 bytes).
>
> #### codex
>
> - Adopted as a nitpick: the first close tag ends the actions block. Checked at `Actions.swift:206`.
> - Refuted: a replacement equal to the captured text reports done without reading the field again. The plan requires this (`8-plan.md:60`), and round 3 refuted the same claim.
>
> #### agy
>
> - Adopted as a suggestion, matching my own finding: the e2e case covers only the `<input>` value path. Checked at `fixture.html:18` and `ElementReader.swift:559-571`.
> - Adopted as a nitpick: step 7 drops the hover result and does not wait for the reply. Checked at `main.swift:462` and `:477-490`.
> - Refuted: the new value-only checks could pass on old code because Chrome might expose the label only through `AXTitleUIElement`. The saved prompt lists `1. text field: Call sign`. `controlLabel` reads only title, description, and placeholder (`ElementReader.swift:353-354`), so Chrome exposes the label in a field that the old `collectText` also read. The editable-line check fails on old code anyway.
> - Refuted: pointing at a child control of an editable field takes the field's text. The design requires a climb of up to 3 ancestors (`6-design.md:473`), and the card shows the replaced text before Run (`:480`).
> - Refuted: `listCut` is set when the scan reaches 100 controls and nodes are left. The function documents this conservative stop (`ElementReader.swift:317`), and a cut list only makes Wield refuse more.
> - Unverifiable:
>   - A checkbox or slider with a settable `AXValue` ends the focus wait early (`:573-576`). I found no AppKit or Chrome checkbox with a settable value. The outcome is a step failure, not a wrong write.
>   - Focus goes back to the old field between the last poll and `typeAtFocus` (`:451-470`). I found no app that does this.
>   - Reading the children a second time in `firstChildText` costs scan budget. No timing evidence was given.
> - Not repeated, because round 3 already recorded them and the code is unchanged:
>   - a negative cursor or selection location
>   - the empty or whitespace-only stale-text guard
>   - the scan dropping a node whose read failed
>   - the scan reading every node's value
>   - no enabled check on a typed control
>   - no action scenario in `scripts/verify`
> - Skips: none. Both CLIs were ready and returned output.
