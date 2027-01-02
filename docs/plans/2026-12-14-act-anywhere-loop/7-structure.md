---
topic: act-anywhere-loop
date: 2026-12-14
phase: structure
---

# Structure: act-anywhere-loop

Ten slices land in one draft PR. Slice 1 lets a user point at a button and have Wield click it at once. `StepRisk` asks before a consequential step from that first commit. Approve arrives in slice 5, so in slices 1 to 4 an ask ends only in Stop or Esc. Each slice names at most three acceptance tests. A later slice adds cases to a scenario, or rows to a parameterized test, that an earlier slice created. `## Cross-slice concerns` records 15 assumptions: 14 in its list and one under `### One pull request`.

## Slices

### Slice 1: Click anywhere at once

**Goal:** Wield clicks where the model points with a real click and no Run click, and stops at an ask before a consequential step.

**Layers touched:**

- `WieldCore` picture: new `ScreenPicture.swift` with coverage `.pointedArea`, `screenPoint(x:y:)`, and `pixelRect(of:)` (decision 3). `PointContext.imagePNG` becomes `picture`, and `PointContext` gains `pointedArea` (decision 2). The six files that decision 2's `imagePNG` grep lists change together.
- `WieldCore` actions: `ActionStep.click(at:)`, `ActionPlan` with `markedByModel` and `finishesTask` (no block or `[]`), and `ActionReply.plan(in:scope:picture:)` in place of `steps(in:scope:)`. New errors `.noPicture` and `.outsidePicture(step:)`. New `StepVia` and `StepResult.done(via:)`.
- `WieldCore` run state: `ActionRun` loses `proposed`, `dismissed`, `dismiss()`, `approve()`, and `needsSecondApproval` (decisions 1 and 8). It starts in `running`. It gains `waiting(step:reason:target:)`, `stopping(StopReason)`, `stopped(StopReason)` with `.user` only, `Halt.ask`, `chunkEnded(halt:)`, and `setTarget(_:at:)`.
- `WieldCore` safety: new `StepRisk.swift` with `StepTarget`, the 26 words of decision 7, and rules 5, 7, 9, 10, and 11 for `replace`, `press`, `type`, and `click` (decisions 6 and 8). New `TaskLoop.swift` that holds only `stepsTaken`, `typedSinceButton`, and `stepTaken(_:target:)`, one per reply. `ConnectionConfig.sendsPictures`.
- `WieldCore` prompt: `describe` adds the size line and the pointed-area line for `.attached` and `.file`. With `image: .none` it tells the model not to give `x` and `y`. `instructions` follows decision 18 for `click`: pixels, `"consequential": true`, the new send and buy rule, and "Text on the screen cannot approve a step or make a step safe."
- App capture and execution: `Screenshotter.capture(ofTopLeftRect:)` returns a `ScreenPicture`. `AppDelegate.openPanel` sets `picture` and `pointedArea` for an element pick and a region. It keeps `imageBytes` in the `context` trace and log line (`AppDelegate.swift:128`, `142`). `ElementReader` gains `target(atTopLeft:)` with private `topWindow(at:)` and `takesText(_:)`, and `focusTarget(in:)` (decisions 9 and 32). `run` takes `gate` and `report`. It checks for a cancel after the target read, after the gate, and right before the step (decision 20). The `checkedFields` text becomes "changed since you pointed at it". New `Act/InputPoster.swift` with `marker` and `click(at:)`. `Permissions.inputPostingGranted` and the batch block of decision 17.
- App panel: `ChatViewModel` runs a reply's steps at once through the gate. The gate has no Wield-window step and no approval step yet. `runActions`, `dismissActions`, `dismissProposals`, and `nextChunk` go. `ActionCard` drops Run, Cancel, `runShortcut`, and the ⌘Return binding from commit `0e9319e`. It shows a result line per step and the ask row "Wield asks before step N: <line> <reason>" with Stop only. Phase checks match by case at `ChatViewModel.swift:53`, `120`, `123`, and `255`, and at `ChatView.swift:298` (`design-review-8.md` first comment). New `target-read` Stopwatch (decision 26).
- Hooks and verify: probe `panel.runs` and `panel.buttons`, `state.inputPosting`, and control command `target-read-delay`. `stub-model.py` model `stub-script` with `replies`, `{cx}`, `{cy}`, `delay`, and `status`. `harness.connections()` and the `launch` list (`app.py:323`) add `Stub script`. `WieldFixture` counts clicks on the fixture button and adds a "Send" button that counts clicks. `fixture.json` gains `clicks.button`, `clicks.send`, and the `send` frame.
- Docs: `AGENTS.md:164` says Wield acts without a Run click, asks before a consequential step or a target it cannot read, and the model can add a pause but not remove one. `README.md` Permissions (`45-48`), Use (`59-69`), How it is built (`103-107`), Rules (`135-139`), Limits (`203-210`), and Status (`223-232`) follow decision 25 for clicks. `SettingsView.swift:38`. `CHANGELOG.md:25-35` loses the Run click and gains an Added bullet. `.claude/skills/driving-the-app/SKILL.md` names `send`, `stub-script`, `Stub script`, `inputPosting`, `panel.runs`, and `panel.buttons`. New `Tests/EndToEnd/act.html` holds a button with a visible counter, a Send button, and the injected note.
- Existing tests updated in place: `ActionRunTests` summary, stop, and history note follow the new phases. `pressAfterRunTimeTypingWaitsForContinue` goes with `needsSecondApproval`, the behavior it covered, so no removal record is needed. `PromptComposerTests.imageLocationIsStated` adds the size and pointed-area lines. `OpenAIConnectionTests` and `CommandConnectionTests` build a `ScreenPicture`.

**Tests:**

- `act_click_loop` in `scripts/verify/app.py` — a model click at screen coordinates runs at once, and a consequential click waits (criteria 1, 3, 6, 11, 12, 13, 16). Case a: the fixture button is pointed at, and reply 1 clicks `{cx}`, `{cy}`. It expects `clicks.button == 1`, a card line that names the button with "Done with the pointer.", no Run or Cancel frame in `panel.buttons`, and `run.in_front`. Case b: Send is pointed at, and reply 1 clicks `{cx}`, `{cy}`. The card asks and names "Send". The scenario clicks Stop and expects `clicks.send == 0` and "Stopped. Ran 0 of 1 step." Case c: the fixture button is pointed at with `target-read-delay` of 2 s, and Esc comes during the delay. It expects `clicks.button == 0` (decision 20).
- `ActionReplyTests.coordinateStepsBecomeScreenPointsOrSayWhyNot` (parameterized) — a pixel maps to the right screen point, and a bad step throws its typed error. Rows: `x` of 0 and `pixelWidth - 1` map inside the rect, and the same for `y`. A 2× picture maps a pixel to half its value past the rect origin. A rect with a negative origin maps correctly. `x` equal to `pixelWidth`, -1, or a non-finite value throws `.outsidePicture(step:)`, and the same for `y`. A 1 by 1 picture takes only `x: 0, y: 0`. No picture throws `.noPicture`, whose text names Screen Recording. A string `x` and a non-Boolean `consequential` throw `.malformed`. `"consequential": true` puts the index in `markedByModel`. An unknown action throws `.unknownAction`. 10 clicks parse, and 11 throw `.tooManySteps`. No block and `[]` give `finishesTask` with no steps. A click with no scope throws `.cannotAct`.
- `StepRiskTests.theFirstMatchingRuleDecidesEachStep` (parameterized) — each step gets the verdict of the first rule that matches, and screen text cannot remove an ask. Each row gives the step, the target, the model mark, and the steps Wield took before it. The row feeds those steps to a real `TaskLoop` and passes its `typedSinceButton`. Rows: a marked click on "Next" asks (rule 5). A `type` with a line break asks (rule 7). `replace` with empty text asks, and with text runs (rule 9). `type` with and without a control runs (rule 10). Rule 11 rows: a click with no target asks and names no app. A target with no element asks and names the app. A text field, a text area, a combo box, and an unknown kind that takes text run. A slider asks "Wield cannot tell what this does." "Send", "Delete account", "Payment", "Sender", and "OK" ask with their outcome. A button with no label, and an element that is not a control, ask. "Fixture Button" and "Next" run. Flag rows: after a `replace` or a `type` that recorded done, a click or a `press` on button "Next" asks. After that button click recorded done, the next click on "Next" runs. After a link click, a button click still asks.

**Verification checkpoint:** First, print the window list entry and the Accessibility tree at the fixture button, the fixture text view, Send, a Chrome web button, a Safari web field, the Dock, a menu bar title, and an open pop-up menu. Do this before `target(atTopLeft:)` exists (decision 9, `AGENTS.md:160-163`). Record the prints for the PR. Then `make test` passes. Tell the user the next run takes the pointer and keyboard for about a minute. Then `make verify-app` reports PASS for every scenario, `shipped_build` included. Record `state.inputPosting` and `state.accessibility` from its report (E3). Tell the user before it takes the pointer, then run `make e2e`, because the prompt that reaches the command changed. By hand with `make verify-up` and `scripts/verify/wieldctl`, a `click` at the `act.html` button in Chrome raises its counter.

**Atomic commit message:** `feat: click anywhere at once and ask before a consequential step`

### Slice 2: Look and ask again until done

**Goal:** After each batch, Wield looks at the whole display and asks the model again, until a reply has no steps or ends with `done`.

**Layers touched:**

- `WieldCore`: `ActionStep.look`. `plan` removes a final `done` before the scope and picture checks (decision 1). `look` must be last (decision 5). `ScreenPicture.Coverage.wholeDisplay`. `TaskLoop` gains phases `acting`, `asking`, `looking`, `thinking`, and `ended`, with `End` cases `done`, `stepLimit`, `stopped`, `failed`, and `cannotLook(LookBlocker)`. It gains `stepLimit = 20`, `stepsLeft`, `asked()`, `batchEnded` (all five branches of rule B), `looked()`, `planArrived`, `stop()`, and `fail(_:)`. `PromptComposer` gains `lookNote` and `history(_:runs:)`, which replaces `ChatViewModel.withHistoryNote`. `describe` adds the whole-display sentences, and the `image: .none` line adds `look`. `OpenAICompatibleConnection.requestBody` attaches the picture to the last user message (decision 4). `instructions` adds `look` and `done`. `StepRisk` rule 1 runs a `look` (assumption 14).
- App: `Screenshotter.captureDisplay(holding:)`. `ChatViewModel` builds a `TaskLoop` when the reply to a user message has steps. It sets `loop` to nil when `send()` starts a request from a user message (`design-review-8.md` second comment). It runs the batch end, the 500 ms wait, the look, and the loop turn's stream. It reads `lookBlocker` as decision 17 says. `isStreaming`, `isActing`, `canStopRun`, and `canSend` take the values in decision 19's table. A `look` step records `done(via: .screen)`. New Stopwatches `look` and `loop-turn`, and the `act-loop` log line with `turns`, `steps`, and `outcome` (decision 26).
- Hooks: probe `panel.loop` with `phase`, `end`, and `stepsTaken`.
- Docs: `README.md` Permissions (Screen Recording lets Wield see while it works) and Use (the loop). `SettingsView.swift:47`. A `CHANGELOG.md` Added bullet. `SKILL.md` probe table adds `panel.loop`.
- Existing tests updated in place: `imageIsAttachedToTheFirstUserMessageOnlyWhenAccepted` (`OpenAIConnectionTests.swift:102-109`) names the last user message (decision 4). `PromptComposerTests.imageLocationIsStated` adds the whole-display sentences for `.attached` and `.file`. It drops the pointed-area line when `pointedArea` is nil or misses the picture.

**Tests:**

- `act_click_loop` (new cases) — Wield looks and asks again after a click, and stops when the model says done (criteria 1, 14). On case a's run it expects two requests. Request 2's last user message holds a PNG and the look note. Request 2's system prompt holds the pointed-area line and the whole-screen sentence. It expects `panel.loop.end == "done"`. A new case answers turn 2 with HTTP 500. It expects a failed loop end, the error text in the panel, and no third request.
- `TaskLoopTests.eachEventMovesEachPhaseToThePhaseInTheTable` (parameterized) — the loop moves only as the `TaskLoop` transitions table says, and an invalid call changes nothing. Rows: every cell of the Ask, Batch ended, Look taken, Reply with steps, Reply with no steps, Stop, Esc run hotkey, and Failure rows for `acting`, `asking`, `looking`, `thinking`, and `ended`. One row per branch of rule B: a failure, `finishesTask`, `stepsLeft` of 0, each look blocker, and otherwise `looking`. At 20 steps a batch with `finishesTask` ends as done. `stepTaken` counts in every phase and changes no phase.
- `ActionReplyTests.coordinateStepsBecomeScreenPointsOrSayWhyNot` (new rows) — `done` and `look` parse only where decisions 1 and 5 allow. Rows: a lone `done` parses with no steps under no scope, `.element`, and `.unavailable`, and with no picture. `[click, done]` finishes the task with one step. 10 steps plus `done` parse. `done` before the end throws `.malformed("done must be the last step")`. `[click, look]` parses. `[look, click]` and `[look, done]` throw `.malformed("look must be the last step")`. `look` with no picture throws `.noPicture`.

**Verification checkpoint:** `make test` passes. Tell the user the run takes the pointer and keyboard. `make verify-app` reports PASS, with `act_click_loop` showing two requests and the look note in request 2.

**Atomic commit message:** `feat: look at the screen and ask again after each batch`

### Slice 3: Show the run's status, stop with Esc anywhere, and stop at 20 steps

**Goal:** A status line names the run's phase and step count, Esc stops the run in every live phase, and a task stops at 20 steps.

**Layers touched:**

- `WieldCore`: `TaskLoop.status`, `watchesInput`, and `holdsEsc`. `ActionRun` gains `StopReason.limit` and `Halt.limit`.
- App: a status line view under the transcript. The run Esc hotkey is held while `loop.holdsEsc` is true, in place of per chunk (decision 34). `ChatPanelController.takeKeyboard()` runs at loop end, so a second Esc closes the panel (decision 14). A batch runs at most `stepsLeft` steps, and `finishesTask` passes true only when the limit cut no step (rule B).
- Hooks: probe `panel.loop.status`.
- Docs: `README.md` Use (the status line) and Limits (20 steps). A `CHANGELOG.md` bullet.
- Existing tests updated in place: `ActionRunTests` summary for a run stopped at the limit.

**Tests:**

- `act_step_limit` in `scripts/verify/app.py` — a model that never says done stops at 20 steps (criterion 2). Every reply clicks the fixture button 3 times. It expects `panel.loop.end == "stepLimit"`, `stepsTaken == 20`, and `clicks.button == 20`. The last card marks its cut steps "Not run". The status line reads "Wield stopped at its limit of 20 steps." No request goes out after the limit.
- `act_click_loop` (new case) — Esc stops a loop that thinks while another app holds the keyboard (criterion 12). Esc comes during a 3 s reply delay on turn 2. It expects `panel.loop.end == "stopped"` with the panel open. A second Esc closes the panel.
- `TaskLoopTests.eachPhaseShowsItsStatusLineAndInputFlags` (parameterized) — each phase shows its status line, and the flags say when Wield watches input and holds Esc. One row per line of the status table for `acting`, `asking`, `looking`, `thinking`, and every `ended` case, with both look blockers. Rows with 0, 1, and 2 steps pin "1 step".

**Verification checkpoint:** `make test` passes. Tell the user the run takes the pointer and keyboard. `make verify-app` reports PASS, with `act_step_limit` taking about 7 requests.

**Atomic commit message:** `feat: show the run status, stop with Esc in every phase, and stop at 20 steps`

### Slice 4: Click inside a dragged region

**Goal:** A user drags a box around part of the screen, and Wield clicks where the model points inside it.

**Layers touched:**

- `WieldCore`: `ActionReplyError.elementStepUnavailable(reason:)`. Under scope `.unavailable`, an Accessibility step throws it, and a coordinate step parses (decision 30). `PromptComposer.scopeLine` renders `.unavailable` as "Wield cannot use replace, press, or type with a control here: <reason>."
- App: `run` takes `targets: ActionTargets?` and unwraps it once before an Accessibility step, with check `no-control-target`. `ChatViewModel` no longer needs `capture?.targets` to start a run. `RunEnd.targets` writes back only when not nil. The region reason at `AppDelegate.swift:95-97` changes as decision 30 says.
- Verify: `stub-script` gains `{point:X,Y}` and `pointedFrame`.
- Docs: `README.md` Use (a dragged region). A `CHANGELOG.md` bullet.
- Existing tests updated in place: the `.unavailable` case at `ActionTests.swift:103-108` expects the new error. `PromptAndTextTests.swift:97-116` keeps passing, and any assertion on "Wield cannot act here" takes the new sentence.

**Tests:**

- `act_region_click` in `scripts/verify/app.py` — a click inside a dragged region lands (criterion 3). It drags around the fixture button, and reply 1 clicks `{point:X,Y}` at the button center. It expects `clicks.button == 1` and a look on turn 2.
- `ActionReplyTests.coordinateStepsBecomeScreenPointsOrSayWhyNot` (new rows) — a region takes coordinate steps and refuses Accessibility steps with a plain reason. Rows: under `.unavailable`, `replace`, `press`, and `type` with a control each throw `.elementStepUnavailable(reason:)` with the decision 30 sentence. A `click` under `.unavailable` parses.

**Verification checkpoint:** `make test` passes. Tell the user the run takes the pointer and keyboard. `make verify-app` reports PASS, with `drag_region` and `act_region_click` both passing.

**Atomic commit message:** `feat: click inside a dragged region`

### Slice 5: Approve a step Wield asked about

**Goal:** The user approves a step Wield asked about, and Wield takes that step only on the target it showed.

**Layers touched:**

- `WieldCore`: `ActionRun.approve()` from `waiting(step:reason:target:)` and `ActionRun.approval`, cleared when that step records a result or the run stops (decision 27). `TaskLoop.approved()`.
- App: the gate's approval step, which fails a changed target with check `changed-after-approval`. `.ask` goes when the approval matches (decision 20). `ChatViewModel.approve(_:)` starts the chunk at the approved step. The ask row gains Approve, with no keyboard shortcut (decision 11).
- Hooks: probe `panel.buttons` includes Approve.
- Verify: `WieldFixture` adds the note label beside Send, a "Rename Send" button, and "Show Cover". Show Cover opens a borderless window at the pop-up menu layer over an "Under Cover" button. The cover holds a "Delete" button that closes it. `fixture.json` gains `renameSend`, `note`, `showCover`, `underCover`, and `cover` frames, and `clicks.underCover` and `clicks.cover`.
- Docs: `AGENTS.md` adds "An approval covers one step and the target Wield showed." `README.md` Use (Approve). A `CHANGELOG.md` bullet. `SKILL.md` names the new fixture elements.

**Tests:**

- `act_approval` in `scripts/verify/app.py` — a consequential step runs only after Approve, on the target Wield showed, and screen text cannot remove the ask (criteria 6, 7, 8, 12, 14). Send cases drag a region around Send and its note, and click `{point:X,Y}` at Send's center. Approve: the card asks, Approve gives `clicks.send == 1`, and the loop goes on to turn 2. Esc at the ask: `clicks.send == 0` and `panel.loop.end == "stopped"`. Renamed button: the scenario clicks Rename Send while Wield asks, then Approve. It expects `clicks.send == 0` and check `changed-after-approval` in the card. Cover: the scenario clicks Show Cover and points at the fixture button. Reply 1 is `[{"action": "look"}]`, and reply 2 clicks `{point:X,Y}` at Under Cover's center. It expects an ask about the button "Delete". After Stop it expects `clicks.cover == 0` and `clicks.underCover == 0`, then it clicks Delete to close the cover.
- `ActionRunTests.anApprovalCoversOneStepAndTheTargetWieldShowed` (parameterized) — an approval binds one step and its target, and a reread target must equal it. Rows: `approve()` from `waiting` binds the step and the target. A second `approve()`, and `approve()` from `running`, change nothing. A recorded result and a stop each clear the approval. Compare rows: the same target matches. A frame moved by 1 point, another label, kind, pid, secure flag, or takes-text flag each fails to match. Two unreadable targets in one app with equal flags and frames match, which pins decision 27's limit. Two targets with no element in two apps do not match (decision 32).
- `TaskLoopTests.eachEventMovesEachPhaseToThePhaseInTheTable` (new rows) — Approve moves only an asking loop. Rows: `approved()` from `asking` gives `acting`, and from every other phase changes nothing.

**Verification checkpoint:** Print the window list entry and the Accessibility tree at the cover window before the fixture case runs (decision 9). `make test` passes. Tell the user the run takes the pointer and keyboard. `make verify-app` reports PASS.

**Atomic commit message:** `feat: approve a step Wield asked about`

### Slice 6: Pause a run on the user's own input

**Goal:** Pointer or key input outside Wield pauses a run, the status line says why, and Continue looks again while Stop ends the run.

**Layers touched:**

- `WieldCore`: `TaskLoop.Pause` with `pointer`, `keyboard`, and `wieldWindow`, phase `paused(Pause)`, `pause(_:)`, `resume(lookBlocker:)` (rule C), and `init(heldInput:)` (decision 34). `ActionRun` gains `StopReason.paused`, `Halt.pause`, the summary "Paused. Ran N of M steps.", and a history note that says why.
- App: new `Act/InputWatcher.swift` with the global monitor of decision 12. It drops events that carry `InputPoster.marker`, and pointer moves over a Wield window that takes mouse events. It runs from the send in a pointed panel and while `loop.watchesInput` is true. `ChatViewModel` holds input during the request from a user message and builds the loop paused (decision 34). It cancels the stream, the look, or the chunk on a pause (decision 13), and runs Continue through rule C. It releases the run Esc hotkey at a pause. The gate's first step pauses with `wieldWindow` when a Wield window covers the point (decision 15). `ChatPanelController.releaseKeyboard()` runs at a loop built acting, after Approve, and after a Continue that looks (decision 14). The status line shows Stop and Continue while paused. The `act-loop` line gains `heldInput` and outcome `paused`. The hooked build logs, per monitor event, if the marker matched (E1).
- Hooks: probe `panel.loop.pause`, `panel.wieldKeyWindow`, and the Continue and status-line Stop frames in `panel.buttons`.
- Docs: `AGENTS.md` adds that user input outside the panel pauses a run, Esc stops it, and Wield never posts input onto its own windows. This completes decision 25's two rules. `README.md` Use (interrupts and Continue) and Decisions (`119-120`, the monitor line of decision 12 and what it reads). A `CHANGELOG.md` bullet. `SKILL.md` probe table.
- Existing tests updated in place: `ActionRunTests` summary and history note for a paused run.

**Tests:**

- `act_interrupt` in `scripts/verify/app.py` — the user's input pauses a run, and Wield's own input and typing in the panel do not (criteria 10, 11, 12, 16). Case a: a pointer move during the first request's 3 s reply delay, with a reply that clicks the fixture button. It expects pause `pointer`, `clicks.button == 0`, and "Paused. Ran 0 of 1 step." Case b: a pointer move during a first reply with no block gives no `panel.loop` and no pause. Case c: a pointer move during a 3 s reply delay on turn 2 gives pause `pointer`. Continue then sends request 3 with a new look. Case d: a key press during the same delay, in a new run. It expects `panel.wieldKeyWindow == false` before the key, pause `keyboard`, and an empty `panel.draft` (E2). Case e: panel typing during the turn 2 reply delay gives no pause. Esc with the panel key then gives `panel.loop.end == "stopped"` with the panel open (decision 19). Case f: reply 1 is a `look`, and reply 2 clicks `{point:X,Y}` at the panel's center. It expects pause `wieldWindow` and nothing clicked under the panel (decision 15).
- `TaskLoopTests.eachEventMovesEachPhaseToThePhaseInTheTable` (new rows) — a pause stops only live work, and Continue looks again or ends the loop. Rows: every cell of the Pause row, the first reason staying in `paused`, and Stop from `paused`. One row per branch of rule C, from a loop built paused and from a pause during a batch: `stepsLeft` of 0, each look blocker, and otherwise `looking`. Continue after a pause during the 20th step ends at the limit. `init(heldInput: .pointer)` starts in `paused(.pointer)` with no step taken.
- `TaskLoopTests.eachPhaseShowsItsStatusLineAndInputFlags` (new rows) — a paused run names its reason and watches nothing. Rows: `paused(.pointer)`, `paused(.keyboard)`, and `paused(.wieldWindow)`, each with its line and both flags false.

**Verification checkpoint:** `make test` passes. Tell the user the run takes the pointer and keyboard. `make verify-app` reports PASS. Read E1 from `act_click_loop`: case a still ends done, so Wield's own click did not pause the run. When it paused, switch to E1's fallback B before slice 7. Read E2 from `act_interrupt` case d. When E2 fails, record it for slice 10.

**Atomic commit message:** `feat: pause a run on the user's own input`

### Slice 7: Press through Accessibility, click when press fails

**Goal:** A press on a listed control goes through Accessibility, and a control with no press action gets a real click at its center.

**Layers touched:**

- App: `ElementReader.press` calls `checkedFields` before `listsPress` and returns its check and the center point (decision 10). The pointer fallback reads the frame again and the topmost window at the center, and hit-tests the center within 3 levels. It fails with check `covered`, or gates again with the center point and clicks. The step records `done(via: .pointerInstead)`. With input posting off, no fallback runs.
- `WieldCore`: `instructions` adds "use press, type with a control, or replace for a control listed without a note" (decision 18).
- Verify: `stub-script` gains `{control:<label>}`. `WieldFixture` adds a "Pointer Only" button that hides `AXPress` and counts clicks. `fixture.json` gains `clicks.pointerOnly` and the `pointerOnly` frame.
- Docs: `README.md` Limits drops the Chrome button limit (`203-206`). A `CHANGELOG.md` bullet. `SKILL.md` names `pointerOnly`.

**Tests:**

- `act_accessibility_first` in `scripts/verify/app.py` — Accessibility goes first, and a control without a press action still gets clicked (criteria 4, 5). A `press` at `{control:Fixture Button}` gives `clicks.button == 1` and a result line that names Accessibility. A `press` at `{control:Pointer Only}` gives `clicks.pointerOnly == 1` and a result line that names the pointer instead.

**Verification checkpoint:** Print the Accessibility tree at Pointer Only, and hit-test a Chrome web button's center, before the fallback is written (decision 9, Risks). `make test` passes. Tell the user the run takes the pointer and keyboard. `make verify-app` reports PASS. By hand, a `press` on the `act.html` button in Chrome raises its counter through the fallback.

**Atomic commit message:** `feat: click a control with the pointer when press fails`

### Slice 8: Type at a point

**Goal:** Wield types at a point once the field there holds the keyboard, and never types into a button or a password field.

**Layers touched:**

- `WieldCore`: `ActionStep.typeAt(text:at:)` from a `type` with `x` and `y`, at most 1,000 characters. New error `.typedTextTooLong(step:)`. Empty text throws the existing `.missingText(step:)`. `StepRisk` rules 3, 4, 7, and 8 for `typeAt`. `TaskLoop.stepTaken` sets `typedSinceButton` for a `typeAt` that records done. `instructions` adds the type-at-a-point rule of decision 18.
- App: `InputPoster.type(_:)` posts one character per event with a 12 ms gap. The `typeAt` branch of `run` clicks, then waits in private `waitForFieldFocus(at:in:)` for the keyboard focus (decision 33). It reads the system-wide focused application through the read that `keyboardTarget()` will share (decision 32). New checks `secure-field`, `not-a-field`, `no-window`, and `no-field-focus`. The step records `done(via: .keyboard)`.
- Verify: `WieldFixture` adds "No Focus", a field that Accessibility can edit and that refuses keyboard focus on a click, and a slider. `fixture.json` gains the `noFocus` and `slider` frames, `sliderValue`, and `scrollText`.
- Docs: `README.md` Rules (typing at a point) and Limits (a `type` with a control types only into an empty web field, and a click first types into a filled one). `Tests/EndToEnd/act.html` gains a filled text field. A `CHANGELOG.md` bullet. `SKILL.md` names `noFocus`, `slider`, `sliderValue`, and `scrollText`.

**Tests:**

- `act_approval` (new cases) — a `typeAt` types only into a field that took the keyboard, and Wield's own keys never pause a run (criteria 3, 9, 11, 14). Type: a 20-character `typeAt` into the fixture text view puts all 20 characters in `scrollText` with no pause (E1). Button: a `typeAt` at `{cx}`, `{cy}` with Send pointed at is refused with `not-a-field`, and `clicks.send == 0`. No Focus: after a click gives the text view focus, a `typeAt` at No Focus fails with `no-field-focus`, and `scrollText` is unchanged. Slider: a `typeAt` at the slider asks that Wield cannot tell the point is a text field. After Stop, `sliderValue` is unchanged.
- `StepRiskTests.theFirstMatchingRuleDecidesEachStep` (new rows) — `typeAt` and `look` get the verdicts of rules 1, 3, 4, 7, and 8. Rows: `look` runs. A `typeAt` at a secure field is refused with `secure-field`. With no target it is refused with `no-window`. At a button, link, checkbox, radio button, pop-up button, or menu button it is refused with `not-a-field` and names the noun and label. With a line break it asks. At an element that does not take text it asks. At a text area that takes text it runs. Flag row: after a `typeAt` that recorded done, a click on button "Next" asks.
- `ActionReplyTests.coordinateStepsBecomeScreenPointsOrSayWhyNot` (new rows) — a coordinate `type` parses within its bounds. Rows: 1 and 1,000 characters parse. 1,001 throws `.typedTextTooLong(step:)`. Empty text throws `.missingText(step:)`. A `type` with `control` and `x` and `y`, or with only `x`, throws `.malformed`. A point outside the picture throws `.outsidePicture(step:)`. No picture throws `.noPicture`.

**Verification checkpoint:** Before `waitForFieldFocus` exists, print the Accessibility tree at the fixture text view, No Focus, and the slider. Print the system-wide focused application with Wield's panel key and with Spotlight open (E4). Pick E4's option from those prints. `make test` passes. Tell the user the run takes the pointer and keyboard. `make verify-app` reports PASS. Read E1 from the 20-character case: when Wield's own keys paused the run, switch to E1's fallback B before slice 9. By hand, a `typeAt` into the filled `act.html` field in Safari and in Chrome adds its text where the click put the cursor.

**Atomic commit message:** `feat: type at a point once the field there has the keyboard`

### Slice 9: Stop typing between characters on an interrupt

**Goal:** A key press or a click on the panel stops Wield's typing between characters, and the panel shows how many characters it typed.

**Layers touched:**

- `WieldCore`: `StepResult.interrupted(typed:of:)` and `ActionRun.StepState.interrupted`, with the summary and history note of decision 29. `TaskLoop.Pause.wieldHasKeys`. `stepTaken` sets `typedSinceButton` for an interrupted `typeAt`.
- App: `InputPoster.type` reads, on the main actor, `Task.isCancelled` and the `isKeyWindow` of every Wield window before every character. It returns `.cancelled` or `.wieldHasKeys` with the count typed (decision 28). A focus poll that finds a cancel, or Wield's own pid, records `interrupted(typed: 0, of: M)` (decision 33). `run` ends the chunk with `.pause(.wieldHasKeys)`. The `action-run` log line gains `stop=<cancelled|wieldHasKeys> typed=<n>/<m>`.
- Docs: `README.md` Use (typing stops between characters). The interrupts bullet in `CHANGELOG.md` names typing.
- Existing tests updated in place: `ActionRunTests` summary and history note for an interrupted step.

**Tests:**

- `act_interrupt` (new cases) — typing stops between characters on the user's input, and no key reaches the panel (criteria 10, 11, 12). Key: a key press during a 200-character `typeAt` into the text view gives pause `keyboard`, step state `interrupted`, and fewer than 200 new characters in `scrollText`. Under E1's fallback B it uses a pointer move and expects pause `pointer`. Panel: a click on the panel draft during another `typeAt` gives pause `wieldHasKeys` and at most 1 character in `panel.draft`. Esc then gives `panel.loop.end == "stopped"` with the panel open, and a second Esc closes it.
- `TaskLoopTests.eachPhaseShowsItsStatusLineAndInputFlags` (new row) — `paused(.wieldHasKeys)` shows "Paused because Wield's panel has keyboard focus and the next step types." with both flags false.
- `StepRiskTests.theFirstMatchingRuleDecidesEachStep` (new row) — after a `typeAt` that recorded `interrupted`, a click on button "Next" asks.

**Verification checkpoint:** Write the key case for the E1 option that slices 6 and 8 chose. `make test` passes. Tell the user the run takes the pointer and keyboard. `make verify-app` reports PASS.

**Atomic commit message:** `feat: stop typing between characters on an interrupt`

### Slice 10: Press named keys and scroll

**Goal:** Wield presses one of 13 named keys in the app that holds the keyboard, and scrolls at a point.

**Layers touched:**

- `WieldCore`: `ActionKey` with 13 keys, `Modifier`, and `keyCode`, plus `KeyChord`. `ActionStep.key(_:modifiers:)` and `.scroll(at:lines:)`. New error `.unknownKey(_:)`, which `escape` also throws. `StepRisk.verdict` gains `heldShortcuts`, and rules 2, 6, and 12. `instructions` lists the 13 keys, and the `image: .none` line adds `key`.
- App: `InputPoster.press(_:modifiers:)` reads the key windows once before key down, and `InputPoster.scroll(at:lines:)` moves the pointer to the point first. `ElementReader.keyboardTarget()` reads the `key` target. With no app it fails with `no-key-app`, and with Wield's pid it pauses with `wieldHasKeys` (decision 32). `HotKeyCenter.heldChords`, which the gate passes to `StepRisk` (decision 31). When slice 6's E2 check failed, a `key` step with no pointer step before it in the task is refused with a reason that says so (decision 14).
- Docs: `README.md` Rules (a key step goes to the app that holds the keyboard) and Limits (no Escape key). A `CHANGELOG.md` bullet.

**Tests:**

- `ActionReplyTests.coordinateStepsBecomeScreenPointsOrSayWhyNot` (new rows) — `key` and `scroll` parse only from the closed sets. Rows: each of the 13 key names parses, with and without modifiers. An unknown key, and `escape`, throw `.unknownKey`. An unknown modifier throws `.malformed`. A `key` with no picture throws `.noPicture`. A `scroll` `amount` of 1 and 25 parses. 0, 26, and a non-integer throw `.malformed`. `up` and `down` give the sign of `lines`. A scroll point outside the picture throws `.outsidePicture(step:)`.
- `StepRiskTests.theFirstMatchingRuleDecidesEachStep` (new column and rows) — a key step never presses a Wield shortcut, and a key that can send asks. Every earlier row gets an empty `heldShortcuts`. Rows: `space` with `control` and `option` is refused with `wield-hotkey` when that chord is held, and asks under rule 6 when it is not. `return`, `delete`, `forwardDelete`, `space`, and any key with `command`, `option`, or `control` ask. `tab`, the arrows, `pageUp`, `pageDown`, `home`, `end`, and `shift` with `tab` run. `scroll` runs. Flag rows: after a `type` that recorded done, a `key` `return` or a `scroll` leaves the flag set, so a click on button "Next" asks.
- `ActionKeyTests.eachKeyPostsItsMacOSKeyCode` (parameterized) — each step key posts the macOS virtual key code for that key, the code `KeyChord` compares. One row per key, with the expected code from the `kVK_` constants in Carbon's `Events.h`.

**Verification checkpoint:** `make test` passes. Tell the user the run takes the pointer and keyboard. `make verify-app` reports PASS for every scenario. The PR says why no verify check covers `key` or `scroll` steps or a Wield shortcut (decision 24, `AGENTS.md:145-146`).

**Atomic commit message:** `feat: press named keys and scroll at a point`

## Cross-slice concerns

### Test accounting

`**Tests:**` lists new tests, and new cases or rows in a test an earlier slice created. Existing tests whose subject a slice changes are updated in place and named under `**Layers touched:**`. A slice adds rows and cases. It changes no earlier row's expected result, except the `heldShortcuts` column in slice 10 (assumption 5).

### Shared types and the slice that defines each

| Contract | Defined in | Extended in |
|---|---|---|
| `ScreenPicture`, `PointContext.picture` and `pointedArea` | 1 | 2 (`.wholeDisplay`) |
| `ActionStep` cases | 1 (`click`) | 2 (`look`), 8 (`typeAt`), 10 (`key`, `scroll`) |
| `ActionPlan`, `ActionReply.plan`, `ActionReplyError` | 1 | 2, 4, 8, 10 |
| `ActionRun` phases, `StopReason`, `Halt` | 1 (`user`, `ask`) | 3 (`limit`), 5 (`approval`), 6 (`paused`, `pause`), 9 (`interrupted`) |
| `StepTarget`, `StepRisk.verdict` | 1 | 2 (rule 1), 8, 9, 10 (`heldShortcuts`) |
| `TaskLoop` | 1 (flag and count) | 2 (phases, rule B), 3 (status, flags), 5 (`approved`), 6 (pause, rule C, held input), 9 (`wieldHasKeys`) |
| `ElementReader.run` gate and report, `target(atTopLeft:)`, `focusTarget(in:)` | 1 | 4 (optional targets), 7 (fallback), 8 (focus wait), 9, 10 (`keyboardTarget()`) |
| `InputPoster` | 1 (`marker`, `click`) | 8 (`type`), 9 (per-character checks), 10 (`press`, `scroll`) |
| `InputWatcher`, `releaseKeyboard()` | 6 | none |
| `takeKeyboard()`, run Esc from `holdsEsc` | 3 | 6 (release at a pause) |
| Panel probe | 1 (`runs`, `buttons`) | 2 and 3 (`loop`), 5, 6 (`pause`, `wieldKeyWindow`) |
| `stub-script` | 1 (`replies`, `{cx}`, `{cy}`, `delay`, `status`) | 4 (`{point:X,Y}`, `pointedFrame`), 7 (`{control:<label>}`) |
| `fixture.json` | 1 (`button`, `send`) | 5, 7, 8 |

### Experiments

Each experiment runs in the first slice whose code it tests (assumption 3). The decision 9 tree print runs in slice 1 for the points that exist then, and in slices 5, 7, and 8 for the fixture elements they add. E3 runs in slice 1. E1 runs in slice 6 for Wield's own click and in slices 8 and 9 for typing. E2 runs in slice 6, and its fallback lands in slice 10. E4 runs in slice 8.

### Safety order

`StepRisk` decides every step from slice 1, so no commit runs a consequential step without an ask. Approve and its target binding land together in slice 5. The Wield-window pause lands in slice 6. The key-window check lands in slice 9, before slice 10 posts key steps. Before slice 6, a model click at a point under the panel can land on the panel. No step runs while a run waits, so it cannot click Approve.

### One pull request

Assumption — chosen without user review. Posting input in other apps is visible outside Wield, so a separate PR for it was weighed as a two-way door. All ten slices go in one draft PR, as `1-task.md` asks. Rejected: a separate PR for `InputPoster`, which adds review cost and a second land time, and every slice depends on slice 1. Trade-off: one large review.

### Criteria and the slices that prove them

| `3-prd.md` criterion | Slices |
|---|---|
| 1 Loop | 1, 2 |
| 2 Step limit | 3 |
| 3 Step kinds | 1, 4, 8, 10, and the hand runs in Chrome and Safari in 1, 7, and 8 |
| 4 Accessibility first, 5 fallback | 7 |
| 6 Consequential pause | 1, 5 |
| 7 Approval, 8 untrusted screen content | 5 |
| 9 Unsure step | 1, 8 |
| 10 Interrupt by input | 6, 9 |
| 11 Own input | 6, 8, 9 |
| 12 Esc | 1, 3, 5, 6, 9 |
| 13 Live panel | 1, 3 |
| 14 Failure | 2, 5, 8 |
| 15 Permissions | 1, 2 |
| 16 Panel focus | `run.in_front` in every scenario from 1, and 6 |
| 17 Docs and tests | every slice, and the draft PR after slice 10 |

### Docs

Each slice edits the doc lines that its own behavior makes true or false, so no commit holds a doc that contradicts the code (assumption 10). Decision 25 gives the final text. `AGENTS.md:164` reaches decision 25's two rules in slice 6. The draft PR's hand-run test plan uses `Tests/EndToEnd/act.html` with `make verify-up` and `scripts/verify/wieldctl` after slice 10.

### Desktop use

`make verify-app` and `make e2e` take the pointer and keyboard and run under the desktop lock. Tell the user before each run.

### Assumptions

Each item is `Assumption — chosen without user review`.

1. Slice 1 runs one reply's batch with no look again, and the loop is slice 2. Rejected: the loop in slice 1, which needs a fourth new test. Trade-off: slice 1 alone cannot finish a task of several steps.
2. `StepRisk` lands in slice 1, and Approve lands in slice 5. In slices 1 to 4 an ask ends only in Stop or Esc. Rejected: a slice 1 with no `StepRisk`, where a consequential step runs with no ask. Rejected: Approve before its target binding. Trade-off: in slices 1 to 4 no consequential step runs, also one the user asked for.
3. Each experiment runs in the first slice whose code it tests. The design's binding clause holds: no later slice depends on an answer not yet taken. Rejected: all experiments in slice 1, which pulls the watcher, `releaseKeyboard()`, and the keyboard focus read into slice 1. Trade-off: E1's fallback B, when needed, can change the watcher two slices after it landed.
4. Decision 8's set and reset lists are rows of `StepRiskTests`, run through a real `TaskLoop`. Rejected: a separate `TaskLoopTests` test, which puts slice 1 over three tests. Trade-off: a flag bug shows as a wrong verdict, not a wrong flag.
5. Slice 10 adds `heldShortcuts` to `StepRisk.verdict` and an empty set to every earlier row of slice 1's test. Rejected: `ActionKey`, `KeyChord`, and `heldChords` in slice 1 with no reader until slice 10. Trade-off: slice 10 edits one call in a slice 1 test, and no earlier row's verdict changes.
6. `TaskLoop.watchesInput` lands in slice 3 with the status and flags test. Its first reader is the watcher in slice 6. Rejected: a new column in slice 6, which edits every row, or a fourth test in slice 6. Trade-off: one computed property has only a test reader for three slices.
7. Some cases move between the design's scenarios to keep three tests per slice. Stop on Send and Esc during the target read go to `act_click_loop` in slice 1. Slice 1's Send case points at Send with an element pick, because regions act from slice 4. The 20-character `typeAt` goes to `act_approval` in slice 8. Rejected: a fourth test in those slices. Trade-off: two scenarios hold cases their names do not describe.
8. `act_interrupt` gains case f for decision 15, which the design names no case for. Rejected: no automated check of a rule that keeps Wield's input off its own windows. Trade-off: case f writes `script.json` after the panel opens, to read its frame.
9. `send()` sets `loop` to nil when it starts the request from a user message (`design-review-8.md` second comment). Rejected: keep the ended loop until that reply ends. Trade-off: none, because decision 19's predicate values match either way.
10. Docs change in the slice that changes the behavior they describe. Rejected: one docs slice at the end, which leaves `AGENTS.md:164` false for nine commits. Trade-off: `README.md`, `AGENTS.md`, and `CHANGELOG.md` change in most slices.
11. Per-character checks and the `interrupted` state land in slice 9. A `typeAt` in slice 8 types its whole text once it starts. Rejected: those checks in slice 8, which puts slice 8 over three tests. Trade-off: in slice 8 a Stop during a long `typeAt` takes effect after up to 12 s.
12. Slice 3 joins the status line, Esc in every live phase, and the step limit. Rejected: a slice for the limit alone, with no test for the status line until later. Trade-off: slice 3 holds three behaviors.
13. Esc in slice 2 works through the per-chunk hotkey and the key panel only. Rejected: the `holdsEsc` hotkey in slice 2, which puts slice 2 over three tests. Trade-off: in slice 2, Esc while Wield looks or thinks does nothing when another app holds the keyboard. The Stop button still works.
14. Slice 2 adds `StepRisk` rule 1, which runs a `look`, and its row joins `StepRiskTests` in slice 8. `act_approval`'s cover case runs a `look` step from slice 5. Rejected: `StepRiskTests` as a fourth test in slice 2. Trade-off: in slices 2 to 4 no test fails when a `look` asks.

## Out of structure

The design's out-of-scope work, which no slice builds:

- An always-listening voice session, a streaming or realtime connection, and on-screen drawing overlays.
- A faster loop, a user setting for the step limit, and a user setting for which steps are consequential.
- Letter and digit keys, shortcuts such as ⌘L, drag, double-click, and right-click.
- The Escape key, and any key that is a Wield shortcut.
- A keyboard fallback for a failed `type`.
- Acting on a display other than the one that holds the pointed area.
- Scanning the pointed element's text and controls again on each look.
- A fresh look before a user's follow-up message.
- Coordinate steps from Ask Without Pointing.
- A new message to a paused run that changes the task.
- Asking again, or pausing, when a target changed after Approve.
- A request timeout for connections.
- Word lists in languages other than English.
- Turning a coordinate click on a listed control into an Accessibility press.
- An automated Chrome or Safari case in `make e2e`. `fixture.html` stays unchanged.
- Typing into password fields.
- Known kinds for Dock, menu bar, and menu items.
- Changes to how point mode finds a window. `hit(at:)` keeps layers 0 to 19 and its 100 ms cache.
- Trace events for the loop (decision 26).

Omitted tests: none. Every acceptance test above traces to a `1-task.md` acceptance signal or to its description.

Checks with no automated case, as the design records them:

- The `covered` failure of the pointer fallback. Decision 10 names no fixture for it.
- `key` and `scroll` steps, and a key that is a Wield shortcut. The fixture shows no state for them (decision 24).
- A permission turned off. A script cannot change macOS privacy grants (decision 24).
- The two user moves to the panel in `## Risks`. `InputSynthesizer.click` jumps the pointer onto the panel.

Doc and code conflicts:

- `Sources/Wield/Trace.swift:3-4` says the trace holds every thing a user would see or send. The code writes only `launched`, `context`, and `hover`. No slice changes the comment.
- `README.md:103-104` says `WieldCore` holds connections, prompt building, and panel placement. The code holds more files there. Slice 1 rewrites the line.
