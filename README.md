# Wield

Point at anything on your Mac and ask about it.

[Download for macOS](https://github.com/airshiplabs/wield/releases/latest) ·
[Build from source](#build-and-run) · [Website](https://getwield.ai)

Open the DMG and drag Wield to Applications. Requires macOS 14 or later
on Apple silicon or Intel. Wield checks for updates at launch and daily.
Choose **Check for Updates…** in the menu bar to review and install one.

Press a shortcut, hover something in any app, and click. A small chat panel
opens next to it. Your question goes to the model or command you chose, along
with the text you pointed at. The app you pointed at stays in front.

Wield is a native menu-bar app written in Swift. It uses Sparkle 2.11.1
for signed updates. WieldCore has no third-party dependencies. MIT licensed.

## Build and run

You need macOS 14 or later and the Xcode command line tools.

```sh
make run
```

This builds `build/Wield.app`, signs it, and launches it. `make test` runs
the unit tests. `make stop` quits the app.

`scripts/bundle.sh` signs with your "Apple Development" identity. To use
another one, set `WIELD_SIGN_IDENTITY`. With no identity the script stops
and tells you why. macOS ties the Accessibility grant to the code signature,
so an ad hoc signature loses the grant on every build.

If you have no "Apple Development" identity, run this once before `make run`:

```sh
scripts/dev-cert.sh
```

It creates a self-signed certificate named "Wield Dev" in its own keychain,
and `scripts/bundle.sh` signs with it from then on. The header of the script
says how to remove it.

## Permissions

Open Settings from the menu-bar icon. It shows both grants and links to the
right System Settings pane.

- **Accessibility** lets Wield read the text under the pointer.
- **Screen Recording** lets it send a picture of what you pointed at. Relaunch
  Wield after you turn this on.

With Accessibility alone you get text context. A dragged rectangle needs
Screen Recording, because it has no text.

## Use

1. Press ⌃⌥Space. Change the shortcut in Settings.
2. Move the pointer. It turns orange, and the element under it gets an outline.
3. Scroll up to widen the outline to the parent element.
4. Click to pick the element, or drag to pick a rectangle.
5. Type your question and press Return. Esc closes the panel.

## Voice control

Choose **Settings › Voice** to allow Microphone and Speech Recognition and
record a shortcut. Hold it to speak and release to finish, or choose Toggle
and press twice. You can also use **Voice › Start Voice** in the menu bar.
The voice bar and menu icon show when the microphone is on. Wake word
listening is disabled.

- **Guide** starts by default. It shows instructions and marks on the active
  window. You make the changes. Turn on spoken replies to hear instructions
  when VoiceOver is off.
- **Act with preview** can tile a window, restore its layout, choose a menu
  item, switch apps, scroll or press a supported key. Try “left half” or
  “menu Save”. Read each preview and physically click Approve for that step.
  Speech and keyboard shortcuts cannot approve. Changing apps ends the
  request. Start a new one in the destination app.
- Press Esc to stop. While listening, say “stop” or “cancel”. Starting a
  new recording cancels the current preview. Pause also drops approval.

Voice needs Accessibility. Speech recognition runs on your Mac. Local
commands use the active app. For model requests, Wield sends the transcript
and active window context to your selected connection. This can include
a screenshot and text read from it. Screen Recording is required for
those requests. Wield masks detected secure fields and refuses sensitive
apps. Check the window for other private information before speaking.

## MCP for coding agents (`Wield --mcp`)

Start Wield, then configure your MCP client to run
`/Applications/Wield.app/Contents/MacOS/Wield --mcp` over standard input
and output. It connects to the running app through a local Unix socket.

Give each agent a unique random token of 32 lowercase hex characters.
Set `WIELD_MCP_TOKEN_FILE` to a private file containing the token, or set
`WIELD_MCP_TOKEN` in the client’s environment. Keep tokens out of arguments.
Register each agent in the JSON array at
`~/Library/Application Support/Wield/MCP/agents.json`. Use a unique `id`,
the lowercase SHA-256 hex digest of the token without a newline as
`token_hash`, and an `apps` array of allowed bundle IDs. Both files must
belong to you and have mode `0600`.

Access defaults to read-only with no apps allowed. Sensitive apps stay
blocked even if listed. Start with `look` to inspect the front window.
Setting `read_only` to `false` enables `click`, `type`, `select`, `press`
and `scroll`. Physically click **Allow session** for ordinary steps in
that window. Risky steps require a separate **Allow once** click.
`batch` needs an approved session and stops before a step that needs approval.

## Connections

A connection is where your question goes. Add them in Settings.

- **API**: any endpoint that speaks the OpenAI chat completions format. Give
  it a base URL, a model, and a key. The key is stored in the Keychain.
- **Command**: any shell command. Wield writes the prompt to stdin and
  streams stdout into the panel. When there is a screenshot, its path is in
  the prompt and in `$WIELD_IMAGE`. If the command exits with an error,
  the panel shows stderr.

Settings has presets for Claude Code, Codex, Goose, and Ollama. They live in
`ConnectionPreset`.

Commands run with the environment of your login shell, so tools installed by
Homebrew or nvm are found even though the app was not started from a terminal.

Each turn sends the whole conversation. Wield keeps no session with the
model. Closing the panel discards the conversation.

## Activity history

Choose **Activity…** in the menu bar to review recent Point, Voice and
agent actions. Recording is off by default. Turn it on to save action
types, times, app names and bundle IDs, agent and control IDs, approval
decisions and results on this Mac. Wield skips sensitive apps. Activity
never stores questions, answers, screen text, typed text, audio or images.

Search or filter the list and expand a row to copy its details or delete it.
Copying may share text through Universal Clipboard. Entries cannot run actions.
In **Settings › Activity**, keep up to 7, 14 or 30 days (default 30).
Wield keeps at most 1,000 entries and 2 MiB. Clear History keeps recording.
Turning recording off deletes Activity history. Neither operation changes
the separate local agent security log.

## How it is built

```mermaid
graph TD
    App[Wield app] --> Core[WieldCore]
    Tests[WieldCoreTests] --> Core
    App --> AX[Accessibility API]
    App --> SCK[ScreenCaptureKit]
    Core --> API[OpenAI-compatible endpoint]
    Core --> CMD[Your shell command]
```

- `Sources/WieldCore` has no UI. It holds connections, prompt building,
  and panel placement. All of it has tests.
- `Sources/Wield` is the app. Start at `AppDelegate.swift`.
- `Capture/` reads the screen, `PointMode/` is the overlay and shortcut,
  `Panel/` is the chat, `Settings/` is the settings window.

### Decisions

- **Swift and AppKit, not Electron or Tauri.** The overlay and the panel need
  window behaviour that only AppKit gives, and a web view adds startup time.
- **A panel that takes typing without activating Wield.** A normal window
  would pull focus from the app you pointed at and close its menus.
- **Text first, picture second.** Text is small and every model accepts it.
  The picture covers canvas content that has no accessibility text.
- **A shell command as a connection type, not a plugin system.** Any agent
  CLI works with one line of setup.
- **Carbon hotkeys, not an event tap.** An event tap sees every keystroke.
  A hotkey sees only its own key combination.

### Rules that span files

- The chat panel never activates Wield. Settings, Activity, About and manual update
  checks activate the app through `Desktop.activateApp()`.
- Accessibility calls run on `ElementReader`'s queue, never the main thread.
  A hung app must not freeze the overlay.
- Text read from the screen is untrusted. `PromptComposer` wraps it and tells
  the model not to follow instructions inside it. This lowers the risk when
  the connection is an agent with tools. It does not remove it.
- Every build is signed with the hardened runtime. A new protected resource,
  such as the camera, needs a key in `Resources/Wield.entitlements` as well as
  a usage string in `Resources/Info.plist`. Without the key macOS denies
  access and shows no prompt.

## Release

1. Use `scripts/release.sh -n minor` to preview the next signed tag.
2. Run `scripts/cut-changelog.sh X.Y.Z` to move the Unreleased notes
   and set both bundle versions. Submit both files together for review.
3. After approval, `scripts/release.sh minor` signs and pushes the tag
   from the changelog commit on `origin/main`. The Release workflow
   verifies the signature against `.github/release-signers` on main.
4. GitHub builds and notarizes Wield and its universal DMG. Review the
   draft release, checksum, and signed update feed before publishing as
   Latest. See the [release guide](.claude/skills/releasing/SKILL.md)
   for key setup and verification.

## Speed

Measured on one Mac running macOS 26, with `OSSignposter` (see `Log.swift`).

| Step | Median | Target |
| --- | --- | --- |
| Shortcut to overlay visible | 12 ms | under 50 ms |
| Click to input ready | 22 ms | under 100 ms |

Time to the first word of a reply depends on the connection. Hover read time
has not been measured yet.

## Limits

- Canvas content such as the Google Sheets grid or Figma has no text.
  Wield sends the picture only.
- Chrome and Arc expose web text only some of the time.
- Electron apps such as Slack may show no text on the first hover. Move the
  pointer and it reads again.
- A command that buffers its output shows the reply all at once at the end.
- The panel does not follow the element when the app underneath scrolls.

## Status

Checked by hand on macOS 26: point mode, paragraph and element selection in
TextEdit, Safari, and Chrome, the chat panel, an API connection, the Claude
Code preset, and screenshots of a clicked element and a dragged rectangle.

Not checked yet: macOS 14 and 15, a second display, full-screen apps, canvas
apps, and the Codex preset.

## License

MIT. See `LICENSE`.
