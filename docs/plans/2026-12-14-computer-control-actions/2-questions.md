---
topic: computer-control-actions
date: 2026-12-14
phase: questions
---

# Research Questions: computer-control-actions

## Codebase context

- Scope: `Sources/Wield` (AppKit and SwiftUI app: `Capture/`, `Panel/`, `PointMode/`, `Settings/`, `AppDelegate.swift`, `Permissions.swift`), `Sources/WieldCore` (logic with no UI: `Connections/`, `Models.swift`, `PromptComposer.swift`), `Tests/WieldCoreTests`, `Resources/` (entitlements and Info.plist), `scripts/bundle.sh`, `README.md`, `AGENTS.md`, `CHANGELOG.md`.
- Vocabulary: a "selection" is the `Selection` value produced when the user clicks or drags in the overlay. A "target" is a `HoverTarget`, which wraps an `AXUIElement`. A "connection" is a `Connection` implementation. A "reply event" is a `ReplyEvent`. A "turn" is one user message and the streamed reply to it.

## Topology

- What path does a `Selection` take from `PointModeController.overlayClicked` and `overlayDragged` to `ChatViewModel`, and which fields of `HoverTarget` survive past `PointContext` creation?
- Which code paths, if any, call `AXUIElementSetAttributeValue`, `AXUIElementPerformAction`, `CGEvent`, or `NSPasteboard`, and what do they do?
- How does each `Connection` implementation (`OpenAICompatibleConnection`, `CommandConnection`) produce `ReplyEvent` values, and which event kinds exist after `OutputDecoder` handles the `text`, `claudeStreamJSON`, and `gooseStreamJSON` formats?
- Which module, `Wield` or `WieldCore`, owns each of these: prompt text, reply decoding, element reading, chat state?

## Conventions

- What test framework and naming convention do the files in `Tests/WieldCoreTests` use, and how do they fake a `Connection` or a process?
- How does the code report errors to the user (`ChatViewModel.errorText`, `ConnectionError`, `Log`), and where does it fail silently?
- How do `AGENTS.md` and `README.md` state the rules on threads, panel activation, and untrusted screen text, and where in the code is each rule enforced?
- What format does `CHANGELOG.md` use for entries under `## [Unreleased]`?

## Constraints

- What does `ElementReader` read from an element (attributes, parameterized attributes, ranges), and what happens for text areas, web content, and Electron apps?
- Which queue or thread does each `ElementReader` call run on, what messaging timeout applies, and how long does an `AXElementBox` stay valid after selection?
- What do `ChatPanel` and `ChatPanelController` do to key focus and to the frontmost app when the panel opens, takes typing, and closes?
- Which permissions, entitlements, and Info.plist keys does the app declare, how does `Permissions` check and request them, and how does `scripts/bundle.sh` sign the bundle?
- What does `PromptComposer` send to the model on each turn, and what does the model get back that the app currently reads?

## Reference points

- What existing code shows a long-running task that the user can stop (`ChatViewModel.stop`, `Run.cancel`), and how does it clean up?
- How does `ChatView` render a message, a streaming state, and an error, and does any view show state other than plain text?
