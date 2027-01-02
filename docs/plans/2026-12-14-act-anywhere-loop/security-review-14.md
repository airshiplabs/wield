---
topic: act-anywhere-loop
date: 2026-12-14
phase: security-review
verdict: PASS
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..89fef0e15a5404061bd5ad36571ebbff2cd13cc3

## Depth

depth=deep
base_depth=deep
lines=12644
files=48
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

None.

### Major

None.

### Minor and below

- [security-reviewer] #### [MEDIUM] Labels that spend or move money still run with no ask - **File:** `Sources/WieldCore/StepRisk.swift:212-213` - **Category:** The ask word list misses consequential labels. This class has been open since round 1. No earlier round named the labels below. - **Description:** - I copied `Entry`, `outcomes`, `confirmations`, and `outcome(of:)` from 89fef0e into a scratch program. Each of these labels gives `nil`, so a click on the button runs with no ask: - Buy or subscribe: "Upgrade", "Upgrade plan", "Renew now", "Renew subscription", "Rent", "Rent for $3.99", "Start free trial", "Change plan", "Bill me", "Charge", "Hire". "Subscription" does not start with "subscribe", so "Renew subscription" also misses the entry `subscribe`. - Move money: "Top up", "Add funds", "Deposit", "Cash out", "Request money", "Tip", "Swap", "Convert", "Exchange", "Stake", "Mint", "Borrow", "Lend". - Bet: "Place bet", "Bet", "Wager". - Whole-word entries miss their own word forms: "Trading" and "Bidding" run, because `trade` and `bid` are `.word` entries. - Here is how this happens. On a web page, Approve on the page ask lets every later click on that page run until the task ends (`AGENTS.md` Rules). On a native app, no page ask exists. After that point, a page that steers the model can get a click on "Rent" or "Renew now" with no ask. The model's own mark is the only backup, and that page controls the model. Some stores charge on one click. For example, a "Rent HD $3.99" button in a video store can charge at once. - `1-task.md` states the goal that the user "cannot be made to send, delete, buy, or submit by text that appears on screen." - **Recommendation:** Add these words to "buy or pay": `upgrade`, `renew`, `rent`, `trial`, `top up`, `add funds`, `deposit`, `tip`, `charge`, `bill`. Add these words to "trade or move money": `cash out`, `swap`, `convert`, `exchange`, `stake`, `bet`, `wager`, `borrow`, `lend`. Also match `trading` and `bidding` with `trade` and `bid`. Add one `labelAsk` row for each word in `Tests/WieldCoreTests/StepRiskTests.swift`. Also add a run row for each word that must still run, such as "Trademark" and "Tips and tricks". Before you add any word, get the owner's approval, as the owner did for the 2026-12-16 labels.
- [security-reviewer] #### [LOW] A re- or un- reading of an earlier word now names the outcome over a later word as written - **File:** `Sources/WieldCore/StepRisk.swift:488-500` - **Category:** The ask names the wrong reason. This class is the same as the round 13 LOW, and a0fa5dc gives it new cases. - **Description:** - Before a0fa5dc, any word as written in the label won over every re- or un- reading. Now `firstOutcome` walks the label from the first word, so a re- or un- reading of an earlier word wins over a later word as written. The comment at `:488-489` still says "A word as written wins over one read after a prefix". That is now true only inside one word. - Scratch runs, with the 187d959 reason first and the 89fef0e reason second: - "Unshare and delete files": delete something, then send or submit something. - "Unpublish and delete": delete something, then send or submit something. - "Unsend and delete": delete something, then send or submit something. - "Unpost and pay": buy or pay, then send or submit something. - "Reorder and delete": delete something, then buy or pay. - "Recall message and delete": delete something, then call someone or join something. - An un- word means the opposite of its root word. Thus "Unshare and delete files" now says the click can send, and the reason does not say that it deletes. The ask still happens, and it quotes the label. - **Recommendation:** At each word, take a match on the word as written first. When the only match at a word is a re- or un- reading, keep looking for a later word as written, and fall back to the re- or un- reading only when no word as written matches. Add `labelAsk` rows for "Unshare and delete files" and "Recall message and delete". Change the comment at `:488-489` so that it agrees with the code.
- [security-reviewer] #### [LOW] Unicode format characters still let screen text open or close a prompt tag (open since round 10) - **File:** `Sources/WieldCore/PromptComposer.swift:229-235` - **Category:** Prompt injection through screen text that Wield does not trust. - **Description:** This code has not changed since 7ecf7b2. `git diff --stat 187d959 89fef0e` lists no `PromptComposer.swift`. `startsTag` skips only scalars where `isWhitespace` is true. A format character (Unicode category Cf) stops the backslash from being added. It can sit around the `/` or inside the tag name, as in `</\u{200B}pointed_content>` and `</pointed\u{00AD}_content>`. The fullwidth `U+FF1C` is not read as `<`. `StepRisk` decides every ask only from what Wield reads itself, so this gap puts only the model's view at risk. - **Recommendation:** In `startsTag`, skip `.format` scalars before and after the `/` and inside the name. Treat `U+FF1C` and `U+FE64` as `<`. Add a `PromptAndTextTests` row for each string above.

## Reports

### security-reviewer

## Security Review

### Findings

#### [MEDIUM] Labels that spend or move money still run with no ask
- **File:** `Sources/WieldCore/StepRisk.swift:212-213`
- **Category:** The ask word list misses consequential labels. This class has been open since round 1. No earlier round named the labels below.
- **Description:**
  - I copied `Entry`, `outcomes`, `confirmations`, and `outcome(of:)` from 89fef0e into a scratch program. Each of these labels gives `nil`, so a click on the button runs with no ask:
    - Buy or subscribe: "Upgrade", "Upgrade plan", "Renew now", "Renew subscription", "Rent", "Rent for $3.99", "Start free trial", "Change plan", "Bill me", "Charge", "Hire". "Subscription" does not start with "subscribe", so "Renew subscription" also misses the entry `subscribe`.
    - Move money: "Top up", "Add funds", "Deposit", "Cash out", "Request money", "Tip", "Swap", "Convert", "Exchange", "Stake", "Mint", "Borrow", "Lend".
    - Bet: "Place bet", "Bet", "Wager".
    - Whole-word entries miss their own word forms: "Trading" and "Bidding" run, because `trade` and `bid` are `.word` entries.
  - Here is how this happens. On a web page, Approve on the page ask lets every later click on that page run until the task ends (`AGENTS.md` Rules). On a native app, no page ask exists. After that point, a page that steers the model can get a click on "Rent" or "Renew now" with no ask. The model's own mark is the only backup, and that page controls the model. Some stores charge on one click. For example, a "Rent HD $3.99" button in a video store can charge at once.
  - `1-task.md` states the goal that the user "cannot be made to send, delete, buy, or submit by text that appears on screen."
- **Recommendation:** Add these words to "buy or pay": `upgrade`, `renew`, `rent`, `trial`, `top up`, `add funds`, `deposit`, `tip`, `charge`, `bill`. Add these words to "trade or move money": `cash out`, `swap`, `convert`, `exchange`, `stake`, `bet`, `wager`, `borrow`, `lend`. Also match `trading` and `bidding` with `trade` and `bid`. Add one `labelAsk` row for each word in `Tests/WieldCoreTests/StepRiskTests.swift`. Also add a run row for each word that must still run, such as "Trademark" and "Tips and tricks". Before you add any word, get the owner's approval, as the owner did for the 2026-12-16 labels.

#### [LOW] A re- or un- reading of an earlier word now names the outcome over a later word as written
- **File:** `Sources/WieldCore/StepRisk.swift:488-500`
- **Category:** The ask names the wrong reason. This class is the same as the round 13 LOW, and a0fa5dc gives it new cases.
- **Description:**
  - Before a0fa5dc, any word as written in the label won over every re- or un- reading. Now `firstOutcome` walks the label from the first word, so a re- or un- reading of an earlier word wins over a later word as written. The comment at `:488-489` still says "A word as written wins over one read after a prefix". That is now true only inside one word.
  - Scratch runs, with the 187d959 reason first and the 89fef0e reason second:
    - "Unshare and delete files": delete something, then send or submit something.
    - "Unpublish and delete": delete something, then send or submit something.
    - "Unsend and delete": delete something, then send or submit something.
    - "Unpost and pay": buy or pay, then send or submit something.
    - "Reorder and delete": delete something, then buy or pay.
    - "Recall message and delete": delete something, then call someone or join something.
  - An un- word means the opposite of its root word. Thus "Unshare and delete files" now says the click can send, and the reason does not say that it deletes. The ask still happens, and it quotes the label.
- **Recommendation:** At each word, take a match on the word as written first. When the only match at a word is a re- or un- reading, keep looking for a later word as written, and fall back to the re- or un- reading only when no word as written matches. Add `labelAsk` rows for "Unshare and delete files" and "Recall message and delete". Change the comment at `:488-489` so that it agrees with the code.

#### [LOW] Unicode format characters still let screen text open or close a prompt tag (open since round 10)
- **File:** `Sources/WieldCore/PromptComposer.swift:229-235`
- **Category:** Prompt injection through screen text that Wield does not trust.
- **Description:** This code has not changed since 7ecf7b2. `git diff --stat 187d959 89fef0e` lists no `PromptComposer.swift`. `startsTag` skips only scalars where `isWhitespace` is true. A format character (Unicode category Cf) stops the backslash from being added. It can sit around the `/` or inside the tag name, as in `</\u{200B}pointed_content>` and `</pointed\u{00AD}_content>`. The fullwidth `U+FF1C` is not read as `<`. `StepRisk` decides every ask only from what Wield reads itself, so this gap puts only the model's view at risk.
- **Recommendation:** In `startsTag`, skip `.format` scalars before and after the `/` and inside the name. Treat `U+FF1C` and `U+FE64` as `<`. Add a `PromptAndTextTests` row for each string above.

### Refuted by verification

Not run: no CRITICAL or HIGH findings.

### Summary

| Severity | Count |
|----------|-------|
| CRITICAL | 0     |
| HIGH     | 0     |
| MEDIUM   | 1     |
| LOW      | 2     |

Coverage: read 5 of 48 changed files; not read: 43 files (unchanged since 187d959, which round 12 reviewed; `git diff --stat 187d959 89fef0e` lists only Sources/WieldCore/StepRisk.swift, Sources/WieldE2E/main.swift, Tests/WieldCoreTests/StepRiskTests.swift, and scripts/verify/app.py, all read; README.md read in part at lines 60-90 and 335-360); outside the range: none.

Checks run:
- No label that asked at 187d959 now runs. The entries are the same at 187d959 and 89fef0e. a0fa5dc only moves the "confirm something" group into `confirmations`. `firstOutcome` returns `nil` only when no entry matches at any word with either prefix setting, and the old code had the same condition. `outcome(of:)` has one caller (`StepRisk.swift:463`), and only the reason text uses the string. A scratch program ran the 187d959 and 89fef0e matchers on 34,432 labels. The labels were every label in `StepRiskTests.swift` plus pairs of all listed words with each other and with common nouns. Result: 0 labels changed between ask and run, and 10,120 labels changed only their reason.
- The round 13 LOW is fixed. "Upload replacement", "Report call", and "Delete post" now name their first verb, and test rows cover them at `StepRiskTests.swift:605-617`.
- Reply and Apply still run (`StepRiskTests.swift:753`, and the Apply row), as the owner decided on 2026-12-16.
- 89fef0e and 92ec3d6 change only test drivers (`savedPrompt()` in `Sources/WieldE2E/main.swift`, and `click_drawn` and `PAGE_ASK` in `scripts/verify/app.py`). They change no app code, so they have no security effect.
- `make test` passed: 184 tests in 30 suites.

**Verdict:** PASS
