---
topic: act-anywhere-loop
date: 2026-12-14
phase: review
verdict: FAIL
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

- [code-reviewer] **issue (blocking):** The ask names the reason of the first group in `outcomes` that matches any word of the label. It does not use the label's own verb, which is what the commit subject promises. Class: a label of the form verb plus noun, where the noun's group comes before the verb's group. 489b5b4 moves `upload`, `report`, `forward`, `tweet`, `deploy`, `promote`, and `restore` to the end of the list. That fixes "Delete tweet". It leaves the first group's nouns (`post`, `share`, `merge`, `publish`) ahead of the delete group, and it makes the moved verbs lose to every earlier group. I ran the head's `Entry`, `outcomes`, and `outcome(of:)` code on each label, and a skeptic confirmed the four labels checked: - Still wrong, the case the commit fixes: "Delete post", "Remove post", "Clear post", "Revert merge", "Remove shared folder", "Revoke share", "Delete published draft", and "Delete merged branches" all say "can send or submit something". - Newly wrong in 489b5b4: - "Report payment", "Report order", "Upload payment receipt", and "Restore default order" say "buy or pay". - "Report call", "Restore call history", and "Forward call" say "call someone or join something". - "Upload and confirm" and "Restore OK" say "confirm something". - "Deploy approved changes" and "Forward to approver" say "decide or sign something for you". - "Restore and restart" and "Report and leave" say "change your Mac or an account". - Several of these name a smaller effect than the verb. "Upload and confirm" hides that data leaves the Mac. - The new row `labelAsk("Restore purchases", "buy or pay")` locks in the noun's reason, but "Restore" is the label's verb. The comment at `StepRisk.swift:225-226` cites "Restore purchases" as an example of a word that names a thing another verb acts on. In that label, "restore" is the verb. - No label changes between asking and not asking. Only the reason text changes, and that text is what the user approves. - One possible fix: decide by the matching entry with the lowest word index in the label, break ties by group order, and list any exceptions you want as phrases (for example "forward delete"). file: Sources/WieldCore/StepRisk.swift:484

### Major

None.

### Minor and below

- [code-reviewer] **nitpick (non-blocking):** `act_web_scroll_bar` picks Stop or Esc from the `state` that `run.expect` returned. If that state has the ask text but no drawn `ask.Stop`, which is the timing 92ec3d6 handles, the check presses Esc. The check then still reports "after Stop". It still proves the task stopped with no wheel event, and 92ec3d6 did not change this condition. Corroborated via agy. file: scripts/verify/app.py:2516
- [ux-reviewer] Could Improve: 

## Reports

### code-reviewer

**Verdict: ❌ REQUEST CHANGES**

### Summary

I reviewed the range 0c2d254..489b5b4 and read the two commits added since round 16 most closely: 92ec3d6 and 489b5b4. 92ec3d6 is sound. Every panel button click now waits for the drawn button, and each check still proves what it proved before. 489b5b4 stops only seven words from naming the reason, and the ask still picks its reason by group order, not by the label's verb. So "Delete post" still says it can send something, the same error the commit fixes for "Delete tweet". Labels such as "Report payment" now name the noun's group instead of the verb's.

### Findings

**issue (blocking):** The ask names the reason of the first group in `outcomes` that matches any word of the label. It does not use the label's own verb, which is what the commit subject promises. Class: a label of the form verb plus noun, where the noun's group comes before the verb's group. 489b5b4 moves `upload`, `report`, `forward`, `tweet`, `deploy`, `promote`, and `restore` to the end of the list. That fixes "Delete tweet". It leaves the first group's nouns (`post`, `share`, `merge`, `publish`) ahead of the delete group, and it makes the moved verbs lose to every earlier group. I ran the head's `Entry`, `outcomes`, and `outcome(of:)` code on each label, and a skeptic confirmed the four labels checked:
- Still wrong, the case the commit fixes: "Delete post", "Remove post", "Clear post", "Revert merge", "Remove shared folder", "Revoke share", "Delete published draft", and "Delete merged branches" all say "can send or submit something".
- Newly wrong in 489b5b4:
  - "Report payment", "Report order", "Upload payment receipt", and "Restore default order" say "buy or pay".
  - "Report call", "Restore call history", and "Forward call" say "call someone or join something".
  - "Upload and confirm" and "Restore OK" say "confirm something".
  - "Deploy approved changes" and "Forward to approver" say "decide or sign something for you".
  - "Restore and restart" and "Report and leave" say "change your Mac or an account".
  - Several of these name a smaller effect than the verb. "Upload and confirm" hides that data leaves the Mac.
- The new row `labelAsk("Restore purchases", "buy or pay")` locks in the noun's reason, but "Restore" is the label's verb. The comment at `StepRisk.swift:225-226` cites "Restore purchases" as an example of a word that names a thing another verb acts on. In that label, "restore" is the verb.
- No label changes between asking and not asking. Only the reason text changes, and that text is what the user approves.
- One possible fix: decide by the matching entry with the lowest word index in the label, break ties by group order, and list any exceptions you want as phrases (for example "forward delete").

file: Sources/WieldCore/StepRisk.swift:484

Other places this applies: `Sources/WieldCore/StepRisk.swift:203`, `Sources/WieldCore/StepRisk.swift:227-228`, `Tests/WieldCoreTests/StepRiskTests.swift:610`.

**nitpick (non-blocking):** `act_web_scroll_bar` picks Stop or Esc from the `state` that `run.expect` returned. If that state has the ask text but no drawn `ask.Stop`, which is the timing 92ec3d6 handles, the check presses Esc. The check then still reports "after Stop". It still proves the task stopped with no wheel event, and 92ec3d6 did not change this condition. Corroborated via agy.
file: scripts/verify/app.py:2516

### Checks

- `make test`: 184 tests in 30 suites passed at 489b5b4.
- `python3 -m py_compile scripts/verify/app.py`: passes.
- 92ec3d6 check by check:
  - `panel_button` and `click_drawn_enabled` have no callers left in the repo.
  - `ask.Stop` and `ask.Approve` always record `enabled: true` (`ChatView.swift:442`), so for them `click_drawn` waits only for the frame to exist.
  - `act_continue_waits` now waits for Continue drawn disabled (`app.py:1714`). The `at_click == "stopping"` check after it still proves the click came while the step was in flight.
  - `act_web_page` now clicks Stop at its latest frame, not at the frame `row_shown` checked. That frame is the newer layout, so the click is no less valid.
- 489b5b4: `words` holds the same entries in a new order. Asking versus not asking is unchanged for every label, because `outcome(of:)` returns non-nil when any entry matches. Only the reason changes (finding above).
- Done criteria from `1-task.md`:
  - `make test` passes: met.
  - Click-anywhere loop scenario, step limit, consequential-step pause, and interrupts in `scripts/verify`: present in the range. `make verify-app` and `make e2e` for this HEAD are pending on the GitHub Mac (dispatch fact), so not verified here.
  - AGENTS.md, README.md, Settings, and CHANGELOG.md agree: not re-read this round. These files are unchanged since round 16.
  - Draft PR test plan: the PR body is pending an update (dispatch fact), so not judged.
- Locked tests: `8-plan.md` was not re-read this round. The `StepRiskTests.swift` rows that 489b5b4 adds are new, not locked acceptance tests.
- Owner decisions dated 2026-12-15 and 2026-12-16: the code matches them. Sign out asks, and Reply and Apply run. 489b5b4 drops the `Reply` run row, but `Reply` still runs: the `afterPrefix` rule rejects it, as the `Entry` doc at `StepRisk.swift:169` says.
- Tree after the cross-model pass and the skeptic: `git status` shows only `?? docs/`, as at the start. No vendor wrote to the worktree.

Coverage: read 4 of 48 changed files; not read: 44 files (reviewed in rounds 1 to 16 and unchanged since 187d959, the head of round 16); outside the range: none.

### Refuted by verification

Nothing refuted.

### Cross-model disposition

Round 17. The prompt held the diff 187d959..489b5b4 only. It named the earlier part of the range as dropped.

codex:
- Adopted: moving `upload` below the buy group makes "Upload payment receipt" say "buy or pay". Checked at `StepRisk.swift:208` and `:227` with the scratch run. Folded into the blocking finding, via codex.

agy:
- Adopted: the first group's `post`, `share`, `merge`, and `publish` still name "send or submit something" for "Delete post" and similar labels. Checked at `StepRisk.swift:203-207`. Folded into the blocking finding, via agy.
- Adopted: the moved words lose to the buy, confirm, and call groups, and the "Restore purchases" row names the noun. Checked at `StepRisk.swift:208-216` and `StepRiskTests.swift:610`. Folded into the blocking finding, via agy.
- Adopted: choose the reason by the word's position in the label. Given as the fix in the blocking finding, via agy.
- Adopted as a nitpick: the `act_web_scroll_bar` Esc fallback. Checked at `app.py:2516`.
- Unverifiable: `click_drawn` can click an ask button before the transcript resize or scroll finishes. No live session ran. The code before 92ec3d6 read the frame from an earlier state, so this is not a regression. Not reported.

### technical-writer

Not run in round 17. The only change since round 14 is commit 11cfd67 (ask words, tests, changelog).

### ux-reviewer

Not run in round 17. The only change since round 14 is commit 11cfd67 (ask words, tests, changelog).

#### Broken
- None. Not run.

#### Could Improve

### Summary
Not run.

### verifier

Not run in round 17. The only change since round 14 is commit 11cfd67 (ask words, tests, changelog).
