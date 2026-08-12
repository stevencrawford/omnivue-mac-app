# Omnivue Status App (macOS)

A native macOS menu bar companion for [Omnivue](https://github.com/stevencrawford/omnivue),
the local AI session manager. It keeps an eye on your Omnivue server, lets you
start/restart it, jumps into sessions, and surfaces incoming questions and
task-complete events as native notifications.

Built with Swift + SwiftUI `MenuBarExtra` (macOS 13+). Clicking the status bar
item opens a small popover window (`.menuBarExtraStyle(.window)`) with custom
content, rather than a native menu. The omnivue Go binary is embedded in the
`.app` bundle, so the companion is self-contained.

## Features

- **Server status at a glance** — menu bar dot shows whether Omnivue is running.
- **Server control** — Start (launches the embedded binary detached), Restart,
  Stop, Open in Browser.
- **Sessions** — Active sessions and a Recent list (last 5 by default); click to
  open the session deep link in your browser.
- **Notifications** — native macOS notifications for incoming questions,
  permission requests, and task completions. Clicking a notification opens the
  session and marks it read.
- **Settings** — server port, launch at login, notifications
  on/off.
- **Updates** — "Check for updates" runs the embedded binary's
  `omnivue upgrade --check`; when a newer release exists an "Upgrade to vX"
  row appears. Confirming replaces the binary in place and restarts a running
  server so the new version takes effect.

## Requirements

- macOS 13 or newer.
- An arm64 or x86_64 Mac.
- To run the unit tests you need a full Xcode install (the Command Line Tools
  alone do not ship the XCTest framework).

## Build & package

The omnivue binary to embed is resolved in this order:

1. `$OMNIVUE_BIN` — explicit path to a prebuilt binary.
2. A sibling checkout at `../omnivue` — built from source via `go build`.
3. The latest omnivue [GitHub release](https://github.com/stevencrawford/omnivue/releases)
   for your architecture.

```sh
# Build the .app bundle into dist/
make app

# Swift build only
make build

# Unit tests (requires Xcode)
make test
```

The packaged app lives at `dist/Omnivue Status App.app`. Copy it to
`/Applications` (or wherever you like) and run it. First launch registers the
menu bar item; the app has no Dock icon (`LSUIElement`).

## Usage

- Click the menu bar icon to open the popover window. The dot is green when the
  server is running.
- **Start Omnivue** launches the embedded server on the configured port
  (default `6275`). A server already running on that port (e.g. started from the
  CLI) is reused.
- **Open in Browser** / clicking a session opens the web UI, deep-linking to the
  selected session (`/#/session/<id>`).
- **Notifications** respect the omnivue server's own notification settings
  (`GET /_/api/notifications/settings`) — enabled kinds and quiet hours — so you
  configure them in one place. Toggle notifications on/off from the menu; the
  change is pushed back to the server.
- Quitting the menu bar app does **not** stop the server.

## Configuration

Preferences live in `UserDefaults` under the `omnivue-` prefix:

| Key | Default | Purpose |
|-----|---------|---------|
| `omnivue-port` | `6275` | Server port to probe / start |
| `omnivue-launch-at-login` | off | Register as a login item (`SMAppService`) |
| `omnivue-recent-count` | `5` | Number of recent sessions shown |

## Architecture

```
Sources/OmnivueStatusBarCore/   SwiftPM library (no SwiftUI)
  Models.swift                  Status / Session / Notification types
  APIClient.swift               Typed client for the /_/api/* endpoints
  SSEClient.swift               Minimal Server-Sent Events consumer (/ _/events)
  QuietHours.swift              Mirrors the server's quiet-hours policy
  DeepLink.swift                Session deep-link URL builder
  SettingsStore.swift           UserDefaults-backed preferences
  DeliveredStore.swift          Notification dedupe across reconnects
  ServerProcess.swift           Detached launch of the embedded omnivue binary
  UpgradeClient.swift           Runs `omnivue upgrade --check` / `upgrade`
Sources/OmnivueStatusBar/       SwiftUI executable (MenuBarExtra, .window style)
  App.swift                     App + MenuBarExtra scene
  AppState.swift                Observable server state, polling, SSE handling
  NotificationService.swift     UNUserNotificationCenter delivery + click handling
  MenuView.swift                Menu contents
scripts/
  fetch-omnivue-bin.sh          Three-tier binary resolution
  build-app.sh                  Release build + .app assembly + ad-hoc codesign
  make-icon.swift               One-off AppIcon.png/.icns generator from app_icon.svg
```

The app talks only to the omnivue HTTP API — it never reads the omnivue
databases directly. A probe of `GET /_/api/status` (200 + non-empty `version`)
mirrors the CLI's own server detection, so the companion never mistakes a
foreign process for Omnivue.

## License

MIT
