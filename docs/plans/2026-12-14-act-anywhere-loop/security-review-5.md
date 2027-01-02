---
topic: act-anywhere-loop
date: 2026-12-14
phase: security-review
verdict: PASS
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..7908c15b6487043f3d8a4accb2907c3b40b87ac3

## Depth

depth=deep
base_depth=deep
lines=10470
files=46
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

None.

### Major

None.

### Minor and below

- [security-reviewer] #### [MEDIUM] The ask word list still misses consequential labels, and labels in other languages never match (open since round 1) - **File:** `Sources/WieldCore/StepRisk.swift:116-122`, `Sources/WieldCore/StepRisk.swift:347`, `Sources/WieldCore/StepRisk.swift:351-361`, `Sources/WieldCore/TaskLoop.swift:110` - **Category:** Missing ask before a consequential step (classifier coverage) - **Description:** Round 5 added "merge", "dont save", "replace", "check out", "unsubscribe", "shut down", and "install". The flag is now also set after a click on a checkbox, a radio button, or a pop-up button. On a native target, or on a page the user approved, the word list is the only guard left. These cases still run with no ask: - Money steps: "Sell", "Withdraw", "Trade", "Bid", "Reserve". "Buy" asks and "Sell" does not. - "Cancel subscription". The match checks only the start of each word, and "subscription" does not start with "subscribe". - Labels that expose data: "Make this repository public", "Invite". - Other labels that cannot be undone or that act for the user: "Approve", "Reject", "Sign", "Revoke", "Leave". - Every label in another language. "Senden", "Löschen", "Kaufen", and "Envoyer" match no entry. On a Mac or a page in another language, only the page ask, the typed-then-button ask, and the model's own mark are left. - Instances of the same class in the typed-then-button rule. A `key` step with an arrow key that changes a pop-up or radio choice does not set `typedSinceButton` (`TaskLoop.swift:110`). A click on a `.link` after typing never asks, because the rule checks `kind == .button` only (`StepRisk.swift:347`). Text on an approved page can tell the model to click one of these labels. The click then runs with no pause. That breaks the task's rule: "text on screen must never be able to make Wield take a consequential step without the pause." - **Recommendation:** 1. Add "sell", "withdraw", "trade", "bid", "public", "approve", "reject", "sign", "revoke", and "leave". 2. Change the "subscribe" entry to "subscri" so that "subscription" matches. 3. Ask before every button click when the label has no English word from the list but holds letters outside ASCII, or when the system language is not English. 4. Set `typedSinceButton` after an arrow or Space key step. Apply the typed-then-button ask to `.link` as well as `.button`. 5. Add a `StepRiskTests` row for each case.
- [security-reviewer] #### [LOW] The page ask cuts the host from the end, so a long subdomain can hide the real site - **File:** `Sources/WieldCore/StepRisk.swift:264` - **Category:** UI spoofing in the approval prompt - **Description:** `pageAsk` names the page as `TextFlattening.snippet(host, limit: 48)`. `TextFlattening.truncate` (`TextFlattening.swift`) keeps the first 47 characters and adds "…". The part of a host that names the owner is at its end. For example, a page at `accounts.google.com.session-verify-login-secure.example` shows the ask "The web page at accounts.google.com.session-verify-login-secur… can see each click, scroll, and key." The user then approves clicks, scrolls, and keys for a page that the ask names wrongly. A label cut from the end is correct for button labels. It is wrong for hosts, and this is the only host Wield shows in an ask. - **Recommendation:** Cut a long host from the start, so the end stays visible ("…verify-login-secure.example"). Alternatively, show the last two labels of the host in full. Add a `StepRiskTests` row with a host over 48 characters.

## Reports

### security-reviewer

## Security Review

### Findings

#### [MEDIUM] The ask word list still misses consequential labels, and labels in other languages never match (open since round 1)
- **File:** `Sources/WieldCore/StepRisk.swift:116-122`, `Sources/WieldCore/StepRisk.swift:347`, `Sources/WieldCore/StepRisk.swift:351-361`, `Sources/WieldCore/TaskLoop.swift:110`
- **Category:** Missing ask before a consequential step (classifier coverage)
- **Description:** Round 5 added "merge", "dont save", "replace", "check out", "unsubscribe", "shut down", and "install". The flag is now also set after a click on a checkbox, a radio button, or a pop-up button. On a native target, or on a page the user approved, the word list is the only guard left. These cases still run with no ask:
  - Money steps: "Sell", "Withdraw", "Trade", "Bid", "Reserve". "Buy" asks and "Sell" does not.
  - "Cancel subscription". The match checks only the start of each word, and "subscription" does not start with "subscribe".
  - Labels that expose data: "Make this repository public", "Invite".
  - Other labels that cannot be undone or that act for the user: "Approve", "Reject", "Sign", "Revoke", "Leave".
  - Every label in another language. "Senden", "Löschen", "Kaufen", and "Envoyer" match no entry. On a Mac or a page in another language, only the page ask, the typed-then-button ask, and the model's own mark are left.
  - Instances of the same class in the typed-then-button rule. A `key` step with an arrow key that changes a pop-up or radio choice does not set `typedSinceButton` (`TaskLoop.swift:110`). A click on a `.link` after typing never asks, because the rule checks `kind == .button` only (`StepRisk.swift:347`).

  Text on an approved page can tell the model to click one of these labels. The click then runs with no pause. That breaks the task's rule: "text on screen must never be able to make Wield take a consequential step without the pause."
- **Recommendation:**
  1. Add "sell", "withdraw", "trade", "bid", "public", "approve", "reject", "sign", "revoke", and "leave".
  2. Change the "subscribe" entry to "subscri" so that "subscription" matches.
  3. Ask before every button click when the label has no English word from the list but holds letters outside ASCII, or when the system language is not English.
  4. Set `typedSinceButton` after an arrow or Space key step. Apply the typed-then-button ask to `.link` as well as `.button`.
  5. Add a `StepRiskTests` row for each case.

#### [LOW] The page ask cuts the host from the end, so a long subdomain can hide the real site
- **File:** `Sources/WieldCore/StepRisk.swift:264`
- **Category:** UI spoofing in the approval prompt
- **Description:** `pageAsk` names the page as `TextFlattening.snippet(host, limit: 48)`. `TextFlattening.truncate` (`TextFlattening.swift`) keeps the first 47 characters and adds "…". The part of a host that names the owner is at its end. For example, a page at `accounts.google.com.session-verify-login-secure.example` shows the ask "The web page at accounts.google.com.session-verify-login-secur… can see each click, scroll, and key." The user then approves clicks, scrolls, and keys for a page that the ask names wrongly. A label cut from the end is correct for button labels. It is wrong for hosts, and this is the only host Wield shows in an ask.
- **Recommendation:** Cut a long host from the start, so the end stays visible ("…verify-login-secure.example"). Alternatively, show the last two labels of the host in full. Add a `StepRiskTests` row with a host over 48 characters.

### Refuted by verification

Not run: no CRITICAL or HIGH findings.

### Summary

| Severity | Count |
|----------|-------|
| CRITICAL | 0     |
| HIGH     | 0     |
| MEDIUM   | 1     |
| LOW      | 1     |

Coverage: read 23 of 46 changed files; not read: .claude/skills/driving-the-app/SKILL.md (doc), AGENTS.md (doc), CHANGELOG.md (doc), README.md (doc), Sources/Wield/Panel/ChatPanel.swift (grep for activation only), Sources/Wield/Panel/ChatView.swift (grep for activation only), Sources/Wield/Settings/SettingsView.swift (text), Sources/WieldCore/Models.swift (data types), Sources/WieldE2E/main.swift (test driver), Sources/WieldFixture/main.swift (test fixture), Tests/EndToEnd/act.html (test fixture), Tests/EndToEnd/fixture.html (test fixture), Tests/WieldCoreTests/ActionTests.swift (test), Tests/WieldCoreTests/CommandConnectionTests.swift (test), Tests/WieldCoreTests/FieldSnapshotTests.swift (test), Tests/WieldCoreTests/OpenAIConnectionTests.swift (test), Tests/WieldCoreTests/PromptAndTextTests.swift (test), Tests/WieldCoreTests/RereadTests.swift (test), Tests/WieldCoreTests/StepRiskTests.swift (test), Tests/WieldCoreTests/TargetPlaceTests.swift (grep only), Tests/WieldCoreTests/TaskLoopTests.swift (test), scripts/verify/app.py (grep only), scripts/verify/harness.py (grep only); outside the range: none.

Round 4 findings closed, from the code:
- HIGH (scroll bar skips the page ask): closed. `TargetPlace.place` (`Sources/WieldCore/TargetPlace.swift:56-61`) names the page from the scroll area's `AXWebArea` child. The walk fails closed to `unread` on a failed read or a missing parent. `act_web_scroll_bar` in `scripts/verify/app.py:2214` checks it.
- LOW (label in the ask): closed. The label is cut to 48 characters (`StepRisk.swift:345`).
- LOW (target read before the pointer moves): closed. `pointerArrived` (`Sources/Wield/Capture/ElementReader.swift:701-750`) moves the pointer, reads the point up to 3 times, runs the gate again, and posts only after a read that equals the first. `clickInstead` does the same at a control's centre (`ElementReader.swift:564-603`).

Also checked, with no defect found:
- Gate order and grants (`StepRisk.verdict`). Only the last rule grants, and a model mark never grants.
- Approval target match and per-task reset (`ChatViewModel.swift:130`, `ChatViewModel.swift:550-579`).
- Own-window refusal and pause.
- Focus pin for key steps.
- The Screenshotter filter, which keeps only the pointed app's windows.
- Test hooks stay inside `#if WIELD_TEST_HOOKS`.
- The stub model binds to 127.0.0.1.

**Verdict:** PASS
