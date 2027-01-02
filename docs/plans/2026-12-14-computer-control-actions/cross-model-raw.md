---
topic: computer-control-actions
date: 2026-12-14
phase: cross-model-raw
---

round 1 codex: output, 1846 bytes

```DATA
1. **issue (blocking):** `6-design.md:314-318` accepts any changed read-back value as success, so truncated text is reported as done and later presses proceed; verify the expected replacement and unchanged surrounding text, allowing explicitly supported normalization (confidence: high, the success condition accepts incorrect changed values).

2. **issue (blocking):** `6-design.md:214` and `6-design.md:303` reuse a range clipped at `ElementReader.swift:128-145`, allowing replacement of only the middle 4,000 characters of a 6,000-character unwrapped paragraph instead of the `.tooLong` refusal promised at `6-design.md:67`; determine the full paragraph range before applying the limit (confidence: high, clipping precedes length validation).

3. **issue (blocking):** `6-design.md:301` can choose an editable ancestor while `6-design.md:303` reuses the pointed element's paragraph offsets, allowing replacement of the wrong substring; compute the range against the chosen editable element or reject the fallback (confidence: moderate, no shared offset mapping is established).

4. **issue (blocking):** `6-design.md:355-360` refreshes `EditTarget` and `PointContext` only after `replace`, so an approved `type` inside the captured range leaves stale text that makes the next `replace` fail `6-design.md:313`; refresh both after either text action (confidence: high, both actions can modify the captured element).

5. **issue (blocking):** `6-design.md:207` exposes `.waiting` before updated targets return at `6-design.md:219`, while `6-design.md:99` immediately permits Continue, allowing the next chunk to use obsolete edit offsets; commit returned targets before enabling Continue (confidence: high, the specified callback precedes target delivery).
```

round 1 agy: skip

```DATA
skip: prompt over cap
```

round 2 codex: output, 2532 bytes

```DATA
**issue (blocking):** Path 2 at `6-design.md:364` writes the whole field from V0, erasing input entered after V1 while reporting `.applied`, contradicting `6-design.md:128`; refusing the whole-value fallback avoids this silent data loss (**high confidence:** the overwritten input never reaches the final comparison).

**issue (blocking):** Normalization at `6-design.md:245` accepts changing `"A\r\nx"` to `"A\ny"`, but `6-design.md:409` retains the original UTF-16 offset and reads beyond the value, breaking subsequent edits and `ChatViewModel` context updates; derive offsets from accepted text or reject length-changing normalization (**high confidence:** the specified lengths demonstrate the invalid range).

**issue (blocking):** Cancellation lacks a stopped transition at `6-design.md:238`, registration-failure handling at `6-design.md:260`, and global Esc coverage while waiting at `6-design.md:384`, so the promised Stop/Esc behavior at `6-design.md:125` is incomplete across `ActionRun`, `ChatViewModel`, and `HotKeyCenter` (**high confidence:** the stated transitions and hotkey lifetime omit these paths).

**issue (blocking):** `6-design.md:345` rejects a cut paragraph before checking its overlapping selection at `6-design.md:346`, disabling edits to a short selected sentence inside a long paragraph despite `6-design.md:49`; checking the selection first preserves the requested edit without increasing capture limits (**high confidence:** the specified decision order rejects this case).

**issue (blocking):** The fallback at `6-design.md:468` permits typing into a newly discovered, unfocused field excluded from the authorized target set at `6-design.md:335`, so it needs a fresh target preview and approval or an explicitly revised authorization contract (**high confidence:** the fallback expands the closed target set).

**issue (blocking):** The 300 ms hover guarantee at `6-design.md:524` cannot hold when a synchronous child-element AX read blocks the shared queue beyond that deadline, given the timeout coverage described at `6-design.md:39`; bound individual calls or withdraw the guarantee and test unresponsive apps (**high confidence:** checking elapsed time between calls cannot interrupt a blocked call).
```

round 2 agy: skip

```DATA
skip: prompt over cap
```

round 3 codex: output, 1158 bytes

```DATA
- **issue (blocking):** `6-design.md:301` re-enables Send immediately after Stop while the current AX step continues, allowing old cleanup at `6-design.md:303` to overwrite newer targets and unregister the next run's Esc token; keep Send and Run disabled until cleanup finishes (confidence: high; the specified transitions permit this overlap).

- **issue (blocking):** `6-design.md:294` requires cancellation checks but omits cancellation support in `ElementReader.onQueue` (`ElementReader.swift:95`), allowing an already-queued first write to execute after Stop; carry cancellation state into the queue and check immediately before writing (confidence: high; cancelling the task does not cancel its dispatched closure).

- **issue (blocking):** `6-design.md:583` falsely guarantees that path 1 cannot silently lose input, because a concurrent edit inside the replacement range after V0 can be overwritten while V1 still matches the expected result and reports success (confidence: high; the final comparison cannot detect overwritten intermediate text).
```

round 3 agy: skip

```DATA
skip: prompt over cap
```

round 4 codex: output, 1820 bytes

```DATA
1. **issue (blocking):** [6-design.md:413](docs/plans/2026-12-14-computer-control-actions/6-design.md:413) checks the selection separately from writing `AXSelectedText`, so a selection created between those calls gets replaced before verification detects damage, contradicting the insertion-only guarantee at `6-design.md:609`—confidence **high**, because the write uses the current selection.

2. **issue (blocking):** [6-design.md:613](docs/plans/2026-12-14-computer-control-actions/6-design.md:613) claims approval controls execution while D10 leaves command-agent tools governed only by a prompt instruction, missing `ConnectionConfig` and `CommandConnection` as enforcement surfaces—confidence **high**, because `CommandConnection.swift:100-124` launches those agents before their replies produce approval cards.

3. **suggestion (non-blocking):** [6-design.md:384](docs/plans/2026-12-14-computer-control-actions/6-design.md:384) excludes disabled controls, making `type → press Send` impossible when typing enables Send; retaining those controls within the existing bounds and checking availability before pressing supports this sequence without expanding the target scope—confidence **high**, because omitted controls cannot pass parser validation.

4. **suggestion (non-blocking):** [6-design.md:396](docs/plans/2026-12-14-computer-control-actions/6-design.md:396) selects an editable ancestor's selection without requiring overlap with the pointed child, so pointing at paragraph A can delete selected paragraph B while the card says "Delete the text you pointed at"—confidence **high**, because `6-design.md:394` removes the paragraph constraint and `6-design.md:70` specifies that wording.
```

round 4 agy: skip

```DATA
skip: prompt over cap
```

round 5 codex: output, 1795 bytes

```DATA
- **Blocking; high confidence:** [6-design.md:400](docs/plans/2026-12-14-computer-control-actions/6-design.md#L400) checks only enabled state before pressing a cached control, so a valid button whose action changes from Reply to Delete executes Delete under the old approval; the element-error mitigation at `6-design.md:519` cannot detect this, whereas checking the approved label and role before pressing detects that change.

- **Blocking; high confidence:** [6-design.md:476](docs/plans/2026-12-14-computer-control-actions/6-design.md#L476) removes global Esc during `waiting`, so when typing leaves keyboard focus in the source app, Esc cannot perform the stop promised at `6-design.md:136`; retaining the registration through `waiting` preserves cancellation without changing focus.

- **Blocking; high confidence:** [6-design.md:151](docs/plans/2026-12-14-computer-control-actions/6-design.md#L151) gives two distinct “Send” buttons identical approval descriptions despite recognizing duplicate-label ambiguity at `6-design.md:405`, leaving the user unable to distinguish their targets; capture, `PointControl`, and the approval card need distinguishing context or a target preview.

- **Blocking; high confidence:** [6-design.md:272](docs/plans/2026-12-14-computer-control-actions/6-design.md#L272) supplies every replacement preview from one captured `replacing` value while `6-design.md:513` updates the target after each write, so `[replace("B"), replace("C")]` against `"A"` displays “Replace A” twice although step two replaces `"B"`; storing each step’s expected input keeps the approval descriptions consistent with execution.
```

round 5 agy: skip

```DATA
skip: prompt over cap
```

round 6 codex: output, 1203 bytes

```DATA
- **issue (blocking):** [6-design.md:513](/Users/matthew/code/airshiplabs/wield/.claude/worktrees/heuristic-elgamal-388abe/docs/plans/2026-12-14-computer-control-actions/6-design.md:513) unregisters global Esc during `waiting`, so Esc cannot stop the pending run when typing leaves keyboard focus in the source app; retaining the handler through `waiting` preserves cancellation (**confidence: high**—the specified lifecycle removes the only handler receiving Esc outside the panel).

- **issue (blocking):** [6-design.md:279](/Users/matthew/code/airshiplabs/wield/.claude/worktrees/heuristic-elgamal-388abe/docs/plans/2026-12-14-computer-control-actions/6-design.md:279) accepts a `textField` and `textArea` both labeled “Comment,” but [6-design.md:285](/Users/matthew/code/airshiplabs/wield/.claude/worktrees/heuristic-elgamal-388abe/docs/plans/2026-12-14-computer-control-actions/6-design.md:285) renders both as “text field ‘Comment’,” so the approval card cannot identify which accepted target will change (**confidence: high**—validation distinguishes kinds that the wording collapses).
```

round 6 agy: skip

```DATA
skip: prompt over cap
```

round 7 codex: output, 1142 bytes

```DATA
**issue (blocking):** [6-design.md:537](/Users/matthew/code/airshiplabs/wield/.claude/worktrees/heuristic-elgamal-388abe/docs/plans/2026-12-14-computer-control-actions/6-design.md:537) unregisters global Esc during `waiting`, so inspecting the result in the source app makes Esc unable to stop the paused run; retain the token through `waiting` and reuse it on Continue (**high confidence:** the specified lifecycle and `ChatPanel.swift:30–35` confirm the failure).

**suggestion (non-blocking, pre-existing):** [6-design.md:557](/Users/matthew/code/airshiplabs/wield/.claude/worktrees/heuristic-elgamal-388abe/docs/plans/2026-12-14-computer-control-actions/6-design.md:557) omits window titles and document URLs from D10's untrusted-input handling, leaving app-controlled metadata outside the escaped content tags; include these fields in the same protection (**high confidence:** `ElementReader.swift:87–88` reads them and `PromptComposer.swift:26–34` inserts them unwrapped).
```

round 7 agy: skip

```DATA
skip: prompt over cap
```
