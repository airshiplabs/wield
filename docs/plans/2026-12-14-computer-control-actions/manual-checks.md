# Manual checks through the real panel

Date: 2026-12-14. Commit: `5ee17fe205eb53b858d0a8bbc7d340f1c4e99d9f`.
Run by the orchestrator session with computer use, at the user's request.
macOS 26 (Darwin 25.6.0). Connection: Claude Code preset (claude-opus-5-5).

## How it was run

- `make run` built, signed, and launched `build/Wield.app` from this branch.
- Computer use could not see a menu-bar-only app. For the run only, the built
  bundle's `Info.plist` had `LSUIElement` set to `false` and the bundle was
  re-signed with the same identity. No source file changed. `make app` rebuilt
  the unmodified bundle afterwards.
- ⌃⌥Space, the pointer move, the outline scroll, and the pick click were real
  keyboard and mouse input. The ask text, Return, Run, Cancel, and Close went
  to Wield's panel through Accessibility (AXPress and AXSelectedText), because
  the computer-use tool refuses keystrokes while a non-frontmost app holds
  keyboard focus.
- Frontmost app read after runs with `lsappinfo front`.

## Passed (TextEdit, plain-text document, two paragraphs)

| # | Slice | Check | Observed |
| - | ----- | ----- | -------- |
| 1 | 1, 2 | Point at paragraph 1, no selection, "fix the spelling and grammar", Run | Outline covered paragraph 1 only. Card: `1. Replace "teh cat sat on teh mat. He go to the store yest…" in TextEdit with:` and the new text. After Run: "Done. Ran 1 of 1 step." Paragraph 1 changed, paragraph 2 unchanged. TextEdit frontmost. |
| 2 | 6 | Same panel, "make it shorter", Run | Card showed the start of the fixed text ("The cat sat on the mat. He went to the store ye…"). Run changed it. "Done. Ran 1 of 1 step." |
| 3 | 1, 6 | "change cat to dog", Cancel, then "did you change it?" | Card collapsed to "Not run." Document unchanged. Reply: "No. You skipped the proposed step, so the text still says "The cat sat on the mat."" No card on the question. |
| 4 | 1 | "change cat to dog", edit paragraph 1 in TextEdit while the card waits, Run | "Step 1 of 1 failed: The text changed after you pointed at it. Point at it again." Document not written. |
| 5 | 2 | Select "This second paragraph are also wrong", point at it, "fix the grammar", Run | Card: `1. Replace "This second paragraph are also wrong" in TextEdit with:` "This second paragraph is also wrong". After Run only the selection changed; the rest of the paragraph and paragraph 1 unchanged. "Done. Ran 1 of 1 step." TextEdit frontmost. |
| 6 | 3 | Open TextEdit's Find bar, point, scroll to widen the outline to the window, "click the Done button", Run | Card: `1. Click the button "Done".` After Run: "Done. Ran 1 of 1 step." Find bar closed. TextEdit frontmost. |
| 7 | 5 | Find bar open and holding "sauna", point, "type the word cat into the search field, then click Done", Run | Card: `1. Add this text at the cursor in the text field "Find":` "cat", `2. Click the button "Done".` After Run: "Done. Ran 2 of 2 steps." Find field read "saunacat". Document unchanged. No Continue asked, because the field was listed at capture. |
| 8 | 4 | ⌃⌥Space starts point mode, Esc ends it | Full-screen Wield overlay window appeared after the shortcut and was gone after Esc (window list read before and after). |

## Not run

- Safari, Chrome, Gmail, GitHub checks: computer use cannot click in browsers,
  and the Gmail and GitHub checks need a signed-in account.
- Mail checks: the "Continue sends the draft" check sends an email.
- Stop and Esc during a run (slice 4), the Continue wait after a click opens a
  new field (slice 5), and Accessibility turned off mid-run (slice 5): they
  need a step that stays in flight or a click that opens a field. None was set
  up.
- Every check that names a "fixed-reply connection": `Sources` has no such
  connection.
- API connection: only the Claude Code preset was configured.
- The 3,000- and 10,000-character paragraph checks, and `DebugContextDump`.

## Observations

- The reply bubble above a card has empty space under its text (checks 1, 2,
  3, 5, 6, 7).

## User decision

2026-12-14: the user was shown the passed list and the not-run list above and
answered "Accept, continue". The TextEdit evidence stands as the manual-check
record for this branch. The not-run checks are listed in README.md as not
checked and go into the pull request's test plan as unchecked items.
