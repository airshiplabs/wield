---
topic: act-anywhere-loop
date: 2026-12-14
phase: security-review
verdict: PASS
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..50431e5eb89e251710d779d376e557492ed734e0

## Depth

depth=deep
base_depth=deep
lines=11362
files=46
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

None.

### Major

None.

### Minor and below

- [security-reviewer] #### [MEDIUM] Typing into a native field of the pointed app never asks, but collaborative native apps send each edit to other people - **File:** `Sources/WieldCore/StepRisk.swift:290` - **Category:** Data exfiltration through prompt injection (a send step with no ask) - **Description:** `placeAsk` returns nil for every target outside a web area (`StepRisk.swift:290`). `otherAppTextAsk` asks only when the target is another app (`StepRisk.swift:279-282`). As a result, a `type`, `typeAt`, or `replace` into a native field of the app the user pointed at runs with no ask, unless the text holds a line break or a control character. Rule 5a gives this reason for the web field ask: "text Wield enters can leave the Mac with no button click". That reason also holds for native apps that sync each edit to other people, such as a shared Apple Notes note, a Pages or Numbers document under collaboration, or a Freeform board. - **Attack path:** An attacker shares a note that holds an instruction to Wield. The user points at the note and asks about it. The model types text from the screenshot into the note. The screenshot holds every Notes window (owner decision B), and the Notes sidebar shows the first lines of the user's other notes. Notes syncs the typed text to the attacker with no Send click and no ask. - **Rule broken:** Screen text started this send. `1-task.md:12` says that must never happen without the pause. - **Confidence:** moderate. The code path is certain. Two points come from platform knowledge, not from a tree print in this range: Notes exposes its editor as a native `AXTextArea` with no `AXWebArea`, and it syncs shared edits within seconds. - **Recommendation:** Give native text fields the web field ask. Ask before the first text into each field in a task, and let Approve on that ask cover that field (`fieldAsk`, `StepRisk.swift:302`). Add `StepRiskTests` rows for `type` and `typeAt` into a native field that has no approval. If the owner accepts this risk, state it in `README.md` Limits.
- [security-reviewer] #### [MEDIUM] Three gaps in the label check let a click on a send, delete, or buy control run with no ask - **File:** `Sources/WieldCore/StepRisk.swift:157` - **Category:** Gaps in the consequential-step list (one class, three instances) - **Description:** On a native control, or on a web page the user approved, the label check is the only guard. Each gap below lets a model steered by screen text click a consequential control with no ask. 1. **Re- and un- forms do not match.** `Entry.matches` matches a label word only when the word starts with a list word (`StepRisk.swift:157`). These labels give no ask: "Resend", "Repost", "Reshare", "Republish", "Resubmit", "Reorder", "Reinstall", "Unsend". Example: a "Repost" button on an approved social page publishes a post with no ask. 2. **A label with no letters runs.** An empty label asks "Wield cannot tell what this does." (`StepRisk.swift:408-410`). A label made only of symbols, such as "×", "➤", "✓", or "🗑", passes both the word check and the non-English letter check, and the step runs (`StepRisk.swift:412-423`). This conflicts with the `1-task.md:49` assumption: when Wield cannot tell whether a step is consequential, it pauses. 3. **Only the first label source is judged.** `controlLabel` keeps only the first non-empty value of value, title, and description (`Sources/Wield/Capture/ElementReader.swift:1193-1199`). A control titled "➤" whose description is "Send" is judged as "➤". The word that names the effect is never checked. - **Already documented:** `README.md:317-321` and `:335-339` cover English-only labels and steering on an approved page. They do not cover these three gaps. - **Confidence:** high for the code behavior at the lines cited. Moderate for how often real controls carry these labels. - **Recommendation:** 1. Also match a list word that follows an "re" or "un" prefix. 2. Ask when a label holds no letter, as for an empty label. 3. Check every label source against the list: value, title, description, and first child text. 4. Add `StepRiskTests` rows for "Repost", "Unsend", "×", and a control with title "➤" and description "Send".
- [security-reviewer] #### [LOW] An approved click on any button clears the typed-then-button flag, so the real submit button then runs with no ask - **File:** `Sources/WieldCore/TaskLoop.swift:105` - **Category:** Bypass of the form-submit ask - **Description:** `stepTaken` sets `typedSinceButton` to false after any finished click or press on a `.button` (`TaskLoop.swift:105`). After typing, the first button click asks (`StepRisk.swift:420-421`). When the user approves that click, the flag clears. The next click on the form's real submit button then runs with no ask, if its label holds no list word: "Continue", "Save", "Next", "Done", "Apply". Screen text can steer the model to type, click a harmless button (which asks once), and then click the submit button. The user approved one button click, not the second. - **Confidence:** high for the code path. The impact is low because the attack needs one approval from the user. - **Recommendation:** Keep the flag set until the task ends, or until the typed field's window or page changes. Then every button or link click after typing asks. Add a `TaskLoopTests` row: after `typeAt`, an approved click on button "Bold", then a click on button "Continue" still asks.
- [security-reviewer] #### [LOW] Window title and document address go into the system prompt outside the untrusted tags - **File:** `Sources/WieldCore/PromptComposer.swift:117-121` - **Category:** Prompt injection through untrusted screen text - **Description:** `describe` writes `Window: <title>` and `Document: <url>` as plain system prompt lines. It does not escape them, and they are outside `<pointed_content>`. A web page sets its own title. A file name sets a document window's title and can hold a line break. The instructions call only tagged text and the screenshot untrusted (`PromptComposer.swift:11-14`). - **Why the range owns it:** These lines were the same at the merge base, but there they could only shape an answer. In this range, a reply's steps run with no Run click. The title can now steer every step that needs no ask: native clicks with no list word, scrolls, and native typing. - **Limit:** `StepRisk` still decides every ask. - **Confidence:** high for where the lines go. The attacker gains only steps that need no ask. - **Recommendation:** Put the window title and document address inside an untrusted tag. Pass them through `escaped(_:)`. Name that tag in `instructions` beside `<pointed_content>`.

## Reports

### security-reviewer

## Security Review

### Findings

#### [MEDIUM] Typing into a native field of the pointed app never asks, but collaborative native apps send each edit to other people
- **File:** `Sources/WieldCore/StepRisk.swift:290`
- **Category:** Data exfiltration through prompt injection (a send step with no ask)
- **Description:** `placeAsk` returns nil for every target outside a web area (`StepRisk.swift:290`). `otherAppTextAsk` asks only when the target is another app (`StepRisk.swift:279-282`). As a result, a `type`, `typeAt`, or `replace` into a native field of the app the user pointed at runs with no ask, unless the text holds a line break or a control character. Rule 5a gives this reason for the web field ask: "text Wield enters can leave the Mac with no button click". That reason also holds for native apps that sync each edit to other people, such as a shared Apple Notes note, a Pages or Numbers document under collaboration, or a Freeform board.
  - **Attack path:** An attacker shares a note that holds an instruction to Wield. The user points at the note and asks about it. The model types text from the screenshot into the note. The screenshot holds every Notes window (owner decision B), and the Notes sidebar shows the first lines of the user's other notes. Notes syncs the typed text to the attacker with no Send click and no ask.
  - **Rule broken:** Screen text started this send. `1-task.md:12` says that must never happen without the pause.
  - **Confidence:** moderate. The code path is certain. Two points come from platform knowledge, not from a tree print in this range: Notes exposes its editor as a native `AXTextArea` with no `AXWebArea`, and it syncs shared edits within seconds.
- **Recommendation:** Give native text fields the web field ask. Ask before the first text into each field in a task, and let Approve on that ask cover that field (`fieldAsk`, `StepRisk.swift:302`). Add `StepRiskTests` rows for `type` and `typeAt` into a native field that has no approval. If the owner accepts this risk, state it in `README.md` Limits.

#### [MEDIUM] Three gaps in the label check let a click on a send, delete, or buy control run with no ask
- **File:** `Sources/WieldCore/StepRisk.swift:157`
- **Category:** Gaps in the consequential-step list (one class, three instances)
- **Description:** On a native control, or on a web page the user approved, the label check is the only guard. Each gap below lets a model steered by screen text click a consequential control with no ask.
  1. **Re- and un- forms do not match.** `Entry.matches` matches a label word only when the word starts with a list word (`StepRisk.swift:157`). These labels give no ask: "Resend", "Repost", "Reshare", "Republish", "Resubmit", "Reorder", "Reinstall", "Unsend". Example: a "Repost" button on an approved social page publishes a post with no ask.
  2. **A label with no letters runs.** An empty label asks "Wield cannot tell what this does." (`StepRisk.swift:408-410`). A label made only of symbols, such as "×", "➤", "✓", or "🗑", passes both the word check and the non-English letter check, and the step runs (`StepRisk.swift:412-423`). This conflicts with the `1-task.md:49` assumption: when Wield cannot tell whether a step is consequential, it pauses.
  3. **Only the first label source is judged.** `controlLabel` keeps only the first non-empty value of value, title, and description (`Sources/Wield/Capture/ElementReader.swift:1193-1199`). A control titled "➤" whose description is "Send" is judged as "➤". The word that names the effect is never checked.
  - **Already documented:** `README.md:317-321` and `:335-339` cover English-only labels and steering on an approved page. They do not cover these three gaps.
  - **Confidence:** high for the code behavior at the lines cited. Moderate for how often real controls carry these labels.
- **Recommendation:**
  1. Also match a list word that follows an "re" or "un" prefix.
  2. Ask when a label holds no letter, as for an empty label.
  3. Check every label source against the list: value, title, description, and first child text.
  4. Add `StepRiskTests` rows for "Repost", "Unsend", "×", and a control with title "➤" and description "Send".

#### [LOW] An approved click on any button clears the typed-then-button flag, so the real submit button then runs with no ask
- **File:** `Sources/WieldCore/TaskLoop.swift:105`
- **Category:** Bypass of the form-submit ask
- **Description:** `stepTaken` sets `typedSinceButton` to false after any finished click or press on a `.button` (`TaskLoop.swift:105`). After typing, the first button click asks (`StepRisk.swift:420-421`). When the user approves that click, the flag clears. The next click on the form's real submit button then runs with no ask, if its label holds no list word: "Continue", "Save", "Next", "Done", "Apply". Screen text can steer the model to type, click a harmless button (which asks once), and then click the submit button. The user approved one button click, not the second.
  - **Confidence:** high for the code path. The impact is low because the attack needs one approval from the user.
- **Recommendation:** Keep the flag set until the task ends, or until the typed field's window or page changes. Then every button or link click after typing asks. Add a `TaskLoopTests` row: after `typeAt`, an approved click on button "Bold", then a click on button "Continue" still asks.

#### [LOW] Window title and document address go into the system prompt outside the untrusted tags
- **File:** `Sources/WieldCore/PromptComposer.swift:117-121`
- **Category:** Prompt injection through untrusted screen text
- **Description:** `describe` writes `Window: <title>` and `Document: <url>` as plain system prompt lines. It does not escape them, and they are outside `<pointed_content>`. A web page sets its own title. A file name sets a document window's title and can hold a line break. The instructions call only tagged text and the screenshot untrusted (`PromptComposer.swift:11-14`).
  - **Why the range owns it:** These lines were the same at the merge base, but there they could only shape an answer. In this range, a reply's steps run with no Run click. The title can now steer every step that needs no ask: native clicks with no list word, scrolls, and native typing.
  - **Limit:** `StepRisk` still decides every ask.
  - **Confidence:** high for where the lines go. The attacker gains only steps that need no ask.
- **Recommendation:** Put the window title and document address inside an untrusted tag. Pass them through `escaped(_:)`. Name that tag in `instructions` beside `<pointed_content>`.

### Refuted by verification

Not run: no CRITICAL or HIGH findings.

### Summary

| Severity | Count |
|----------|-------|
| CRITICAL | 0     |
| HIGH     | 0     |
| MEDIUM   | 2     |
| LOW      | 2     |

Coverage: read 28 of 46 changed files; not read: Sources/Wield/Panel/ChatView.swift (searched for button shortcuts only), Sources/Wield/PointMode/OverlayWindow.swift (point-mode probe hooks), Sources/WieldE2E/main.swift (end-to-end driver), Sources/WieldFixture/main.swift (fixture app), Tests/EndToEnd/act.html (fixture page), Tests/EndToEnd/fixture.html (fixture page), Tests/WieldCoreTests/ActionTests.swift (tests), Tests/WieldCoreTests/CommandConnectionTests.swift (tests), Tests/WieldCoreTests/FieldSnapshotTests.swift (tests), Tests/WieldCoreTests/OpenAIConnectionTests.swift (tests), Tests/WieldCoreTests/PromptAndTextTests.swift (tests), Tests/WieldCoreTests/RereadTests.swift (tests), Tests/WieldCoreTests/StepRiskTests.swift (tests), Tests/WieldCoreTests/TargetPlaceTests.swift (tests), Tests/WieldCoreTests/TaskLoopTests.swift (tests), scripts/verify/app.py (verifier scenarios), CHANGELOG.md (changelog), .claude/skills/driving-the-app/SKILL.md (skill doc); outside the range: none.

**Verdict:** PASS
