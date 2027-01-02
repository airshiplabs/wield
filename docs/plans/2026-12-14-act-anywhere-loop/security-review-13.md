---
topic: act-anywhere-loop
date: 2026-12-14
phase: security-review
verdict: PASS
---

## Scope

home: 0c2d254a0ad3d87c1e0a069ace4ef55b8c9d8ce4..489b5b4d828fe8ff9afb3d0260a31385ddac5859

## Depth

depth=deep
base_depth=deep
lines=12620
files=48
areas=9
risk=config,sensitive-path

## Tier sort

### Blocking

None.

### Major

None.

### Minor and below

- [security-reviewer] #### [LOW] The ask can name a noun's outcome when an upload, deploy, report, forward, or restore verb starts the label - **File:** `Sources/WieldCore/StepRisk.swift:225-228` - **Category:** Misleading reason in a safety ask. This class is new in 489b5b4. The commit moves `upload`, `report`, `forward`, `tweet`, `deploy`, `promote`, and `restore` to the end of `outcomes`. Then `outcome(of:)` (`:475-492`) gives every earlier group the first match, even when that group's word is the noun in the label and the late word is its verb. - **Description:** - No label stops asking. The set of entries in `outcomes` is the same before and after 489b5b4: each word kept its group and its prefix or whole-word kind. Any entry that matches still makes `outcome(of:)` non-nil, so the ask still happens. Only the reason text changes. `make test` passes all 184 tests. - The change fixes "Delete tweet" but makes the opposite case wrong. I copied `Entry`, `outcomes`, and `outcome(of:)` from 489b5b4 into a scratch program and ran these labels through it: - "Upload replacement" and "Deploy reset" give "delete something". - "Deploy and clear cache" and "Report and remove" give "delete something". - "Upload orders", "Upload payment", "Forward order", and "Restore payment method" give "buy or pay". - "Restore posts" gives "send or submit something". - On "Upload replacement", the ask says the button "can delete something". It does not say that the click sends a file out of the Mac. The ask quotes the label, so the user still sees "Upload". Thus the harm is a wrong reason, not a skipped ask. - The commit message says these words "now decide only when no other listed word does". The owner's intent, in the commit title, is that the ask names "the label's own verb". For a label that starts with one of these verbs, the reason names the group of a later word. - **Recommendation:** Pick the group from the first label word that matches any entry, and try group order only among entries that match that same word. "Delete tweet" then gives delete, and "Upload replacement" gives send. Add `labelAsk` rows for "Upload replacement", "Upload orders", "Deploy reset", and "Restore posts" in `Tests/WieldCoreTests/StepRiskTests.swift` beside the rows added at `:604-610`.
- [security-reviewer] #### [LOW] Unicode format characters still let screen text open or close a prompt tag (open since round 10) - **File:** `Sources/WieldCore/PromptComposer.swift:229-235` - **Category:** Prompt injection through untrusted screen text. - **Description:** This code has not changed since round 10. `git diff --stat 6b512ae 489b5b4` lists only `CHANGELOG.md`, `StepRisk.swift`, `StepRiskTests.swift`, and `scripts/verify/app.py`. `startsTag` skips only scalars with `isWhitespace`, around the `/` and before the tag name. A format character (Unicode category Cf) in either place, or inside the name, stops the backslash from being added. Examples are `</\u{200B}pointed_content>` and `</pointed\u{00AD}_content>`. The fullwidth `\u{FF1C}` is also not read as `<`. Every caller of `escaping` has this gap. `StepRisk` still decides every ask from what Wield reads itself, so the model's view is the only thing at risk. - **Recommendation:** In `startsTag`, skip `.format` scalars before and after the `/` and inside the name match. Treat `U+FF1C` and `U+FE64` as `<`. Add a `PromptAndTextTests` row for each string above.

## Reports

### security-reviewer

## Security Review

### Findings

#### [LOW] The ask can name a noun's outcome when an upload, deploy, report, forward, or restore verb starts the label
- **File:** `Sources/WieldCore/StepRisk.swift:225-228`
- **Category:** Misleading reason in a safety ask. This class is new in 489b5b4. The commit moves `upload`, `report`, `forward`, `tweet`, `deploy`, `promote`, and `restore` to the end of `outcomes`. Then `outcome(of:)` (`:475-492`) gives every earlier group the first match, even when that group's word is the noun in the label and the late word is its verb.
- **Description:**
  - No label stops asking. The set of entries in `outcomes` is the same before and after 489b5b4: each word kept its group and its prefix or whole-word kind. Any entry that matches still makes `outcome(of:)` non-nil, so the ask still happens. Only the reason text changes. `make test` passes all 184 tests.
  - The change fixes "Delete tweet" but makes the opposite case wrong. I copied `Entry`, `outcomes`, and `outcome(of:)` from 489b5b4 into a scratch program and ran these labels through it:
    - "Upload replacement" and "Deploy reset" give "delete something".
    - "Deploy and clear cache" and "Report and remove" give "delete something".
    - "Upload orders", "Upload payment", "Forward order", and "Restore payment method" give "buy or pay".
    - "Restore posts" gives "send or submit something".
  - On "Upload replacement", the ask says the button "can delete something". It does not say that the click sends a file out of the Mac. The ask quotes the label, so the user still sees "Upload". Thus the harm is a wrong reason, not a skipped ask.
  - The commit message says these words "now decide only when no other listed word does". The owner's intent, in the commit title, is that the ask names "the label's own verb". For a label that starts with one of these verbs, the reason names the group of a later word.
- **Recommendation:** Pick the group from the first label word that matches any entry, and try group order only among entries that match that same word. "Delete tweet" then gives delete, and "Upload replacement" gives send. Add `labelAsk` rows for "Upload replacement", "Upload orders", "Deploy reset", and "Restore posts" in `Tests/WieldCoreTests/StepRiskTests.swift` beside the rows added at `:604-610`.

#### [LOW] Unicode format characters still let screen text open or close a prompt tag (open since round 10)
- **File:** `Sources/WieldCore/PromptComposer.swift:229-235`
- **Category:** Prompt injection through untrusted screen text.
- **Description:** This code has not changed since round 10. `git diff --stat 6b512ae 489b5b4` lists only `CHANGELOG.md`, `StepRisk.swift`, `StepRiskTests.swift`, and `scripts/verify/app.py`. `startsTag` skips only scalars with `isWhitespace`, around the `/` and before the tag name. A format character (Unicode category Cf) in either place, or inside the name, stops the backslash from being added. Examples are `</\u{200B}pointed_content>` and `</pointed\u{00AD}_content>`. The fullwidth `\u{FF1C}` is also not read as `<`. Every caller of `escaping` has this gap. `StepRisk` still decides every ask from what Wield reads itself, so the model's view is the only thing at risk.
- **Recommendation:** In `startsTag`, skip `.format` scalars before and after the `/` and inside the name match. Treat `U+FF1C` and `U+FE64` as `<`. Add a `PromptAndTextTests` row for each string above.

### Refuted by verification

Not run: no CRITICAL or HIGH findings.

### Summary

| Severity | Count |
|----------|-------|
| CRITICAL | 0     |
| HIGH     | 0     |
| MEDIUM   | 0     |
| LOW      | 2     |

Coverage: read 4 of 48 changed files; not read: 44 files (each unchanged since 187d959, which round 12 reviewed; `git diff --stat 187d959 489b5b4` lists only Sources/WieldCore/StepRisk.swift, Tests/WieldCoreTests/StepRiskTests.swift, and scripts/verify/app.py); outside the range: none.

Checks run:
- Commit 92ec3d6 changes only `scripts/verify/app.py`. It swaps `panel_button` for `click_drawn`, which waits for the button the panel drew. The "Continue must do nothing" click in `act_continue_waits` now waits for the button drawn disabled. The app code does not change, so this commit has no security effect.
- Commit 489b5b4 keeps every label that asked before. The entry set is the same, and the scratch run gives the same ask for each listed label. The removed "Reply runs" row was a duplicate. `StepRiskTests.swift:745` still checks that Reply runs, as the owner decided on 2026-12-16.
- Apply still runs (`StepRiskTests.swift:614`), as the owner decided on 2026-12-16.
- `make test` passed all 184 tests in 30 suites.

**Verdict:** PASS
