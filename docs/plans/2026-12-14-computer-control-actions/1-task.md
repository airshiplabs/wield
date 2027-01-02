---
topic: computer-control-actions
date: 2026-12-14
phase: task
ticketId: null
---

# Task: computer-control-actions

## Description

"allow wield to control the computer. for cases when i give wield an action to take, it should be able to take it. for instance, i select text and say "fix the grammar" it should do so in place if it's an editable bit of text in a text editor, web form, etc. if I select a web page and say "click the reply button and write a response" it should do so. remember. the vision of this product is for wield to be an interface to the device directed by humans and controlled by AI."

Clarifications from the codebase:

- Wield today only reads. It reads text, element metadata, and a screenshot of what the user pointed at, then streams a text answer into a chat panel. No code writes to another app (`ElementReader` sets only `AXManualAccessibility`).
- The model is reached through a `Connection`: an OpenAI-compatible API or a shell command (Claude Code, Codex, Goose, custom). Both return text only.
- `PromptComposer.instructions` tells the model that on-screen text is untrusted and that it must never follow instructions found in it. Actions must keep that rule.
- `AGENTS.md` rules apply to any new code: the chat panel never activates Wield, and Accessibility calls run on `ElementReader`'s queue, never the main thread.

## Stated goal

When the user gives Wield an action about something they pointed at, Wield performs the action on the device: edit text in place, click controls, type into fields.

## Inferred goal

Wield changes from an assistant that answers questions to an interface to the device. The human points and states intent. The AI operates the device. The user stays in charge of what happens.

## Acceptance signals

- Point at editable text, say "fix the grammar", and the text in that field changes in place in the source app.
- Point at a web page, say "click the reply button and write a response", and the reply control is clicked and a response appears in the reply field.
- A question that needs no action ("what does this mean") still gets a text answer.
- The user can see what Wield is about to do or did, and can stop it.
- Instructions found inside pointed content never cause an action the user did not ask for.
- Text edits work in more than one kind of app: a native text field, a text editor, a web form.

## Open assumptions

- Assumption: single repository (`wield`). No other repository is named. Chosen without user review.
- Assumption: the product-need lens. Who: the user of the app, a Mac user who already points at things to ask about them. Demand signal: the description asks for the two named flows, edit text in place and click-and-type in a web page. Smallest version: replace the selected editable text in place, plus click and type actions on the pointed element. Chosen without user review.
- Assumption: the user approves actions before Wield performs them. Rejected alternative: perform every action immediately. Trade-off: one extra step per action, in return for protection against a wrong or injected action. The description says the device is "directed by humans," which supports a human check. The design may change when the check happens, never whether the user can stop an action. Chosen without user review.
- Assumption: actions go through the macOS Accessibility permission Wield already requests. Whether more permission, such as posting input events, is needed is a design question. Chosen without user review.
- Assumption: actions apply to what the user pointed at and its app. Control of arbitrary other apps, or without pointing, is out of scope for the first version. Chosen without user review.
- Assumption: every connection type should be able to drive actions if its model can. Whether API-only and text-only command connections need a different path is a design question. Chosen without user review.
- Assumption: no doc and code conflict was found that blocks this task. README and `AGENTS.md` describe read-only behavior, and the code matches.

## PRD

See `3-prd.md`.
