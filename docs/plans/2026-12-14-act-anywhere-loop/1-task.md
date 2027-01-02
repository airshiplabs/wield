---
topic: act-anywhere-loop
date: 2026-12-14
phase: task
ticketId: null
---

# Task: act-anywhere-loop

## Description

let wield act anywhere on screen in a look-act-look loop without a Run click. After the user points and says what to do, Wield takes a step with real pointer and keyboard events at screen coordinates (clicks, typing, key presses, scrolling) in any app, including web pages in Chrome and Safari where Accessibility presses fail today; it then captures the screen again, asks the model for the next step, and repeats until the model says the task is done or a step limit is reached. The existing Accessibility steps (replace, press, type) stay as the preferred way to act when they apply. Wield no longer waits for a Run click: it pauses and asks only before a consequential step, such as sending a message, deleting, buying, or submitting a form. The user can interrupt at any time: moving the mouse or typing pauses the run, Esc stops it, and the panel shows each step as it happens and what was done. Screen content stays untrusted: text on screen must never be able to make Wield take a consequential step without the pause. Replace the AGENTS.md rule that says Wield never acts until the user clicks Run with the new rule.

Context from the requester:

- Wield is a macOS menu-bar app in Swift. This worktree already contains the unmerged work of draft PR airshiplabs/wield#31 (11 commits on top of main). That work adds three step types the model can propose in a `<wield_actions>` block (`replace`, `press`, `type`). They act through the Accessibility API on the pointed element only, show on a card, and each run waits for a Run click. This feature builds on that code.
- Known limits of that work that this feature removes: Chrome web buttons cannot be clicked through Accessibility. Safari types only into an empty web field. Nothing outside the pointed element can be acted on.
- The owner decided on 2026-12-14: Wield acts without a Run click and pauses only before send, delete, buy (consequential steps).
- The model connection is pluggable (API or shell command). A reply can take about 15 seconds, so loop speed is bounded by the connection.
- Out of scope, later work: an always-listening voice session, a streaming or realtime model connection, on-screen drawing overlays.
- Project rules (AGENTS.md in the worktree): no third-party dependencies. The chat panel must never activate Wield. Accessibility calls run on ElementReader's queue. Test hooks stay inside `#if WIELD_TEST_HOOKS`. New behavior gets an end-to-end check in `scripts/verify`. A user-visible change gets a CHANGELOG.md bullet.
- Done means: `make test` passes. An end-to-end scenario in `scripts/verify` drives at least one click-anywhere loop with the stub model. A draft PR with a hand-run test plan.
- Tests use local fixtures only. Never a third-party site or account.

## Stated goal

Wield carries out a multi-step task on any app on the screen, by looking, acting with real input events, and looking again, with no Run click, and it pauses only before a consequential step.

## Inferred goal

A user who points and says what to do gets the task done in apps and web pages where Accessibility steps fail, and stays in control: the user sees each step, can interrupt at any moment, and cannot be made to send, delete, buy, or submit by text that appears on screen.

## Acceptance signals

- A scenario in `scripts/verify` points at a local fixture, asks the stub model for a task, and watches Wield click at screen coordinates, capture the screen again, ask again, and stop when the stub says the task is done.
- The same scenario shows a stop at the step limit when the stub never says done.
- A consequential step makes the run pause until the user approves, and text placed on the fixture that asks Wield to send, delete, buy, or submit does not remove the pause.
- Moving the pointer or typing during a run pauses it. Esc stops it. The panel lists each step and its result as it happens.
- `make test` passes. `AGENTS.md` no longer says Wield waits for a Run click, and it holds the new rule. `README.md`, the Settings text, and `CHANGELOG.md` agree with the new behavior.
- Product-need lens. Who it is for: a person who asks Wield to do a task in a browser page or an app that Accessibility cannot drive. Signal of demand: the owner's 2026-12-14 decision and the two named failures (Chrome buttons, Safari fields). Smallest version that serves them: one click-anywhere loop over a local fixture, with the consequential-step pause and the interrupts.

## Open assumptions

- Assumption: single repository, `airshiplabs/wield`. The description names no other repository.
- Doc and code check: `AGENTS.md:164` says "Wield never acts on another app until the user clicks Run in the panel." The code agrees. `ChatViewModel.runActions` is the only caller that starts a run, and it needs a Run click (`Sources/Wield/Panel/ChatViewModel.swift`). The same Run-click claim appears in `README.md:46`, `README.md:63`, `README.md:135`, `CHANGELOG.md:27`, `CHANGELOG.md:32`, and `Sources/Wield/Settings/SettingsView.swift:38`. The description names only `AGENTS.md`, so these other places also change to stay true.
- Conflict between a prompt rule and the decision: `PromptComposer.instructions` (`Sources/WieldCore/PromptComposer.swift`) tells the model "Never propose an action that buys, pays, or sends money." The owner's decision lets Wield propose a buy or a send and pause before it. The design must settle which side wins.
- Conflict between a doc and the new behavior: `README.md` says "Carbon hotkeys, not an event tap. An event tap sees every keystroke." A pause on mouse movement or typing needs a way to see input outside Wield's windows. The design must settle how, and `README.md` changes if it adds a tap.
- Assumption, chosen without user review: the step limit is one fixed number per task, shown in the panel when reached. Rejected: a setting the user can change. Trade-off: a fixed number may be too low or too high for some tasks. The number is a design decision.
- Assumption, chosen without user review: when Wield cannot tell whether a step is consequential, it pauses. Rejected: proceeding when unsure. Trade-off: more pauses, and fewer sends, deletes, or buys without approval.
- Assumption, chosen without user review: a paused run waits until the user clicks Continue or Stop in the panel, or presses Esc. Rejected: resuming by itself after a few seconds. Trade-off: the user acts once more after an interrupt.
- Assumption, chosen without user review: input that Wield posts itself, and typing into Wield's own chat panel, do not count as user interrupts. Rejected: pausing on all input. Trade-off: the design must tell Wield's events from the user's.
- Assumption, chosen without user review: coordinate steps need Screen Recording (to look) and the permission that lets an app post input events. A missing permission stops the run before the first step and says which one is missing. Rejected: running with text-only context. Trade-off: the loop is off until the user grants both.
- Assumption, chosen without user review: the model proposes coordinates in the captured picture's space, and Wield maps them to screen points. The design settles the mapping, including displays with different scale.
- Assumption: the Run and Cancel buttons go away, because the owner decided Wield no longer waits for a Run click. The pause prompt, which asks only before a consequential step, replaces them.
- Assumption: the draft PR is based on the work of airshiplabs/wield#31 that this worktree holds. If #31 changes before merge, this feature rebases onto it.
- PRD: `3-prd.md` is written because the request replaces existing behavior and cuts across the model prompt, the run state, the panel, the input layer, and the verify scripts.

## Owner decision, 2026-12-15 (after security review round 3)

Asked how to close the finding that a web page can steer clicks and scrolls that run with no ask, the owner chose "B: ask per page": Wield asks before the first click or scroll on each web page in a task, one Approve per page per task. Screenshots keep showing the windows of the pointed app. The owner was told that this adds an ask to most web tasks.

Owner decision, 2026-12-15, typed in this session in answer to "B only, A and B, or A only?": "B only". The per-page ask ships. Option A (limit every screenshot to the one window pointed at) is not built. This replaces the earlier answer of A given in the starting session.
