# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added

- Turn on Activity history to review recent Point, Voice and agent actions
  on this Mac. Search results, copy details or delete entries. Recording
  starts off. Choose 7, 14 or 30 days in Settings › Activity.

- MCP agents can request a masked window screenshot with numbered controls,
  read painted text with Vision, click a point or choose a menu command.
  Wield lists ambiguous matches and rechecks targets after approval.
- Connect Claude Code, Codex or Goose in Settings › Agents. Set up Cursor
  and custom clients manually, limit apps and access time, or revoke access.

- Use the Voice menu or a Hold-to-Talk or Toggle shortcut to ask about the
  active window. Guide shows where to look. Act previews each change and
  requires a physical click before it runs. Set permissions and spoken
  replies in Settings › Voice.
- Connect a local MCP client through `Wield --mcp`. Each agent needs its
  own token and a list of permitted apps. Access starts read-only.

### Changed

- Dictation now requires on-device speech recognition and stops when you
  lock your Mac, switch users or put it to sleep. Wield warns you when
  echo cancellation is unavailable.

### Fixed

- Point and region capture use the same masked window picture as Voice and MCP.
- MCP session approval stays limited to the window that was approved.
- MCP look keeps a session grant only when the captured window matches the approved window.
- Settings now uses a macOS toolbar, sizes the window for each pane and
  shows where to enter connection details and custom agent names.
- MCP point clicks now reach exposed controls when a click-through Dock
  window covers the screen. Wield still rejects clicks blocked by another window.
- Verification builds use their own macOS permission grants.
- Wield logs the reason when the local MCP listener fails to start.
- Wield accepts an action list only at the end of a reply.
- Command connections omit Wield's MCP and verification variables.
- About Wield now shows its full title and update button, including the
  available version.

### Security

- Sparkle 2.11.1 fixes memory safety issues in delta updates. Wield
  rejects installer package updates.
- Sparkle checks that you clicked a link in update notes before opening it.

## [0.1.0] - 2026-12-26

### Added

- Install Wield by dragging it from the disk image to Applications.
- See the installed version in About Wield or Settings. Wield checks for
  updates at launch and daily. Choose Check for Updates to install a signed update.
- Point mode: press ⌃⌥Space, hover anything on screen, and click to ask about
  it. Scroll up to widen the selection, or drag to pick a rectangle.
- A chat panel that opens next to what you pointed at and leaves the app
  underneath in front.
- The selection stays outlined while the chat panel is open.
- A shortcut for asking without pointing.
- Point mode starts with text you already selected highlighted, so one click
  asks about it.
- Speech input, with a toggle between typing and speaking.
- API connections for any endpoint that speaks the OpenAI chat completions
  format.
- Command connections that send the prompt to any shell command, with presets
  for Claude Code, Codex, Goose, and Ollama.
- The connection's provider and model shown in the chat box.
- A screenshot of what you pointed at, sent when Screen Recording is on.
- A download for Apple silicon and Intel Macs, signed and notarized.
- A SHA-256 checksum alongside the disk image.

### Changed

- Settings now shows “No connections yet.” when the connection list is empty.

### Fixed

- Wield skips password text and still reads ordinary text fields when
  macOS omits their optional subrole.
- Mixed-case and spaced prompt tags in screen text and window details are
  escaped, including tags with invisible characters or alternate angle brackets.
- Pointing at Wield’s Settings window no longer crashes the app.
- Screenshots leave out Wield’s overlay and chat panel even when they appear
  during capture.
- The connection menu example on getwield.ai fits narrow phone screens.
- Pointing at a bulleted list item now shows the item's text in the label
  instead of only the bullet.
- Pointing at text that wraps around inline code or a link now selects the
  whole paragraph or list item, so the outline matches what is sent.
- The chat panel now takes what you type right away. Sometimes, after dragging
  to pick a rectangle, its text field had no cursor and typing was lost.
- A dragged rectangle now starts where you pressed. On a slow or busy Mac it
  started a little way into the drag.
