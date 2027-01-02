---
topic: act-anywhere-loop
date: 2026-12-14
phase: questions
---

# Research Questions: act-anywhere-loop

## Codebase context

- Scope: `Sources/Wield` (AppKit and SwiftUI app: `Capture/`, `Panel/`, `PointMode/`, `TestHooks/`, `Permissions.swift`, `Trace.swift`, `AppDelegate.swift`), `Sources/WieldCore` (logic with no UI: `Actions.swift`, `PromptComposer.swift`, `Connections/`, `ScreenGeometry.swift`), `Sources/WieldFixture`, `Sources/WieldE2E`, `Tests/WieldCoreTests`, `Tests/EndToEnd`, `scripts/verify`, and the docs `AGENTS.md`, `README.md`, `CHANGELOG.md`.
- Vocabulary:
  - A step is one `ActionStep` value (`replace`, `press`, or `type`).
  - A run is one `ActionRun` value: a list of steps and the phase of the list.
  - The scope is the `ActionScope` value that says what the pointed element lets Wield do.
  - A reply is one model answer, as text, delivered by a `Connection`.
  - A stub is the fake model in `scripts/verify/stub-model.py` or `scripts/verify/stub-command.sh`.
  - A test hook is code inside `#if WIELD_TEST_HOOKS`.
  - The reader queue is the dispatch queue inside `ElementReader`.

## Topology

1. Where do real pointer and keyboard events get created and posted in this codebase? Name each file, the event APIs it calls, whether the code compiles outside `#if WIELD_TEST_HOOKS`, and which permission each API needs.
2. How does `Screenshotter.capturePNG(ofTopLeftRect:)` choose the display, the windows to exclude, the output size, and the coordinate space? Which callers use it, and at what point of a send does each call it?
3. How do coordinates travel between the screen, the overlay, the captured picture, and the AX frames? Name the types and conversions in `ScreenGeometry` and the callers that use top-left versus AppKit bottom-left points.
4. How does the app observe pointer or keyboard input that happens outside its own windows? List each mechanism now in use (hotkeys, event monitors, taps, polling), what it sees, and what it registers and unregisters.

## Data flow

5. How does a model reply become a list of `ActionStep` values? Trace `ActionReply.visibleText` and `ActionReply.steps`, the checks each step kind gets, the limits on count and size, and every `ActionReplyError` case.
6. What does one request to a `Connection` contain? Trace `ChatViewModel.send` through `ChatRequest`, `PromptComposer.systemPrompt`, and `PromptComposer.transcript`. State how earlier messages, run results (`ActionRun.historyNote`), and the screenshot reach an API connection and a command connection.
7. What states can an `ActionRun` hold, which calls move it between states, and which of those transitions need input from the user? Trace `ChatViewModel.runActions`, `stop`, `nextChunk`, `runChunkEnded`, and `ActionRun.needsSecondApproval`.
8. How does `ElementReader.run` execute a step on the reader queue, check for cancellation between steps, and report each result back to the main actor? Name the log lines and `Trace` events that a run writes.

## Constraints

9. How do `PromptComposer` and `ActionReply` treat text that came from the screen? List each place that text enters a prompt, how tags in that text get escaped, and each rule that tells the model what to propose or never propose.
10. Which permissions does the code check (`Permissions`, `AXIsProcessTrusted`, `CGPreflightScreenCaptureAccess`), where does each check run, what happens when one is missing, and where do Settings and the README describe the grants?
11. How do `ChatPanel` and `ChatView` stay out of the way of the app underneath (`nonactivatingPanel`, `canBecomeKey`, focus requests, Esc handling)? Which parts render a step card, a step state, a Stop control, and the run summary?

## Conventions

12. How do `scripts/verify/app.py` scenarios drive the app (`harness.py`, `with-desktop`, `wieldctl`, the control socket commands in `AppDelegate.swift`, `InputSynthesizer`)? State how a scenario reads panel state, how it checks a fixture, what the stub model returns for each request, and whether a stub can return a different scripted reply per request.
13. What test framework, file layout, and naming do `Tests/WieldCoreTests` use, and what do `ActionTests.swift` and `PromptAndTextTests.swift` cover? How do `Tests/EndToEnd/fixture.html` and `Sources/WieldFixture/main.swift` expose known content, and what can a user click, type into, or scroll there?

## Reference points

14. What existing code already waits on a cancelable task, a timeout, or a poll loop with a fixed count (for example `focusPollCount` and `focusPollInterval` in `ElementReader`, the hover ticket, `Stopwatch`)? Where, and how does each report a timeout?
15. Which documents state when Wield acts on another app (`AGENTS.md`, `README.md`, `CHANGELOG.md`, `Sources/Wield/Settings/SettingsView.swift`, `PromptComposer.instructions`)? Give each file, line, and the exact claim.
