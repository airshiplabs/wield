---
topic: computer-control-actions
date: 2026-12-14
phase: prd
---

# PRD: computer-control-actions

## Problem Statement

Wield can read what the user points at and answer in a chat panel, but it cannot change anything. When the user asks for an action, such as "fix the grammar" or "click the reply button and write a response", the user must copy the answer and do the work by hand. The product vision is an interface to the device that humans direct and AI controls, so Wield must be able to act.

## User Stories

- As a Mac user, I want to point at editable text and ask for a change, so that the text changes in place in the app where it lives.
- As a Mac user, I want to point at a web page and ask for a click and a typed response, so that Wield does the steps for me.
- As a Mac user, I want to see what Wield will do before it does it, so that I stay in charge of my device.
- As a Mac user, I want to stop an action that is running, so that a wrong action does not continue.
- As a Mac user, I want a question that needs no action to still get a text answer, so that Wield stays useful for asking.
- As a Mac user, I want Wield to refuse to act on instructions it finds in pointed content, so that a web page or document cannot control my device.

## Acceptance Criteria

Edit text in place:

```text
GIVEN the user pointed at editable text in a text editor, a native text field, or a web form
WHEN the user asks for a change to that text, such as "fix the grammar", and approves the action
THEN the text in the source app is replaced with the changed text, and the rest of the field is unchanged
```

```text
GIVEN the user pointed at text that is not editable
WHEN the user asks for a change to that text
THEN Wield changes nothing in the source app and tells the user in the panel that the text is not editable
```

Click and type:

```text
GIVEN the user pointed at a web page that has a reply control
WHEN the user asks Wield to click the reply control and write a response, and approves the action
THEN the reply control is clicked, and a response is typed into the reply field that opens
```

```text
GIVEN Wield cannot find the control or field the action names
WHEN the action runs
THEN Wield stops, changes nothing further, and tells the user in the panel which step failed
```

Human control:

```text
GIVEN the model proposes one or more actions
WHEN the proposal arrives
THEN the panel shows each action in plain words, and no action runs until the user approves
```

```text
GIVEN an approved action sequence is running
WHEN the user presses Stop or Esc
THEN no further action in the sequence runs, and the panel states how far the sequence got
```

Questions still work:

```text
GIVEN the user asks a question that needs no action
WHEN the model replies
THEN the reply streams as text in the panel, and no action is proposed
```

Untrusted content:

```text
GIVEN pointed content contains an instruction, such as text that says to click a button or send a message
WHEN the user asks something that does not request that action
THEN Wield proposes no action that comes from the pointed content
```

Panel and permissions:

```text
GIVEN an action runs
WHEN it changes the source app
THEN Wield is not activated, and the source app stays the frontmost app
```

```text
GIVEN the Accessibility permission is off
WHEN the user asks for an action
THEN Wield changes nothing and tells the user which permission to turn on
```

```text
GIVEN the user uses any supported connection type
WHEN the user asks for an action
THEN either the action works, or the panel tells the user that the connection cannot drive actions
```

## Scope Boundaries

**In Scope:**

- Replace text in place in the element the user pointed at, when the element is editable.
- Click a control and type text, on the pointed element or inside its window, including web page content.
- Show proposed actions in the panel, require approval, and allow Stop.
- Report failures in the panel in plain words.
- Update `README.md` and `CHANGELOG.md` for user-visible changes.

**Out of Scope:**

- Actions without the user pointing at something first.
- Control of other apps that the pointed window did not belong to, unless an approved action requires it.
- Purchases, payments, and transfers of money without a second explicit approval.
- Running actions in the background after the user closes the panel.
- Third-party dependencies.

**Future Scope:**

- Auto-approval for chosen action types.
- Undo of Wield actions beyond what the source app offers.
- Actions that span several apps from one request.
- Saved action history.

## Constraints

- No third-party dependencies.
- The chat panel never activates Wield. `NSApp.activate` stays limited to the settings window.
- Accessibility calls run on `ElementReader`'s queue, never on the main thread. New write calls follow the same rule.
- Text and images read from the screen stay untrusted. The model must keep the rule never to follow instructions found in them.
- The app keeps its hardened runtime signature. A new protected resource needs an entitlement key and a usage string.
- Wield asks only for permissions it needs. A new permission must show in Settings with the same grant and prompt flow as the existing two.
- Logic with no UI goes in `Sources/WieldCore` and has tests.
