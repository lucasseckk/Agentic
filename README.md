# Agentic

A Dynamic Island for macOS that sits in the notch and connects to the coding agents
running in your terminal (Claude Code, Codex or your own). Answer permission prompts,
check sessions and GitHub without leaving your workspace.

[Deutsche Version](README.de.md)

<p align="center">
  <img src="docs/images/island.png" alt="Agentic island showing a Claude permission request for git push" width="640">
</p>

## Features

- **Permission prompts at the notch:** Yes, No, Always allow, or No with a reason that
  goes back to the agent. Global shortcuts answer the oldest request.
- **Sessions at a glance:** every Claude and Codex session with project, status and the
  current action. A status pill in the collapsed island shows the most urgent state.
- **GitHub:** notifications, pull requests and issues via your local `gh` login.
- **Shelf:** drop files or links for quick access.
- **Home:** music controls (Spotify, Apple Music) and your calendar with meeting reminders.

## Build

Requires macOS 26 and Xcode with Swift 6.2 or newer.

```sh
swift build && swift test     # build and test
./scripts/build-app.sh        # create build/Agentic.app with agentic-bridge (release)
open build/Agentic.app
./scripts/install-app.sh      # install or update in /Applications and launch
```

## Connecting agents

Agents talk to the app's local socket through `agentic-bridge` (in
`Agentic.app/Contents/MacOS/`). Hooks for Claude Code and Codex are installed from the
settings with a preview and a backup. Protocol and examples:
[docs/protocol.md](docs/protocol.md). Manual tests without a real agent:
[docs/testing.md](docs/testing.md). The docs are in German.

## Security and privacy

Agentic runs locally only. There is **no telemetry**, no analytics and no server of its
own. The only network connections are:

- **`api.github.com`** for the GitHub tab, using the token of your local `gh` login.
  `gh` is only launched from `/opt/homebrew/bin` or `/usr/local/bin`, never via `PATH`.
- **Links you drop onto the shelf**, downloaded once without cookies (limit 500 MB).

The app runs without the App Sandbox on purpose: it writes hook files to `~/.claude` and
`~/.codex`, runs `gh`, controls Terminal and music apps via AppleScript and offers a
socket that agents reach from the terminal. Permission requests stay in memory only.
Permissions, stored data and retention are listed in detail in the
[German README](README.de.md#sicherheit-und-datenschutz).

Please report vulnerabilities as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE). This covers the entire repository, including the pixel figures, which
are drawn in code in `Sources/Agentic/Figures/`. Agentic uses no third-party image or
brand assets.
