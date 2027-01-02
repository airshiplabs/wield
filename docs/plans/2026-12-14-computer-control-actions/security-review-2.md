---
topic: computer-control-actions
date: 2026-12-14
phase: security-review
verdict: PASS
---

## Scope

home: 64d4363227e17e1c6472b19a97530bb2989d8842..374f428725ffab78994f0e3e65bad871d7c1ad66

## Depth

depth=deep
base_depth=deep
lines=2541
files=18
areas=6
risk=sensitive-path

## Tier sort

### Blocking

None.

### Major

None.

### Minor and below

- [security-reviewer] #### [MEDIUM] Cmd-Return runs a proposal while the user types in the input field (prior finding, still present) - **File:** `Sources/Wield/Panel/ChatView.swift:253` (also `:264` for Continue) - **Category:** Approval bypass through user confusion - **Description:** This is security-review-1's finding, unchanged after the rebase. The Run and Continue buttons carry `.keyboardShortcut(.return, modifiers: .command)`. AppKit handles a window key equivalent before the focused input `TextField` sees the key. After a reply, `focusRequests` (`ChatView.swift:26`) moves focus back to the draft field. Suppose a user types "no, don't do that" and presses Cmd-Return, which is the send key in many chat apps. Wield then runs the proposed steps and does not send the draft. `send()` dismisses open proposals (`ChatViewModel.swift:80`), but this key path never calls `send()`. The card is the only gate between a prompt-injected proposal and the action. This path conflicts with "Wield never acts on another app until the user clicks Run" (`AGENTS.md:140`). - **Recommendation:** Block the shortcut while the input field has focus or `model.draft` is not empty. Another option is to remove the shortcut from Run and Continue.
- [security-reviewer] #### [LOW] Screen text reaches the model outside the untrusted-data tags (prior finding, still present, one more instance) - **File:** `Sources/WieldCore/PromptComposer.swift:54-58` (rule text: `:13-18`; escape: `:110-113`; new instance: `Sources/Wield/Capture/ElementReader.swift:479` through `Sources/WieldCore/Actions.swift:477`) - **Category:** Prompt injection (defense in depth) - **Description:** Three gaps remain. - The `Window:` and `Document:` lines come from the page `<title>` and URL. They sit outside `<pointed_content>` and do not go through `escaped()`. - `escaped()` matches tags case-sensitively, so `</Pointed_Content>` passes through unchanged. - New instance of the same class: when a control step fails, the reason includes the scanned label through `cardName` (for example, "The button "<label>" in <app> changed after you approved the step"). `historyNote` (`Actions.swift:477`) adds that reason to the assistant message in every later request (`ChatViewModel.swift:231-236`). An app-controlled label of up to 48 characters therefore reaches the model as the model's own earlier text, outside every untrusted tag. The Run card still gates every action, so this stays LOW. - **Recommendation:** 1. Pass `windowTitle`, `documentURL`, and the label text in step reasons through `escaped()`. 2. Add these values to the untrusted list in `instructions`. 3. Make the tag escape case-insensitive.
- [security-reviewer] #### [LOW] The card does not show invisible or look-alike characters (prior finding, still present) - **File:** `Sources/Wield/Panel/ChatView.swift:286` (untrimmed `type` text: `Sources/WieldCore/Actions.swift:164`; label uniqueness: `Sources/WieldCore/Actions.swift:75`) - **Category:** Approval UI fidelity - **Description:** `Text(verbatim:)` draws zero-width characters, Unicode tag characters, and bidi overrides as nothing. `type` text keeps its leading and trailing whitespace and newlines. As a result, a step can write text that differs from what the user reads on the card. `canTarget` compares raw label strings, so "Send" and "Send\u{200B}" count as unique. The card shows both as `the button "Send"`. - **Recommendation:** Show or refuse Unicode format characters (category Cf) and tag characters in step text. Normalize labels the same way before the `canTarget` check. Show or trim trailing whitespace in `type` text.

## Reports

### security-reviewer

## Security Review

### Findings

#### [MEDIUM] Cmd-Return runs a proposal while the user types in the input field (prior finding, still present)
- **File:** `Sources/Wield/Panel/ChatView.swift:253` (also `:264` for Continue)
- **Category:** Approval bypass through user confusion
- **Description:** This is security-review-1's finding, unchanged after the rebase. The Run and Continue buttons carry `.keyboardShortcut(.return, modifiers: .command)`. AppKit handles a window key equivalent before the focused input `TextField` sees the key. After a reply, `focusRequests` (`ChatView.swift:26`) moves focus back to the draft field. Suppose a user types "no, don't do that" and presses Cmd-Return, which is the send key in many chat apps. Wield then runs the proposed steps and does not send the draft. `send()` dismisses open proposals (`ChatViewModel.swift:80`), but this key path never calls `send()`. The card is the only gate between a prompt-injected proposal and the action. This path conflicts with "Wield never acts on another app until the user clicks Run" (`AGENTS.md:140`).
- **Recommendation:** Block the shortcut while the input field has focus or `model.draft` is not empty. Another option is to remove the shortcut from Run and Continue.

#### [LOW] Screen text reaches the model outside the untrusted-data tags (prior finding, still present, one more instance)
- **File:** `Sources/WieldCore/PromptComposer.swift:54-58` (rule text: `:13-18`; escape: `:110-113`; new instance: `Sources/Wield/Capture/ElementReader.swift:479` through `Sources/WieldCore/Actions.swift:477`)
- **Category:** Prompt injection (defense in depth)
- **Description:** Three gaps remain.
  - The `Window:` and `Document:` lines come from the page `<title>` and URL. They sit outside `<pointed_content>` and do not go through `escaped()`.
  - `escaped()` matches tags case-sensitively, so `</Pointed_Content>` passes through unchanged.
  - New instance of the same class: when a control step fails, the reason includes the scanned label through `cardName` (for example, "The button "<label>" in <app> changed after you approved the step"). `historyNote` (`Actions.swift:477`) adds that reason to the assistant message in every later request (`ChatViewModel.swift:231-236`). An app-controlled label of up to 48 characters therefore reaches the model as the model's own earlier text, outside every untrusted tag.
  
  The Run card still gates every action, so this stays LOW.
- **Recommendation:**
  1. Pass `windowTitle`, `documentURL`, and the label text in step reasons through `escaped()`.
  2. Add these values to the untrusted list in `instructions`.
  3. Make the tag escape case-insensitive.

#### [LOW] The card does not show invisible or look-alike characters (prior finding, still present)
- **File:** `Sources/Wield/Panel/ChatView.swift:286` (untrimmed `type` text: `Sources/WieldCore/Actions.swift:164`; label uniqueness: `Sources/WieldCore/Actions.swift:75`)
- **Category:** Approval UI fidelity
- **Description:** `Text(verbatim:)` draws zero-width characters, Unicode tag characters, and bidi overrides as nothing. `type` text keeps its leading and trailing whitespace and newlines. As a result, a step can write text that differs from what the user reads on the card. `canTarget` compares raw label strings, so "Send" and "Send\u{200B}" count as unique. The card shows both as `the button "Send"`.
- **Recommendation:** Show or refuse Unicode format characters (category Cf) and tag characters in step text. Normalize labels the same way before the `canTarget` check. Show or trim trailing whitespace in `type` text.

### Refuted by verification

Not run: no CRITICAL or HIGH findings.

### Checks done with no finding

- **Rebase and test hooks:**
  - `ControlServer`, `InputSynthesizer`, `Probe`, `ScreenSnapshot`, `startControlServer`, the `ChatPanelController.probe` extension, and the isolated `Profile.defaults` suite are all inside `#if WIELD_TEST_HOOKS`.
  - Only `scripts/verify/build.sh` sets that flag. `release.yml:23` calls `scripts/bundle.sh` without it, and the bundle copies only the `Wield` binary. `WieldE2E` and `WieldFixture` never ship.
  - The control server has no command that reaches `runActions`. The only caller of `runActions` is the card's `onRun` (`ChatView.swift:100`).
  - The probe does not expose `actionRuns`, step text, or control labels.
- **Trace:** `Trace` ships in the release build and turns on only when the `TraceFile` default is set. The branch adds no `Trace.write` call. The `context` event (`AppDelegate.swift:122`) comes from main and already wrote `context.text`. For an editable field, that text is now the edit range instead of `readableText`. It holds the same kind of data. Control labels, step text, and scope do not reach the trace.
- **Range-diff against round 1:** Only conflict resolutions changed. They are the snippet constants, `firstChildText` re-added beside main's new `ownText`, and `dumpIfAsked` moved to `Profile.defaults`. The run, press, type, and replace logic is the same as the code reviewed in round 1.
- **Commit 374f428:** It touches only the fixture HTML and `WieldE2E`, which are test-only.
- **Main's new code paths:** `containerOfWrappedText` returns a target with `pointedIndex` nil, so `findEdit` falls back to the selection or whole-value range. `paragraphTarget` still passes the offset from the pointed element itself.
- **Re-checked round-1 guards:**
  - Every `AXSecureTextField` exclusion is still in place.
  - The stale-text and changed-while-working guards hold.
  - Text written by `typeAtFocus` must land in the pointed window.
  - A press after `type(nil)` still needs a second approval.
  - A cancel is checked before each step and after the focus wait.
  - Log lines are public for counts and check names only.
- **Build and tests:** `swift build --product Wield` succeeds without hooks. `swift test` passes 79 tests in 17 suites.

### Summary

| Severity | Count |
|----------|-------|
| CRITICAL | 0     |
| HIGH     | 0     |
| MEDIUM   | 1     |
| LOW      | 2     |

Coverage: read 14 of 18 changed files; not read: CHANGELOG.md (docs), README.md (docs), Tests/WieldCoreTests/ActionTests.swift (test code, not shipped), Tests/WieldCoreTests/PromptAndTextTests.swift (test code, not shipped); outside the range: Sources/Wield/Trace.swift, Sources/Wield/Profile.swift, Sources/Wield/TestHooks/ControlServer.swift, scripts/bundle.sh, .github/workflows/release.yml, Package.swift.

**Verdict:** PASS
