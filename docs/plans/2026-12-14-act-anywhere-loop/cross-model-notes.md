---
topic: act-anywhere-loop
date: 2026-12-14
phase: cross-model-review
---
> **Design round 1**
>
> ### Cross-model disposition
>
> Round 1
>
> - codex
>   - Adopted, blocking: the implicit click in `typeAt` is unclassified. Confirmed at 6-design.md:454 and 6-design.md:493-501 (finding 1).
>   - Adopted, blocking: the `press` fallback skips the label check. Confirmed at `ElementReader.swift:409-412` and `546` (finding 2).
>   - Adopted, blocking: an approval does not bind to the re-read target. Confirmed at 6-design.md:628 and 6-design.md:348. Extended to `key` steps (finding 3).
>   - Adopted in part, blocking: keyboard posting while the Wield panel has keys. Confirmed at 6-design.md:64 and 6-design.md:79 (finding 4). The "another app" part is refuted against 6-design.md:556 and 6-design.md:72.
>   - Adopted, blocking: region captures have no `ActionTargets` for the executor. Confirmed at `AppDelegate.swift:106` and `ElementReader.swift:38-43` (finding 5).
> - agy
>   - Skip: the prompt was over the agy size cap, so no call was made.

> **Design round 2**
>
> ### Cross-model disposition
>
> Round 2.
>
> codex:
> - Adopted, blocking: the keyboard fallback after a failed selection placement can replace selected text. I confirmed it at `ElementReader.swift:472-484`, `672` and `README.md:198-199` (finding 3).
> - Adopted, blocking, narrowed: an approval for a target with no element identity carries to a changed element in the same app (finding 5). The other-app part is refuted at design line 340.
> - Adopted, blocking: no cancel check stands between the target read and gate awaits and the step's execution. I confirmed it at `ElementReader.swift:191-196` and design lines 387 and 732-736 (finding 1).
> - Adopted, blocking: E1 alternative B suppresses interrupts for a whole typing step. I confirmed it at design lines 519, 786, 889, and 953 (finding 4).
> - Adopted, raised from suggestion to blocking: Wield's own posted Escape fires its Carbon hotkey. I confirmed it at `InputSynthesizer.swift:92`, `app.py:689-692`, and `HotKey.swift:98-123`, and I added the ⌃⌥Space instances (finding 2).
> - Unverifiable: none.
>
> agy:
> - skip: the prompt was over the agy cap of 49,152 bytes, so no call ran.

> **Design round 3**
>
> ### Cross-model disposition
>
> Round 3
>
> - codex
>   - Adopted, blocking: an approved `key` step can compare two unreadable focus targets as equal across apps, because the pid lives only inside the optional target. I confirmed this at `6-design.md:354`, `636`, `767`, `867` and `ElementReader.swift:520-522`. This is the first finding above.
>   - Adopted, blocking: coordinate typing assumes the click focuses the field and checks nothing after the click, so the text can reach the control that had focus before. I confirmed this at `6-design.md:403`, `538-539`, `596`, `1047`. This is the second finding above.
> - agy: skip. The prompt was 108,642 bytes, over the 49,152-byte agy cap, so the runner made no call.

> **Design round 4**
>
> ### Cross-model disposition
>
> Round 4
>
> - codex:
>   - Adopted, blocking: the target read skips windows at layer 20 and above. Confirmed at `ElementReader.swift:80`, `904` and `Screenshotter.swift:25-28`.
>   - Adopted, blocking: `isEditable` accepts settable non-text values on the `typeAt` path. Confirmed at `ElementReader.swift:573-576`, `384-397`, `734-741`.
>   - Adopted, blocking: the first request has no input watch. Confirmed at `6-design.md:52`, `322`, `428`.
>   - Adopted, blocking: no data path for the pointed-area line on whole-display turns. Confirmed at `PromptComposer.swift:52` and `Models.swift:3-11`.
>   - Adopted at a lower tier, as a suggestion: `look` semantics in a batch. Its blocking tier was refuted, because coordinates map against the picture the model saw (`6-design.md:513`, `648`, `799`).
> - agy: skip. The prompt was over the agy size cap.

> **Design round 5**
>
> ### Cross-model disposition
>
> Round 5:
>
> - codex: skipped. The prompt was over the size cap, so no call was made.
> - agy: skipped. The prompt was over the size cap, so no call was made.

> **Design round 6**
>
> ### Cross-model disposition
>
> Round 6:
> - codex: skipped. The prompt was over the size cap, so no call was made. I judged no claims.
> - agy: skipped. The prompt was over the size cap, so no call was made. I judged no claims.

> **Design round 7**
>
> ### Cross-model disposition
>
> Round 7:
>
> - codex: skip, prompt over cap. No call was made.
> - agy: skip, prompt over cap. No call was made.

> **Design round 8**
>
> ### Cross-model disposition
>
> Round 8, codex: skip, prompt over cap. No claims to judge.
> Round 8, agy: skip, prompt over cap. No claims to judge.

> ### Cross-model disposition
>
> Round 1. Both prompts were capped. The codex prompt held the diffs of `ElementReader.swift`, `Actions.swift`, `StepRisk.swift`, and `PromptComposer.swift` (124,613 bytes). The agy prompt held `StepRisk.swift`, `TaskLoop.swift`, `ChatViewModel.swift`, `InputPoster.swift`, and `InputWatcher.swift` (48,536 bytes). Each prompt named the files it left out. After the pass, `git status` showed no change outside `docs/plans/2026-12-14-act-anywhere-loop/`, and HEAD stayed at `9b7e467`.
>
> #### codex
>
> - Adopted, Blocking: an out-of-range scroll amount traps at `Actions.swift:353`. I reproduced it with a standalone build.
> - Adopted, Blocking: the pointer fallback drops the focus read from before the press (`ElementReader.swift:301-302`).
> - Adopted, Blocking: the look decision reads the selected connection, not the task's (`ChatViewModel.swift:375`).
> - Refuted: an approval that resumes after a press resets the press flag, so the new-field wait is skipped (`ElementReader.swift:220`). Design decision 8 (`6-design.md:723`) accepts this.
>
> #### agy
>
> - Adopted, Blocking: the look decision and the reported-model write use the selected connection (`ChatViewModel.swift:175`, `:375`). This matches the codex claim.
> - Adopted, Blocking: a reply cut off by a pause gets the look note with no run note (`PromptComposer.swift:77-89`).
> - Adopted, Blocking: the fallback cover check skips the window owner when the system-wide hit test fails (`ElementReader.swift:477-484`).
> - Adopted, suggestion: Continue during a run that is still stopping can pause the new turn again (`ChatViewModel.swift:275-281`, `:360-363`).
> - Adopted, suggestion: two-word labels such as "Check out" miss the word list (`StepRisk.swift:140-144`).
> - Adopted, suggestion: typing does not check that the frontmost app is still the target (`InputPoster.swift:45-47`).
> - Adopted, nitpick: the loop-turn stopwatch keeps running after an early look exit (`ChatViewModel.swift:381-396`).
> - Refuted: the Wield-window check ignores window order. Design decision 15 (`6-design.md:847-852`) chooses the `NSApp.windows` frame test.
> - Refuted: a click or scroll swallows a cancel between its events. Decision 20 (`6-design.md:949`) says a click or scroll that posted its first event finishes.
> - Not a branch finding: a send still streams after a cancel during capture. The merge-base `send()` at `6fad36a` already streams after awaiting `contextTask` with no cancel check.
> - Unverifiable, not reported: the unicode-string length cut for long characters in `InputPoster.swift:48-54`, held modifier flags on scroll events in `InputPoster.swift:96-103`, and a monitor or hotkey left behind on `deinit`. Checking these needs runtime work.

> ### Cross-model disposition
>
> Round 2. Unavailable this round: codex timed out after 540 s, and agy timed out after 540 s.
>
> The two prompts were capped:
> - The codex prompt held the full-range diffs of `ElementReader.swift`, `ChatViewModel.swift`, `InputWatcher.swift`, `InputPoster.swift`, `StepRisk.swift`, `TaskLoop.swift`, and `ChatPanel.swift` (121,397 bytes).
> - The agy prompt held the fix-commit diff under `Sources` and the full-range diffs of `StepRisk.swift`, `TaskLoop.swift`, `InputPoster.swift`, `InputWatcher.swift`, and `PromptComposer.swift` (47,687 bytes).
>
> Each prompt named the files it left out. After the pass, `git status` matched the status from before the pass (only `docs/` untracked), and HEAD stayed at `da307cd`.
>
> #### codex
>
> - skip: codex timed out after 540000 ms.
>
> #### agy
>
> - skip: agy timed out after 540000 ms.

> ### Cross-model disposition
>
> Round 3. Both prompts were capped.
> - codex got the diffs of `ElementReader.swift`, `ChatViewModel.swift`, `StepRisk.swift`, `TaskLoop.swift`, `InputPoster.swift`, `InputWatcher.swift`, and `ScreenPicture.swift`. The other files were named as dropped.
> - agy got only `82e7a18..79a3c43`, because of its 48 KB cap.
>
> #### codex
>
> - Adopted, Blocking: an approved `type` after a `press` skips the new-field wait and binds stale focus. This is part of finding 1.
> - Adopted as a docs conflict only, non-blocking: navigation keys and `scroll` run with no target check (`StepRisk.swift:74-75`, `:95-96`). The code matches design rules 6 and 12.
> - Refuted: approved text with a tab moves keys into the next field with no check. `StepRisk.swift:79-81` asks before any control character, including tab, so the user approves that step.
> - Refuted: a same-label control at the same frame carries the approval. Design decision 27 binds the approval to what Wield showed, and `StepTarget` (`StepRisk.swift:5-16`) holds every field the ask shows.
> - Refuted: leaving `typeAt` out of `writesText` (`Actions.swift:819-823`) lets a stale replace act. The replace stale-text check fails a replace on changed text (`6-design.md:731`).
>
> #### agy
>
> - Adopted, Blocking: the approval binds pre-press focus and the resumed chunk drops press state. This is finding 1.
> - Adopted, Blocking: the hover wait is met by the outline from `start()`. This is finding 2.
> - Adopted, Blocking: a parse-rejected reply gets no history note. This is finding 3.
> - Adopted, non-blocking: Continue during a `stopping` chunk re-pauses the loop. Live mouse location in `InputWatcher`. Control characters do not show on the ask row.
> - Adopted, nitpick: `control: true` is read as control 1.
> - Refuted: the cleanup of a cancelled stream overlaps the next turn. Cancelling the consuming task ends the `AsyncThrowingStream` loop at once and runs `onTermination` (`CommandConnection.swift:38`), before the 500 ms look sleep (`ChatViewModel.swift:389`) ends.
> - Refuted: the Wield-window check has no z-order. Design decision 15 (`6-design.md:847`) chose `NSApp.windows` frames on purpose.
> - Refuted: the focus read after the gate in `clickInstead` is a cost. It must follow the gate, because a halt there would make an earlier read stale (`ElementReader.swift:459-461`).
> - Unverifiable, not reported:
>   - The window-list fallback fails on click-through overlays. That path runs only when the system hit test fails (`ElementReader.swift:485`), and the step then fails safe.
>   - A leaked local monitor when the global monitor is nil.
>   - A request starts after a cancel during `loadCapture`.
>   - Drags are misread when drag events are coalesced.

> ### Cross-model disposition
>
> **Round 4**
>
> Both prompts were capped. The codex prompt (117,148 bytes) held ElementReader.swift, ChatViewModel.swift, StepRisk.swift, TaskLoop.swift, InputPoster.swift, and InputWatcher.swift. The agy prompt (48,000 bytes) held Actions.swift and StepRisk.swift. Each prompt named the files it left out. Both vendors ran on a scratchpad snapshot of the head commit, not in the worktree.
>
> #### codex
>
> - Adopted, blocking (corroboration): Continue during a cancelled chunk returns the loop to paused (`ChatViewModel.swift:287`, `:376-379`). This matches my own finding.
> - Adopted, suggestion: replace with unchanged text reports done without reading the field (`ElementReader.swift:1100`).
> - Adopted, suggestion: an empty edit range passes the stale check for any current value (`ElementReader.swift:1105-1107`).
> - Adopted, suggestion: focus that moves to a password field during typing is not checked (`InputPoster.swift:46-47`).
> - Unverifiable: an approval binds no window identity, so a second window with an identical button, frame, and label passes the check. `StepTarget` equality covers pid, name, kind, label, secure flag, takes-text flag, and frame (`StepRisk.swift:5-16`), as design decision 27 sets. I cannot show this is a defect beyond the design. Not reported.
>
> #### agy
>
> - Adopted, suggestion: the ask reason has no label length cap (`StepRisk.swift:150`).
> - Adopted, suggestion: a JSON Boolean is read as a control number (`Actions.swift:403`). Confirmed with a Swift script.
> - Adopted, suggestion: paused summaries and history notes drop the failure reason (`Actions.swift:760-778`).
> - Adopted, nitpick: scroll wording has no preposition (`Actions.swift:197`).
> - Adopted, nitpick: the waiting step row shows raw coordinates (`Actions.swift:708`, `ChatView.swift:309`).
> - Adopted, nitpick: zero-width characters split label words (`StepRisk.swift:157`).
> - Refuted: a `replace` with control characters needs an ask. Replace writes through AX attribute sets (`ElementReader.swift:1153`, `:1177`), not key events.
> - Refuted: a label of only newlines counts as labeled. `controlLabel` and `ownText` drop whitespace-only and newline-only text (`ElementReader.swift:853`, `:1458`).
> - Refuted: a `type` with no control can write into a password field. `typeAtFocus` requires `isEditable`, which excludes the secure subrole (`ElementReader.swift:952`, `:1071-1072`).
> - Refuted: an approval left on a stopped run is a defect. The gate reads the approval only for the run it serves, and Continue builds a new run (`ChatViewModel.swift:287-293`, `:509`).
> - Refuted: the trailing-fence strip deletes all visible prose. It drops only the last line before the tag (`Actions.swift:443-445`).
> - Refuted: `proposesSteps` gives a wrong note on a malformed double `done`. The parse-error path sets `notRun = .unreadable` first (`ChatViewModel.swift:227`, `PromptComposer.swift:103-106`).
> - Unverifiable: a 10,000-character limit message for a typed step over 10,000 characters, and Character counts against UTF-16 limits in `InputPoster.type`. I found no reachable failure. Not reported.
> - Unverifiable: an overflow trap in `WriteVerdict.compare` (`Actions.swift:598`) for an AX range near `Int.max`. No app was shown to report such a range. Not reported.
> - Not adopted: replacing `JSONSerialization` with `JSONDecoder`. It is a design preference, not a defect.

> ### Cross-model disposition
>
> Round 5. Both CLIs were ready. Each prompt was capped. The codex prompt (118,798 bytes) held the diffs of `ElementReader.swift`, `ChatViewModel.swift`, `TaskLoop.swift`, `StepRisk.swift`, `InputPoster.swift`, and `InputWatcher.swift`. The agy prompt (46,000 bytes) held the diffs of `ChatViewModel.swift`, `TaskLoop.swift`, `StepRisk.swift`, and `InputWatcher.swift`. Each prompt named the files it dropped. No vendor changed the tree.
>
> #### codex
>
> - Adopted, suggestion: `typeAt` and `key` leave the edit range unmoved (`Actions.swift:830`, `ElementReader.swift:342-392`). This merges with the agy claim about `writesText`.
> - Adopted, suggestion: `control: true` reads as control 1 (`Actions.swift:402`). agy raised it too.
> - Refuted: an approval binds the target's fields, not the element's identity. Design decision 27 and the slice 5 acceptance row define `StepTarget ==` by fields (`StepRisk.swift:5-35`).
> - Refuted: the input watcher starts after the capture loads. Plan slice 6 step 6 says to start it after `loadCapture()` (`ChatViewModel.swift:142-145`).
>
> #### agy
>
> - Adopted, Blocking: Accessibility steps run on Wield's own Settings window with no ask. I confirmed it at `StepRisk.swift:89`, `ElementReader.swift:154-190`, and `:543-565`. A skeptic confirmed it too.
> - Adopted, suggestion: Stop makes the panel key while keys can still post (`ChatViewModel.swift:176`, `InputPoster.swift:46-56`).
> - Adopted, suggestion: `wieldWindowCovers` ignores window order (`ChatViewModel.swift:554-560`).
> - Adopted, suggestion: a follow-up message reuses the last loop screenshot (`ChatViewModel.swift:439`, `PromptComposer.swift:132-133`).
> - Adopted, suggestion: a Stop during a stopping paused run leaves "Paused" on the card (`ChatViewModel.swift:177-189`).
> - Adopted, suggestion: summaries drop the failure reason (`Actions.swift:760-778`). This is still open from round 4.
> - Adopted, suggestion: typing does not detect focus moving to another field or app (`InputPoster.swift:47`). This is still open from round 4.
> - Adopted, suggestion: `writesText` excludes `typeAt` (`Actions.swift:830`). This merges with the codex claim.
> - Adopted, suggestion: `control: true` reads as control 1. This matches the codex claim.
> - Adopted, nitpick: a negative selection location passes `typeText` (`ElementReader.swift:983`, `:1178`). The code path is confirmed. The trigger cannot be verified.
> - Refuted: the model's mark hides Wield's own ask reasons. Decision 6 and rule order put the model mark before the step rules (`StepRisk.swift:70`), and the step still asks.
> - Refuted as a new defect: the window title and document URL sit outside the untrusted tags. The same lines exist at `6fad36a` (`PromptComposer.swift:28`, `:31`). Screenshots carry the same text, and `StepRisk` decides asks without the model.
> - Unverifiable: the input watcher leaks its local monitor when the global monitor returns nil (`InputWatcher.swift:19-35`). I found no case in which macOS returns nil.
> - Unverifiable: a request still starts after a cancel during the capture wait (`ChatViewModel.swift:141-146`). A similar pattern exists at the base, and I did not check how much it changed.
> - Unverifiable: `topWindow` picks a click-through window at a high layer (`ElementReader.swift:686-702`). It runs only when the hit test fails, and the result fails safe.
> - Unverifiable: the Settings window has no row for input-posting permission. I did not check whether `CGPreflightPostEventAccess` differs from the Accessibility grant on this macOS.
> - Not adopted: `stepsTaken` grows after the loop ends (`TaskLoop.swift:76-88`). This changes only the log count.
> - Not adopted: repeated reads of the role attribute in `describeTarget` (`ElementReader.swift:635-641`). This affects speed only, and I measured nothing.

> ### Cross-model disposition
>
> Round 6. The full diff (443,599 bytes) was over the prompt caps. codex got ElementReader, ChatViewModel, StepRisk, TaskLoop, InputPoster, InputWatcher, and OverlayWindow (126,171 bytes). agy got the last five commits, cd90a26 to 9c7c9af (44,135 bytes). After the pass, `git status` showed no vendor change to the tree.
>
> #### codex
>
> - Adopted (blocking): a replace on a field that was empty at capture skips the stale check after the field gains text. Confirmed at `ElementReader.swift:1114` and `:1279-1283`. I added the coordinate `typeAt` path at `:514-525`.
> - Adopted (suggestion): a Tab in approved typed text moves focus past the secure-field refusal. Confirmed at `InputPoster.swift:47` and `StepRisk.swift:81-83`.
> - Refuted: a press and an untargeted type in separate replies skip the new-field check. A look and a fresh focus read at `ElementReader.swift:560-562` come between replies, and the gate judges that target again. The cross-reply case has no press to wait after.
> - Refuted: typing in Settings during a run does not pause the task. The design's input-monitor decision (`6-design.md:810`) intends that only input outside Wield pauses. `InputPoster.swift:47` pauses typing when a Wield window is key.
>
> #### agy
>
> - Adopted (suggestion): the own-window rule in `StepRisk` is unreachable in the app. Confirmed at `ElementReader.swift:165-169`, `:605`, `:698`, and `:743`.
> - Adopted (nitpick): the CHANGELOG says typing in Wield's own windows is refused, but a coordinate type pauses. Confirmed at `CHANGELOG.md:73-76` and `ElementReader.swift:605`.
> - Adopted (nitpick): a look that is stopped or paused leaves its loop-turn timer open. Confirmed at `ChatViewModel.swift:423-434`. A second screenshot can also start alongside it after Continue, which does no harm because of the turn check at `:434`.
> - Refuted: a key step with Settings pointed posts into Settings. A key goes to the app that holds the keyboard. With Wield holding it, the run pauses at `ElementReader.swift:743` and `InputPoster.swift:67`.
> - Refuted: the chunk end writes targets and counts steps for a turn that is no longer current. `canContinue` at `TaskLoop.swift:140-143` and `isActing` at `ChatViewModel.swift:90-92` keep a stopping chunk from overlapping a newer turn.
> - Unverifiable (nitpick at most): Accessibility getters on Wield's own elements still run off the main thread after the hit-test fix. This pattern already existed at the merge base, and I found no crash path to cite.
> - Unverifiable (nitpick at most): a dragged area over Settings gets the generic reason instead of the own-window text. Its click steps still pause at `ChatViewModel.swift:533`.
> - Unverifiable (nitpick at most): `settingsElements` can walk without a node bound. It is test-hook code only, at `ElementReader.swift:1738-1776`.

> ### Cross-model disposition
>
> Round 7. The full diff (about 440 KB) was over both caps. codex got the newest commits (`9c7c9af..287de2f`) plus the whole-range diffs of Actions, PromptComposer, AppDelegate, ChatPanel, ChatView, StepRisk, TaskLoop, and InputPoster (126,293 bytes). agy got the newest commits plus StepRisk, TaskLoop, and InputPoster (48,360 bytes). After the pass, `git status` showed no vendor change to the tree.
>
> #### codex
>
> - Adopted (suggestion): a snapshot window that splits a surrogate pair is never held. I confirmed this at `Actions.swift:600`, `:622`, and `:635-638` and reproduced the decode with a compiled snippet.
> - Refuted: input in Wield's Settings window during a task does not pause the task. Design decision 12 (`6-design.md:810`) says that only input outside Wield's windows pauses, and the local monitor at `InputWatcher.swift:28-34` follows that decision. Typing and key steps still stop when a Wield window is key (`InputPoster.swift:47`, `:67`).
>
> #### agy
>
> - Skip: agy timed out after 540 s. In round 6 agy returned output, so this is one timeout, not two in a row. agy stays available for later rounds.

> ### Cross-model disposition
>
> Round 8. The prompts were capped. Codex got the diffs of `ElementReader.swift`, `StepRisk.swift`, and `ChatViewModel.swift`. Agy got `StepRisk.swift`, `TaskLoop.swift`, `InputPoster.swift`, `Screenshotter.swift`, `InputWatcher.swift`, `ScreenPicture.swift`, `OwnWindows.swift`, and `Models.swift`. Both prompts named the dropped files. Tree check after the pass: no mutation.
>
> #### codex
>
> - Adopted, suggestion (non-blocking): a web-field approval carries over to a field on another page whose frame address is `about:srcdoc`. Checked at `StepRisk.swift:159` and `TaskLoop.swift:84-86`.
> - Adopted, suggestion (non-blocking): a `replace` target and a `type` target on the same field never compare equal, so the grant does not carry between them. Checked at `ElementReader.swift:625-627` against `ElementReader.swift:725-735`.
> - Refuted: an approved `typeAt` whose text holds a Tab can move focus into a password field. `StepRisk.swift:124-126` asks before any text with a control character, and the approval covers that one step as the card shows it.
>
> #### agy
>
> - Adopted, merged into my blocking finding: an unread focus target gives `inWebArea: false`, and a `type` then runs with no ask. Checked at `ElementReader.swift:699-701` and `StepRisk.swift:134`.
> - Adopted, suggestion (non-blocking): field approvals store targets with a nil or `about:` page. Merged with the codex claim.
> - Adopted, suggestion (non-blocking): a `replace` target does not match a `type` target on the same field. Merged with the codex claim.
> - Adopted, suggestion (non-blocking): the model's mark comes before Wield's own asks and hides their reasons, and the web-field grant still follows. Checked at `StepRisk.swift:107-111` and `TaskLoop.swift:84-86`.
> - Adopted, nitpick (non-blocking): `InputWatcher.start` adds a new local monitor on each call while the global monitor is nil. Checked at `InputWatcher.swift:20-29`.
> - Refuted: a Stop during the pointer moves before a click or scroll does not stop the post. That is the stated contract. The cancel check before the step is the last stop point (`ElementReader.swift:368-373`), and `ChatViewModel.swift` `canContinue` says a cancel cannot cut short a step in flight.
> - Refuted: `javascript:` frame addresses can be approved across sites. This is not shown to be reachable. WebKit's `AXURL` for such a frame was not traced, and the claim adds nothing beyond the `about:` suggestion above.
> - Unverifiable, not adopted: `keyboardApp` uses the frontmost app, so a non-activating panel such as Spotlight can get a key step. The plan chose this from runtime evidence (E4, `ElementReader.swift:861-863`), which I cannot rerun here.
> - Unverifiable, not adopted: one grapheme cluster longer than 20 UTF-16 units is cut short in one key event (`InputPoster.swift:48-54`). The limit was not confirmed against a source.
> - Unverifiable, not adopted: a dragged area over Wield's Settings gets the region reason instead of `.ownWindow` (`AppDelegate.swift:104-106`). The gate still refuses those steps (`StepRisk.swift:102`), and `window(under:)` was not traced.
> - Unverifiable, not adopted: `Screenshotter` checks `isNull` where `isEmpty` would fit (`Screenshotter.swift:45`). A pointed area always lies on a display, and no path that gives a zero-area overlap was found.

> ### Cross-model disposition
>
> Round 9. Both prompts were capped. The codex prompt held the diffs of `ElementReader.swift`, `ChatViewModel.swift`, `InputPoster.swift`, and `Reread.swift` (122,960 bytes). The agy prompt held `StepRisk.swift`, `TaskLoop.swift`, `TargetPlace.swift`, `InputWatcher.swift`, `ScreenPicture.swift`, and `OwnWindows.swift` (44,792 bytes). Each prompt named the files it dropped.
>
> #### codex
>
> - Adopted, Blocking: the press fallback compares only the element and its centre after the pointer moves, so a label change on that element is not judged. I confirmed it at `ElementReader.swift:551`, `:565`, and `:574-603`. Finding 2.
> - Adopted, Blocking: a key posts after a cancel during the focus read or the main-actor hop. I confirmed it at `ElementReader.swift:463` and `InputPoster.swift:71-88`. Finding 3.
> - Adopted, suggestion: the key recipient's app is not checked again before the post. Confirmed at `ElementReader.swift:861-868`.
> - Adopted, suggestion: a surrogate pair split at a snapshot edge fails `replace` on unchanged text. Confirmed at `Actions.swift:629` and `:641-645`.
> - Unverifiable, folded into the recipient suggestion: a `typeAt` whose typing follows focus to another field. Page scripts can move focus on their own, and I could not show an effect beyond what the page already sees.
>
> #### agy
>
> - Adopted, suggestion: `start` re-enters itself and orphans the secure-input timer. Confirmed at `InputWatcher.swift:50-56` and `ChatViewModel.swift:43-45`, `:284`, `:471`.
> - Adopted, suggestion: a paused run hides an earlier step failure. Confirmed at `Actions.swift:825-827`, `:842-843`, and `ChatViewModel.swift:405-408`.
> - Adopted, nitpick: format characters split label words. Confirmed at `StepRisk.swift:352`.
> - Refuted: `type` and `replace` write into secure fields because the gate checks `isSecure` only for `typeAt`. The scan skips secure fields (`ElementReader.swift:1120`), `checkedFields` refuses them (`:1350`), `isEditable` refuses them (`:1380-1386`), and `replace` checks its snapshot first (`:1417`).
> - Refuted: Settings steps get stuck in a loop of pauses because the own-window refusal is never reached. A pause over Wield's own window is the stated rule (AGENTS.md rules, `StepRisk.swift:130-135`).
> - Refuted: `start` drops new closures and nothing removes the monitors on deinit. Each caller passes the same weak-self forwarder (`ChatViewModel.swift:140-141`, `:471`).
> - Refuted: `ScreenPicture` lacks size guards. The picture sizes come from the captured image, and the capture refuses an empty area (`Screenshotter.swift:45`, `:75-76`). `pixelRect` checks the rect size (`ScreenPicture.swift:42`).
> - Unverifiable: a scroll area that holds both an element and another web area gives the wrong page. This depends on Accessibility tree shapes I cannot print here (`TargetPlace.swift:56-60`).
> - Unverifiable: reading the role of every child of a scroll area is slow on large native scroll views. Not measured.
> - Unverifiable: an address scheme other than `about` (data, blob, javascript) gives a page grant that is too wide or a false host name (`StepRisk.swift:273-276`). A document address cannot use the javascript scheme, and two data frames that share an address up to the `#` both come from the same holder.
> - Unverifiable: the pointer test for Wield's windows uses the current pointer position, not the event's position (`InputWatcher.swift:94`). This depends on timing.

> ### Cross-model disposition
>
> **Round 10.** Both CLIs were ready. Both prompts were cut down to fit the vendor size limits:
> - codex got the full-range diffs of ElementReader.swift, InputPoster.swift, InputWatcher.swift, Reread.swift, and TargetPlace.swift (114 KB).
> - agy got the source and unit-test diff of `e54a2a4..4604ba4` (37 KB).
>
> The tree was unchanged after the pass.
>
> **codex**
> - Adopted, suggestion (non-blocking): typing checks only the app between characters, not the focused field. Confirmed at InputPoster.swift:97-118 and ElementReader.swift:463-465.
> - Adopted, suggestion (non-blocking), merged into the pause-becomes-failure finding: a cancel during the last re-read returns a change, which ends the task. Confirmed at Reread.swift:35 and ElementReader.swift:628 and :809.
> - Unverifiable: clicks and keys in the Settings window do not pause a run. The local monitor watches only pointer moves (InputWatcher.swift:43), and moves over Wield windows are dropped (lines 91-97). To reach Settings, the pointer crosses other windows, and those moves pause (lines 33-39). Only a Settings window already under the pointer avoids the pause. No finding.
>
> **agy**
> - Adopted, issue (blocking), and confirmed by the skeptic: the press fallback clicks a nested control that Wield did not read. Confirmed at ElementReader.swift:700, 667, and 1029-1049.
> - Adopted, suggestion (non-blocking), merged: a key-app or focus read before the cancel check turns a pause into a failure. Confirmed at InputPoster.swift:100-105 and 127-135, and ElementReader.swift:487-491.
> - Adopted, nitpick: key up is built after key down posts. Confirmed at InputPoster.swift:107-115 and 144-152.
> - Adopted, nitpick: `WebField` equality includes the frame. Confirmed at StepRisk.swift:77-89.
> - Adopted, nitpick: the message for 0 typed characters, and the repeated key-recipient lookup. Confirmed at InputPoster.swift:80-85 and 102, and ElementReader.swift:1119-1125.
> - Adopted, nitpick, merged into the blocking finding: `pointerArrived` compares the hit element, not the control. Confirmed at ElementReader.swift:911 and 789.
> - Refuted: "a centre that moves on hover breaks the fallback" is not a defect. The `4604ba4` commit message requires an unchanged centre, and the check fails safe (ElementReader.swift:662-663).
> - Refuted on impact: `controlTarget` skips the enabled check. A click on a disabled control does nothing (ElementReader.swift:1435-1453).
> - Refuted: "do the post inside the main-actor read". After `keyRecipient` returns, no await comes before the post. Only a synchronous cancel check and event creation run there (InputPoster.swift:105-114 and 135-150).

> ### Cross-model disposition
>
> Round 11. Both CLIs were ready. Codex got StepRisk, TaskLoop, ChatViewModel, InputPoster, and InputWatcher (full range), plus the ElementReader and Actions changes since `9c07aa1~1`. Agy got StepRisk, TaskLoop, and InputPoster only, under its 48 KB cap. Each prompt named the files it left out. The tree was unchanged after the pass.
>
> #### codex
>
> - Adopted, Blocking: arrow keys on a number field leave the typed-then-button flag false. Confirmed at `TaskLoop.swift:109-114` and `ElementReader.swift:1243-1256`. Folded into the second Blocking finding with the slider and stepper instances.
> - Adopted, suggestion: the focus check after a `typeAt` click accepts any text field at the point, not the one the gate judged. Confirmed at `ElementReader.swift:1088-1091` and `:463-465`.
>
> #### agy
>
> - Adopted, suggestion: the scroll event never clears modifier flags. Confirmed at `InputPoster.swift:159-167` against `:178` and `:187`.
> - Adopted, suggestion: labels with only symbols run with no ask. Confirmed at `StepRisk.swift:408-423`.
> - Adopted, nitpick: `replace` has no password-field check. Confirmed at `StepRisk.swift:209` and `ElementReader.swift:1472-1484`.
> - Adopted, nitpick: a key Settings window gives the wrong status text and a repeat pause after Continue. Confirmed at `ElementReader.swift:1083`, `ChatPanel.swift:184-193`, and `TaskLoop.swift:82`.
> - Adopted, nitpick: TaskLoop's "invalid call changes nothing" comment does not match `stepTaken` and `approvedAsk`. Confirmed at `TaskLoop.swift:3-4`, `:98`, and `:136`. Its claim that the count goes wrong is refuted: a step that ended after Stop did run.
> - Corroborates codex: typing goes on after focus moves to another field (same suggestion as above).
> - Refuted: checking for a Wield key window before a cancel gives the wrong halt. After Stop, `Actions.swift:816-817` maps any halt during `stopping(.user)` to `stopped(.user)`, and `TaskLoop.pause` does nothing once the loop ended (`TaskLoop.swift:182-186`).
> - Refuted: showing only the first ask reason hides risk. The card line names the target (`ChatViewModel.swift:111`), and an ask that grants nothing covers one step (`StepRisk.swift:216-230`).
> - Refuted: an exact frame in `WebField` causes harm. A changed frame only asks again (`StepRisk.swift:305-306`), and two fields that collide sit on one page that already reads both.
> - Refuted: "Failed after 0 steps" after partial typing is wrong. Plan assumption 4 (`8-plan.md:26`) skips `stepTaken` on `.failed`, and the reason names the count typed (`InputPoster.swift:106`).
> - Refuted: menu-button choice changes skip the flag. A menu button opens a menu, and the pick is a click on an item of no known kind, which asks (`StepRisk.swift:408-409`).
> - Unverifiable: `keyboardSetUnicodeString` cuts off a character longer than 20 UTF-16 units (`InputPoster.swift:109-112`).
> - Unverifiable: page addresses with `data:` or `javascript:` collide across sites (`StepRisk.swift:340-343`).
> - Unverifiable: Home, End, Page Up, and Page Down change a radio or pop-up choice on macOS (`TaskLoop.swift:109-114`).

> ### Cross-model disposition
>
> Round 12. Both prompts were capped. The codex prompt held the round-11 diff of `Sources/` and `scripts/`, plus the full-range diff of `StepRisk.swift`, `TaskLoop.swift`, `InputPoster.swift`, and `InputWatcher.swift`. The agy prompt held the round-11 diff of `Sources/` only. Tests and docs were dropped from both.
>
> #### codex
>
> - Adopted, Blocking: a failed child-text read drops the label source and the gate runs (finding 1). Agy reports the same defect.
> - Unverifiable: a claim that typing in Wield's own Settings window during a reply does not pause the run. The path for opening Settings without crossing another app's window is not shown (`InputWatcher.swift:33-48`).
>
> #### agy
>
> - Adopted, Blocking: an approved `typeAt` at a target that is not a text field always fails after the click (finding 3).
> - Adopted, Blocking: the role-description line sits outside the untrusted tags (finding 2).
> - Adopted, Blocking: the failed child-text read (finding 1). This corroborates codex.
> - Adopted, suggestion: `checkedFields` compares only the first label.
> - Adopted, nitpick: `no-field-focus` in `changeChecks` is unreachable.
> - Refuted: a claim that the `re`/`un` prefix rule adds wrong asks. It only adds asks, which is the safe direction. "Ordered list" already asked through the `order` prefix before `3628193` (`StepRisk.swift:189`).
> - Refuted: a claim that the secure-field check in `replace` mislabels a failed read. The message names a field Wield cannot tell is not a password field (`ElementReader.swift:1548-1550`).
> - Refuted: a claim that a click on a password field or a `replace` of one goes around the gate. A click into a text field only places the cursor (`StepRisk.swift:429`), and `replace` fails before it writes (`ElementReader.swift:1548`).
> - Unverifiable: a claim that `record` reads `Task.isCancelled` before the input watcher's main-thread handler cancels the run. The event order on the main thread is not shown (`ElementReader.swift:324-336`).
> - Unverifiable: a claim that the same user click either pauses or fails a `typeAt`, depending on whether the frontmost app changes first (`InputPoster.swift:102-104`).
> - Unverifiable: a claim that a scroll changes slider or number-field values and so must set the form flag (`TaskLoop.swift:111`).
> - Unverifiable: claims about a second child's text, repeated child reads costing time, and an editable element under a control ancestor (`ElementReader.swift:1141`, `:1935`).
> - Unverifiable: a claim that `ax-element-gone` belongs in `changeChecks` (`Actions.swift:574-581`).

> ### Cross-model disposition
>
> Round 13. Both prompts were capped.
> - **codex prompt:** the round-12 diff of `Sources/`, `Tests/`, and `scripts/`, plus the full-range diff of `StepRisk.swift` and `PromptComposer.swift`.
> - **agy prompt:** the round-12 diff of `Sources/` only.
>
> Docs were dropped from both.
>
> #### codex
>
> - **Adopted, Blocking:** the non-field `typeAt` page check accepts `about:blank` and `about:srcdoc` frames as one page (finding 1). Agy reports the same defect.
>
> #### agy
>
> - **Adopted, Blocking:** the `about:` frame match (finding 1). This corroborates codex.
> - **Adopted, Blocking:** the "changed nothing" reason after a successful write (finding 2).
> - **Adopted, suggestion:** no hit test for the field focused after a non-field `typeAt` click.
> - **Adopted, suggestion:** escaping is exact-match and case-sensitive.
> - **Refuted:** a claim that the non-field ask hides the web-field ask, so Approve types into a web page without warning. One reason per ask is the design (`StepRisk.swift:240-246`). This ask grants nothing, so later text into that field asks again (`StepRisk.swift:327-332`).
> - **Refuted:** a claim that `read` turning fatal Accessibility errors into `unread-control` is a defect. The step still fails before it acts (`ElementReader.swift:1531`). Only the message differs.
> - **Unverifiable:**
>   - a claim that a model reply quoting `</conversation>` closes the transcript tag. Model output is not screen text (`PromptComposer.swift:217-225`).
>   - a claim that the app name, the title, and the address need a length cap and one-line flattening. They sit inside tags and are escaped (`PromptComposer.swift:125-131`).
>   - a claim that the gate must judge every child's text, not only the first. The first child is the documented label source (`StepRisk.swift:26-27`).
>   - a claim that `firstChildText` must reuse the children list that `readFields` already read. This is a speed and snapshot change with no measured cost (`ElementReader.swift:1329`, `:1989-1996`).
>   - a claim that a press must read the page address again for a single-page-app route change (`ElementReader.swift:1062-1085`).

> ### Cross-model disposition
>
> **codex** (capped prompt: diffs of StepRisk, TaskLoop, ChatViewModel, PromptComposer, InputPoster, InputWatcher, TargetPlace, Reread, ChildText, and ScreenPicture. Every other file was dropped.)
> - Adopted, suggestion: a failed Esc registration is only logged. Confirmed at `ChatViewModel.swift:617-624`. My own check adds that Esc still pauses the task through the monitor, except under secure input.
> - Adopted, nitpick: control `true` parses as control 1. Confirmed at `Actions.swift:419` and by a swiftc run.
> - Refuted as a safety defect: input in the Settings window does not stop Accessibility steps. Those steps never use the keyboard, and key and typing steps pause with `wieldHasKeys` (`InputPoster.swift:84-89`, `ElementReader.swift:1137`). Kept only as the doc-conflict nitpick against `AGENTS.md:188`.
>
> **agy** (capped prompt: diffs of StepRisk and PromptComposer only.)
> - Adopted, suggestion: text steps at a password field are not refused at the gate. Confirmed at `StepRisk.swift:246`, `ElementReader.swift:1441`, and `:1553`.
> - Adopted, suggestion, merged with my own finding: a `typeAt` at an unread or unnamed place asks, and after Approve it clicks but never types. Confirmed at `StepRisk.swift:97-99` and `:283-286`.
> - Adopted, suggestion: zero-width format characters get past the tag escape. Confirmed at `PromptComposer.swift:229-235`.
> - Adopted, suggestion: the app name in asks has no cap. Confirmed at `StepRisk.swift:318` and its siblings.
> - Adopted, nitpick: the look note's wording after Continue and for command connections. Confirmed at `PromptComposer.swift:80-83` and `:103-105`.
> - Refuted: newline and control-character asks for `replace`. A replace writes through Accessibility attributes (`ElementReader.swift:1680`, `:1704`) and posts no key events.
> - Refuted as a gate bypass: invisible or control characters inside a label. The app or page that sets the label also sets what the control does, so it gains nothing over choosing a harmless word.
> - Refuted: a coordinate `type` followed by `replace` in one batch. The replace checks its snapshot first and fails with `stale-text` on a changed field (`ElementReader.swift:1633`).
> - Refuted, not a defect: the per-call cost of the tag scan. Commit 2f095ba measured about 0.01 ms per label.
> - Unverifiable, not reported: `data:` and `javascript:` frame addresses sharing page approvals across sites. I could not confirm what address WebKit reports for those frames.
> - Merged into the unread-`typeAt` finding: the order of asks hides the place ask for a `typeAt`.
>
> No skips. Both CLIs were ready and returned output.
