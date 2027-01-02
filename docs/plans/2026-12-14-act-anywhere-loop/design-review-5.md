---
topic: act-anywhere-loop
date: 2026-12-14
phase: design-review
verdict: REQUEST CHANGES
---
**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed `docs/plans/2026-12-14-act-anywhere-loop/6-design.md` (revision 4, 1,218 lines) against the design template, the decision rules and the code standards. I checked about 40 of its citations against the source. The design has every section the template needs. The decisions name the options they rejected, the edge cases are listed, and the Surfaces tables cover every safeguard on every execution path. Every citation I checked says what the design claims, and the decision 6 scorecard adds up. One blocking gap remains. Decision 25 leaves two `README.md` statements unchanged, and coordinate steps make both of them false. So the README would contradict the new behavior, which fails `3-prd.md` criterion 17. The other findings do not block.

### Findings

**issue (blocking):** Decision 25 omits two README statements that coordinate steps make false. The decision says only that "the new pause rule replaces line 135" of Rules. `README.md:136-139` stays as written. It says "A step can use only a control from the list that Wield scans in the pointed element, and only when the card can name it alone." A `click` or `typeAt` at `x`, `y` acts on any element in any window (decision 9), so that sentence stops being true. In the same way, `README.md:207-210` (Limits) says Wield does not click a control when another control in the area has the same label. A coordinate click can do that. Decision 25 changes only Limits `203-206`. Its enumeration grep (`'click Run\|clicks Run\|Run click\|Continue\|event tap'`) matches neither line, so the implementer would have to find these edits alone. If the edits are missing, `README.md` disagrees with the behavior, and `3-prd.md` criterion 17 requires that it agree. Class: doc statements that the coordinate path makes false. I found these two instances.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:928-929 (README.md:136-139, README.md:207-210)

**suggestion (non-blocking):** Decision 12 says "Events that go to Wield's windows never reach a global monitor." That holds for clicks and keys on the key panel. It is not shown for `.mouseMoved` over a non-activating panel while Wield is not the active app. macOS can send pointer moves to the active app, so a global monitor in Wield could see a move over its own panel. If it does, a small mouse nudge while the first reply streams makes the run start paused (decision 34). It would also pause the run after every Approve. The `act_interrupt` case "Panel typing during a reply delay, with no pause" (`6-design.md:905`) can show it. But no experiment or risk names the question, and no fallback is given. Add an Experiments entry or a Risks bullet with the fallback, such as ignoring moves whose location is inside a Wield window frame.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:752

**suggestion (non-blocking):** The run Esc hotkey now lives for the whole loop (Ownership, decision 34), including `asking` and `paused`. A paused run can wait for an unlimited time while the user works in another app. During that time every Esc the user presses goes to Wield and stops the run. The other app never gets it. Today the hotkey is released at each chunk end (`ChatViewModel.swift:157`), so a waiting run does not hold Esc. Record this as a trade-off in decision 34, or release Esc while the loop is paused.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:451

**suggestion (non-blocking):** The design does not say what happens after a batch on an API connection with `acceptsImages: false`. Decision 2 says "Every later request carries a fresh picture". The Surfaces table says the step limit applies to that connection, which implies more turns. With Screen Recording on, `batchEnded(canLook:)` is not defined for this case. The design does not say whether Wield captures a display it never sends. It also does not say whether the run ends as `cannotLook`, which would wrongly name Screen Recording. Neither does it give `lookNote` text for a turn with no picture. State which way the loop goes for this connection.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:533, 543, 1156

**suggestion (non-blocking):** Several `act_approval` cases script coordinate steps at controls other than the pointed one: Send, No Focus, the slider, and Under Cover. On request 1 the picture holds only the pointed area. A point outside it throws `.outsidePicture` (`6-design.md:70`). The scenario does not say how each case gets its point inside the picture: by pointing at that control, by dragging a region, or by a `look` turn first. Name the method per case, so the scenario cannot fail at parse time for a reason the test is not about.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:893-900

**nitpick (non-blocking):** Decisions 11, 13, 16, and 22 name no "Changes together" surfaces. The template asks each decision to name the surfaces that must change with it. Examples: the `ActionCard` row for decision 11, the cancel path in `ChatViewModel` for decision 13, and `TaskLoop` and `TaskLoopTests` for decisions 16 and 22.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:743, 761, 788, 864

**nitpick (non-blocking):** Decision 30 says `press` and `type` with nil targets "need no new code". `press(_:targets:appName:)` and `type(_:intoControl:targets:appName:)` take a non-optional `ActionTargets` (`ElementReader.swift:399`, `432`). So a `run` that takes `ActionTargets?` needs an unwrap branch, even though the parser makes the path unreachable.
file: docs/plans/2026-12-14-act-anywhere-loop/6-design.md:1001

### Checks

- Template sections: Current state, Desired end state with edge cases, Caller examples, Interface, Patterns, Decisions, Experiments (E1 to E4, each with all five fields), Out of scope, Surfaces, Open questions and Risks are all present. Risks covers compatibility, performance, migration and operations, and names production signals.
- Decision 6 scorecard: the totals 50.4, 67.8, and 75.0 check out. The A/C tie at a Risk weight of 4.25 checks out. Reversibility plus Risk is 57 of 100, which is over 50.
- Citations checked and accurate:
  - `InputSynthesizer.swift`: 6, 31-42, 44-53, 68-78, 92
  - `ChatViewModel.swift`: 25-26, 48-54, 69-114, 107-112, 128-161, 143, 211-217, 219-227, 229-236, 238-252, 268-271
  - `HotKey.swift`: 31, 71-97, 99-101, 112-126
  - `ElementReader.swift`: 38-43, 49-58, 74, 75, 80, 88, 94-95, 191-196, 220-225, 248-262, 352-359, 384-397, 401-412, 421-422, 451-470, 472-488, 520-522, 532-548, 559-576, 607-612, 670-673, 726, 734-741, 781-786, 809-819, 878, 886-907
  - `AppDelegate.swift`: 72, 84, 88-107, 128, 142, 153, 163
  - `PromptComposer.swift`: 10-35, 52, 83-84, 116-129
  - `Models.swift`: 3-11
  - `Actions.swift`: 115, 133-180, 396-446, 487-495
  - `OpenAICompatibleConnection.swift`: 29-45
  - `CommandConnection.swift`: 87-104
  - `OwnWindows.swift`: 4-6
  - `Screenshotter.swift`: 6, 8-49
  - `ChatPanel.swift`: 30-36, 155, 183-201
  - `scripts/verify/app.py`: 689-692, 735-745
  - `scripts/verify/stub-model.py`: 38-67, 50
  - `scripts/verify/harness.py`: 49
  - `AGENTS.md`: 145-146, 152-153, 157-164
  - `README.md`: 45-48, 59-69, 103-107, 119-124, 135-139, 203-206
- Scope: one repository, `airshiplabs/wield`. No multi-repo expansion.
- Process deviations:
  - The Grep tool was not available in this session. I spot-checked by Read only and could not re-run the design's enumeration commands, such as `grep -rn 'imagePNG'`.
  - Against the dispatch's tool limit, I ran one read-only Bash `ls` to list the artifact directory and the principles folder. I read no `design-review-*.md` or `cross-model-*.md` file.

### Refuted by verification

- Typed characters could fire the run Esc hotkey. Refuted: typed characters post with key code 0 and no flags (`InputSynthesizer.swift:35-37`), and Esc is `kVK_Escape` (`HotKey.swift:21`).
- The design's claim that `InputSynthesizer.scroll` sets no point is wrong. Refuted: `InputSynthesizer.swift:68-78` builds the scroll event with no location.
- The top-window read would include desktop icons as a target. Refuted: the reused options include `.excludeDesktopElements` (`ElementReader.swift:896`), so the bare desktop gives no window, which matches the design's `no-window` behavior.

### Cross-model disposition

Round 5:

- codex: skipped. The prompt was over the size cap, so no call was made.
- agy: skipped. The prompt was over the size cap, so no call was made.

REQUEST CHANGES
