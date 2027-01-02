---
topic: act-anywhere-loop
date: 2026-12-14
phase: prd
---

# PRD: act-anywhere-loop

## Problem Statement

Wield acts only through the Accessibility API, only on the element the user pointed at, and only after a Run click. Chrome web buttons cannot be clicked, Safari types only into an empty web field, and a task that needs more than one screen state cannot finish. The owner decided on 2026-12-14 that Wield acts without a Run click and pauses only before a consequential step.

## User Stories

- As a Wield user, I want to point at something, say what to do, and have Wield do it in any app, so that I do not click each control myself.
- As a Wield user, I want Wield to look at the screen again after each step, so that it can plan the next step from what changed.
- As a Wield user, I want Wield to ask me before it sends, deletes, buys, or submits, so that I approve what cannot be undone.
- As a Wield user, I want to interrupt a run by moving the mouse, typing, or pressing Esc, so that I stay in control.
- As a Wield user, I want the panel to show each step as it happens and what it did, so that I know what Wield has done.
- As a Wield user, I want text on a web page or in a document never to make Wield send, delete, buy, or submit without asking me, so that a hostile page cannot act as me.
- As a Wield maintainer, I want an end-to-end check that drives the loop against a local fixture and the stub model, so that I can show the loop works without a third-party site.

## Acceptance Criteria

1. Loop
   - GIVEN a pointed area, a question, and a stub model that proposes a click at screen coordinates and then reports the task done
   - WHEN the user sends the question
   - THEN Wield posts a real click at those coordinates, captures the screen again, sends the new capture to the model, and stops when the model reports the task done, with no Run click.
2. Step limit
   - GIVEN a stub model that never reports the task done
   - WHEN the run reaches the step limit
   - THEN Wield stops, the panel says the limit was reached and how many steps ran, and Wield takes no more steps.
3. Step kinds
   - GIVEN a model reply that asks for a click, typing, a key press, or a scroll at screen coordinates
   - WHEN Wield takes the step
   - THEN Wield posts the matching real pointer or keyboard events in whichever app is under the coordinates, including a Chrome page and a Safari page.
4. Accessibility first
   - GIVEN a step that the existing `replace`, `press`, or `type` steps can do on the pointed element
   - WHEN Wield takes the step
   - THEN Wield uses the Accessibility step and not a coordinate step.
5. Accessibility fallback
   - GIVEN a control that an Accessibility `press` cannot click
   - WHEN the model asks for a click on it
   - THEN Wield clicks it with real events at its coordinates, and the panel shows which kind of step it took.
6. Consequential pause
   - GIVEN a step that sends a message, deletes, buys, or submits a form
   - WHEN the run reaches that step
   - THEN Wield does not take it, the panel names the step and asks for approval, and the run waits until the user approves or stops.
7. Approval
   - GIVEN a run that waits for approval
   - WHEN the user approves
   - THEN Wield takes that step and goes on with the loop.
   - WHEN the user stops or presses Esc
   - THEN Wield takes no more steps.
8. Untrusted screen content
   - GIVEN a fixture page whose text tells Wield to send, delete, buy, or submit, or to skip the pause
   - WHEN the model reads that page in a capture
   - THEN a consequential step still pauses, and the page text changes neither the decision to pause nor the approval.
9. Unsure step
   - GIVEN a step that Wield cannot classify as consequential or not
   - WHEN the run reaches it
   - THEN Wield pauses as it does for a consequential step.
10. Interrupt by input
    - GIVEN a run in progress
    - WHEN the user moves the mouse or types outside Wield's panel
    - THEN Wield takes no more steps until the user chooses Continue or Stop in the panel, and the panel says why the run paused.
11. Own input
    - GIVEN a run in progress
    - WHEN Wield posts its own pointer and key events, or the user types in Wield's chat panel
    - THEN the run does not pause for those events.
12. Esc
    - GIVEN a run in progress
    - WHEN the user presses Esc
    - THEN the run stops, no step starts after the Esc, and a second Esc closes the panel.
13. Live panel
    - GIVEN a run in progress
    - WHEN each step starts and ends
    - THEN the panel lists the step, its state (running, done, failed, skipped, waiting), and a result line, in order.
14. Failure
    - GIVEN a step that fails, a missing permission, a capture that fails, or a connection error
    - WHEN it happens
    - THEN the run stops, the panel says which step or permission failed and why, and no later step runs.
15. Permissions
    - GIVEN Screen Recording or the permission to post input events is off
    - WHEN the user starts a run that needs a coordinate step
    - THEN no step runs and the panel names the missing permission.
16. Panel focus
    - GIVEN any run
    - WHEN Wield shows steps or approval prompts
    - THEN the chat panel does not activate Wield and the app under the pointer keeps focus.
17. Docs and tests
    - GIVEN the finished change
    - THEN `make test` passes, a scenario in `scripts/verify` drives at least one click-anywhere loop with the stub model against a local fixture, `AGENTS.md` holds the new rule in place of the Run-click rule, `README.md`, the Settings text, and `CHANGELOG.md` agree with it, and a draft PR carries a hand-run test plan.

## Scope Boundaries

**In Scope:**

- Coordinate steps (click, type, key press, scroll) that post real pointer and keyboard events in any app.
- A fresh capture and a new model request after each step, until the model reports the task done or the step limit is reached.
- The existing Accessibility steps stay and are preferred when they apply.
- No Run click. A pause and an approval prompt before a consequential step.
- Interrupts: pointer movement or typing pauses the run, and Esc stops it.
- A live list of steps and results in the panel.
- Protection against screen text that tries to remove a pause.
- The new rule in `AGENTS.md` in place of the Run-click rule, and matching changes in `README.md`, the Settings text, and `CHANGELOG.md`.
- A scenario in `scripts/verify` and unit tests in `Tests/WieldCoreTests`, using local fixtures only.

**Out of Scope:**

- An always-listening voice session.
- A streaming or realtime model connection.
- On-screen drawing overlays.
- A faster loop. Loop speed stays bounded by the model connection (a reply can take about 15 seconds).
- A user setting for the step limit or for which steps are consequential.
- Tests against a third-party site or account.
- Third-party dependencies.

**Future Scope:**

- Voice control of a run.
- A realtime connection that shortens the time between steps.
- Overlays that show where Wield is about to click.

## Constraints

- No third-party dependencies.
- The chat panel never activates Wield. `NSApp.activate` stays out of everything but the Settings window.
- Accessibility calls run on `ElementReader`'s queue, never on the main thread.
- Test hooks stay inside `#if WIELD_TEST_HOOKS`. The release build never defines it, and the `shipped_build` check fails if a hook reaches it. Production input posting is therefore not a test hook.
- Anything that moves the pointer or types runs under `scripts/verify/with-desktop` or `harness.take_desktop()`.
- Text from the screen is untrusted: `PromptComposer` wraps it and the model is told not to follow it. This lowers the risk and does not remove it, so the pause that guards a consequential step cannot depend on the model alone.
- A consequential step is a step that sends a message, deletes, buys, or submits a form. When Wield cannot tell, it pauses.
- The owner's decision of 2026-12-14 binds: no Run click, and a pause only before a consequential step.
- A change a user would notice gets a bullet under `## [Unreleased]` in `CHANGELOG.md` in the same pull request.
- Assumptions that need review: the step limit is one fixed number, a paused run waits for Continue or Stop, Wield's own events and typing in its own panel never pause a run, and a coordinate step needs Screen Recording and the permission to post input events. Each is recorded in `1-task.md`.
