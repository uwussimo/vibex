<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Vibex icon">
</p>

<h1 align="center">Vibex</h1>

<p align="center">
  The agentic development workspace for Mac:<br>
  <b>Claude Code · a live iOS Simulator · a browser · Git · your servers</b> in one window, with 58 MCP tools so the agent can see, tap and test what it builds.
</p>

<p align="center"><a href="https://vibex.cc/">vibex.cc</a> (English, Русский, Oʻzbekcha, Español, 简体中文) · free and open source under the <a href="LICENSE">MIT license</a></p>

Laid out like VS Code: an activity bar on the far left (Terminal, Simulator and Browser; Design and QA; Files and Git;
Skills, MCP and Servers; Usage and Settings at the bottom), a sidebar, the terminal as the main column, and one tabbed editor area on
the right. Closing a column's last tab closes the column; its activity bar button brings it back. Run lives in the
title bar.

- **Terminal**: real PTY terminals with tabs (SwiftTerm, Metal renderer), running your own login shell. Run Claude Code here.
- **Simulator**: the iOS Simulator rendered inside Vibex from CoreSimulator's framebuffer, in an iPhone frame. Click and drag to touch, scroll and pinch on the trackpad, type on the Mac's keyboard (⌘V pastes the clipboard). No Simulator.app window. Its editor tab appears when a device boots (from the header, Run or MCP) or from the activity bar.
- **Browser**: WebKit tabs in the editor area. Netflix plays here; your localhost previews open in their own tabs.
- **Explorer** (⇧⌘E): the project's files as a tree, like VS Code's, kept current as Claude adds and deletes files, with git-ignored ones dimmed. A click opens a file in a preview tab (the next click replaces it), a double click keeps it open. Code shows with line numbers, syntax highlighting and ⌘F, Markdown reads as a formatted page (with a Source view), images preview, and an open file reloads when it changes on disk.
- **Source Control**: changed files in the sidebar (⌃⇧G); a file's diff opens as an editor tab, side by side or inline, with syntax highlighting.
- **Skills**: the Claude Code skills loaded for this project and globally (⌃⇧K). Click one to read its SKILL.md as a formatted page, with its other files (scripts, references) a click away. Remove one (Undo puts it back) or browse skills.sh, preview any skill's SKILL.md before installing, and install with Project install or Global install, in the same layout `npx skills` uses.
- **Usage**: Claude Code and Codex usage at a glance (⌃⇧A, or AI Usage in the menu bar's bolt menu): the current 5-hour session, Codex limits, what your tokens are worth at API prices against your plan, what is running now, a 30-day trend, top models and projects, and a 13-week activity grid. Read from the local logs; nothing leaves your Mac. The session bar measures against a limit you set (or your largest earlier session), turns orange at 80% and red at 100%, and Vibex sends a notification at each.
- **Vibex Design** (⌘4): describe an app or site and Claude draws it on a canvas, screen by screen, in real device frames, before anyone builds it. Designs are JSON in `vibex-design/` in your project, so they can be reviewed and committed. Click a screen to talk about just that one; Build This hands the design to Claude Code to build, in a new terminal tab.
- **QA** (⌘5): Claude writes Maestro-style test flows for your app, runs them on every simulator in the Devices grid at once, and explains each failure with a screenshot of the step. It explores the app for bugs too, and fixes them in your code when you approve.
- **UI kit first in Vibex Design**: designing from scratch, Claude builds the project's kit before any page, with tokens, components, props and variants. Change the kit or the Style panel and every screen follows. Click any element to edit it, like Figma: text stays on that one use, style reaches every use unless you pick Only here. Layers reorder, duplicate, hide and delete, with undo.
- **Servers** (⌃⇧S): save your SSH servers and connect in a terminal tab with one click. Saved passwords and key passphrases stay in the Keychain, and each use needs Touch ID or your login password. Hosts and usernames are the only thing written to disk, and Claude can't read any of it.
- **MCP servers**: see the MCP servers Claude Code uses, for every project, for this one, and from plugins and claude.ai, each marked connected, needing sign-in, waiting for approval or failing (from `claude mcp list`), with Open Claude Code to fix it in `/mcp`. Remove them, browse featured servers (Playwright, GitHub, Sentry, Linear, Notion, Supabase…) or search the official MCP registry, and install with Project install or Global install. Vibex asks for any API key first and installs through `claude mcp add`, so Claude Code's own config stays the source of truth.
- **Devices**: several simulators side by side in one tab (a small phone, a large phone and an iPad in one click), each live and touchable. Run on All installs and launches the last app Claude built on every one, and Claude gets them all in one image with `simulator_screenshot_all`.
- **Before and after**: the simulator header's camera keeps each screenshot, every app launch from `vibex_run` adds one, and Claude can take labeled ones with `simulator_snapshot`. The Compare tab shows any two with a divider to drag across, or side by side, and copies the pair as one image for a PR.
- **Approval inbox**: when Claude Code in any tab is waiting for your approval or an answer, the tab gets an orange dot, the Terminal button a count, the menu bar bolt an orange dot and a "Waiting for You" list, and a notification goes out if you aren't looking. Clicking any of them jumps to that tab. Vibex adds async hooks for this to `~/.claude/settings.json` (backing it up first; your own hooks stay), and they do nothing outside Vibex. Turn them off or on in Settings › Get Started.
- **MCP**: a built-in server so Claude Code can see and drive the simulator and the browser.
- **Settings** (⌘,): Get Started checks every permission and tool and sets up everything it can with one button, so a fresh download is ready in a minute. Also Light, Dark or System appearance, open at login, terminal font size, whether new projects start Claude Code, slim simulators, and the MCP config.
- **Keep Awake**: keep the Mac up for 15 minutes to 8 hours, until a time, indefinitely, or only while Claude Code is working in any Vibex terminal. From Settings or the menu bar, where a cup shows while it's on. Optionally let the display sleep, or keep going with the lid closed (asks for your password, and is undone when Keep Awake stops or Vibex quits).
- **Light and Dark**: every surface, and the terminal, follows the appearance live.
- **Languages**: English, Russian, Uzbek, Spanish and Simplified Chinese. Follows your Mac (English when its language isn't one of these), or pick one in Settings › General.

<p align="center">
  <img src="docs/og.png" alt="Vibex: Stop being your agent’s eyes and hands. Claude Code runs the Trails app, taps Eagle Ridge, finds the Pay button past the screen edge, edits PermitView.swift and checks it on an iPhone SE: found, fixed and checked in 7.6 seconds.">
</p>

## Install

```sh
curl -fsSL https://vibex.cc/install.sh | sh
```

The script downloads the latest release, checks its SHA-256, installs Vibex to `/Applications` (quitting a running
copy first) and opens it. Downloads made with `curl` are not quarantined, so macOS lets the un-notarized app open.
Set `VIBEX_VERSION=1.0.0` to pin a version or `VIBEX_INSTALL_DIR` to install elsewhere.

Or download **Vibex-1.1.0.dmg** from [Releases](https://github.com/uwussimo/vibex/releases/latest) and drag Vibex to
Applications. Vibex is not notarized yet, so macOS blocks a DMG downloaded in a browser: click **Done**, then
**System Settings → Privacy & Security → Open Anyway** (or `xattr -d com.apple.quarantine ~/Downloads/Vibex-*.dmg`).

Vibex updates itself. It checks GitHub for a new release on every launch and every six hours. One found at
launch is offered right away with its release notes; otherwise a new version
installs when you quit (through the same installer, which verifies the download's SHA-256), or right away
with **Vibex → Restart to Update**. The installer's log is in `~/Library/Logs/Vibex/update.log`.

Open a project from a terminal with `vibex .` (or `vibex <folder>…`), like VS Code's `code`. The installer links
the command into the first writable folder on your PATH; with the DMG, use **Vibex → Install 'vibex' Command**.

Vibex bundles [simslim](https://github.com/MobAI-App/simslim) and [XcodeGen](https://github.com/yonaskolb/XcodeGen);
copies you install yourself take precedence.

You also need, and Vibex cannot bundle:

- **Xcode 26** with an iOS simulator runtime (Vibex uses its simulator frameworks).
- **Claude Code** (`npm install -g @anthropic-ai/claude-code`) to drive Vibex over MCP.

macOS 26 on Apple silicon or Intel (the app and its bundled tools are universal).

## Requirements

- macOS 26, Xcode 26 with at least one iOS simulator runtime
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- npm, to fetch [Untitled UI's free icons](https://www.untitledui.com/free-icons) at build time. Their license
  allows using them in apps but not redistributing them, so they aren't in the repo; `make` downloads them

## Build and run

```sh
make run        # generates Vibex.xcodeproj, builds Debug, launches the app
make test       # unit tests (Swift Testing)
make open       # open the project in Xcode
make icon       # re-render the app icon from web/public/icon-art.png
make release    # Release build with bundled tools, signed, packed as build/release/Vibex-<version>.dmg
```

The first time Xcode opens the project it asks to trust SwiftTerm's build plugin. Command-line builds pass
`-skipPackagePluginValidation` for the same reason.

## Projects

Vibex works like VS Code: one window per project folder. **File → Open Folder… (⌘O)**, **Open Recent**, or drop
a folder on the Dock icon. Each window keeps its own terminal tabs (starting in the folder), browser tabs,
simulator and layout, saved in `~/Library/Application Support/Vibex/Projects`. Open windows come back on relaunch,
and a welcome window lists recent projects when none are open.

## Run

Claude Code runs the project through Vibex's `vibex_run` MCP tool (or in a terminal tab with `terminal_run`),
with output in a Run terminal tab you can watch:

| Project | What `vibex_run` does |
| --- | --- |
| iOS (Xcode or XcodeGen) | Builds for the window's simulator, boots it if needed, installs and launches the app |
| macOS (Xcode or XcodeGen) | Builds and opens the app |
| `package.json` with `dev`/`start` | Starts the dev server and opens it in a Preview browser tab once it answers |
| Swift package, Cargo, Go, `make run` | Runs the command |

Stop it with `vibex_stop` or from the menu bar. Detection can be overridden with a `.vibex.json` in the project root:

```json
{ "run": { "kind": "web", "command": "pnpm dev", "url": "http://localhost:5173" } }
```

Kinds are `ios`, `macos`, `web` and `command`; Xcode kinds take `project`, `scheme` and an optional `prepare`
step such as `xcodegen generate`.

## Command palette

**⇧⌘P** searches every menu command (with its shortcut), open and recent projects, terminal and browser tabs,
and simulators. Type a URL to open it in a new tab, or start with `$` to run the rest in a new terminal tab.

## Slim simulators (simslim)

Vibex boots simulators through [simslim](https://github.com/MobAI-App/simslim) when it is installed. simslim
disables the background daemons a simulator does not need (Siri, Spotlight, iCloud sync, photo analysis…),
which cuts a simulator's memory roughly 4× and lets several run side by side. Install it with:

```sh
brew install mobai-app/tap/simslim
```

or use the leaf button in the simulator header, which runs that command in a terminal tab. The leaf shows the
selected device's state (filled = slim) and toggles it; the device picker shows the live memory footprint. Trade-offs:
Spotlight, push notifications, StoreKit and universal links stop working inside a slim simulator. Turn it off per
device with the leaf or globally with Simulator → Boot Slim.

## Signing

`project.yml` signs with a specific Apple Development certificate (by SHA-1 hash). That keeps the app's code
requirement stable, so the Accessibility grant survives rebuilds. Ad-hoc signing would invalidate it on every
build. If you change the certificate, run `tccutil reset Accessibility com.yusuf.vibex` and grant again.

## Permissions

None. Vibex talks to CoreSimulator directly, so it needs neither Accessibility nor Screen Recording.

## Using Vibex from Claude Code (MCP)

Vibex serves an MCP server on `http://127.0.0.1:5150/mcp` (next free port if 5150 is taken), guarded by a bearer
token, and registers itself with the Claude Code CLI at user scope on launch (`claude mcp get vibex` shows it).
It also installs a `vibex` skill in `~/.claude/skills/vibex` and keeps it current with each update, so Claude Code in
every project knows how to use the simulator, browser and terminal tools. Remove it in the Skills sidebar to opt out;
Settings › Get Started can put it back.
Every Claude Code session, including the ones in Vibex's terminal (which also gets `VIBEX_MCP_URL` and
`VIBEX_MCP_TOKEN`), can then drive the workstation:

- **Simulator**: `simulator_list/boot/shutdown/info`, `simulator_screenshot`, `simulator_describe` (accessibility
  tree with refs), `simulator_find`, `simulator_tap_element`, `simulator_tap/long_press/swipe/type/press_key/button`,
  `simulator_install_app/launch_app/terminate_app/list_apps/open_url/logs`.
- **Browser**: `browser_tabs/new_tab/close_tab/select_tab/navigate/back/forward/reload`, `browser_snapshot`
  (page tree with refs), `browser_click/type/press/scroll/text/screenshot/evaluate/console/requests/wait`.
- **Workspace**: `vibex_layout`, `vibex_focus`, `vibex_notify`, `terminal_run`, `terminal_tabs`.

**Projects:** Claude Code running in a project's terminal drives *that* project's window. Vibex finds the
calling process among each window's terminal shells by the connection's source port; other callers act on
the most recently focused window. With several projects open, results start with `[project: name]`, and
`vibex_projects` / `vibex_open_project` list and open them. `vibex_run`, `vibex_stop` and `vibex_run_status` drive
Run.

The title bar shows `mcp :5150` with a green dot while a client is active. Vibex → "Copy MCP Config" puts the
`claude mcp add` command and JSON on the clipboard; "Re-register MCP with Claude Code" rotates the token.
`skills/vibex/SKILL.md` teaches an agent the workflow.

## Keyboard

| Shortcut | Action |
| --- | --- |
| ⇧⌘P | Command palette |
| ⌘O / ⌘N / ⇧⌘W | Open folder / home folder window / close window |
| ⌘T / ⌘W | New / close tab in the focused pane |
| ⌘⇧[ / ⌘⇧] | Previous / next tab |
| ⌘K | Clear terminal |
| ⌘1 / ⌘2 / ⌘3 | Focus terminal / simulator tab / browser tab |
| ⌃⇧G | Source Control sidebar |
| ⌥⌘↓ / ⌥⌘↑ | Next / previous changed file |
| ⌃⇧K | Skills sidebar |
| ⌃⇧A | AI Usage |
| ⌘⇧B | Build mode: wide terminal, editor area sized to the simulator (or a mini player) |
| ⌥⌘W | Watch mode: wide editor area on the browser |
| ⌘⇧0 | Back to your own divider position |
| ⌘L / ⌘R / ⌘[ / ⌘] | Browser: open location, reload, back, forward |
| ⌘⇧N | Browser: go to Netflix |
| ⌘⇧H / ⌘⇧L | Simulator: Home / Lock |
| ⌘⇧S | Copy a screenshot of the booted simulator |

## How the embedded simulator works

Vibex does what Simulator.app and idb do, minus the window: it loads Xcode's private CoreSimulator and
SimulatorKit frameworks, finds the booted device's main display, and reads its framebuffer as an IOSurface.
That surface is drawn by a CALayer (zero-copy, GPU) and refreshed on the display's per-frame callback.
Clicks and drags become Indigo touch messages; keys become Indigo keyboard messages; Home and Lock are
hardware-button messages, all sent through `SimDeviceLegacyHIDClient`. Devices boot headlessly with
`simctl` (or `simslim on`), so Simulator.app never needs to run, and several devices can be booted and
switched between from the device picker.

This relies on private API that Apple changes between Xcodes. It is verified on Xcode 26.6 / CoreSimulator
1051. idb's notes say CoreSimulator 1155.4+ drops the legacy input path in favour of a `dtuhidd` transport;
when Xcode moves there, `SimulatorInput` needs that transport.

## Layout

```
Vibex/
  App/        AppDelegate, main entry, project windows, window manager, menu
  Projects/   project model, per-project state store, session, welcome window
  Run/        run configuration, detection, runner, title-bar button
  Palette/    command catalog, fuzzy matching, palette view
  Layout/     split view controller, editor tabs, activity bar, sidebar, layout modes, spring animator
  SourceControl/ git client, diff parser, syntax highlighter, sidebar, diff view
  Skills/     installed skills, skills.sh marketplace, sidebar, marketplace view
  Servers/    Saved SSH servers, Keychain credentials and the Touch ID gate in front of them
  Design/     Vibex Design: the JSON format, its renderer and the canvas
  Agents/     Claude Code log ledger, pricing, Codex limits, AI Usage dashboard
  Terminal/   SwiftTerm tabs, theme, session
  Simulator/  simctl + simslim clients, header, pane; Embedded/ holds the CoreSimulator bridge,
              framebuffer, display view and HID input
  Browser/    WKWebView factory, toolbar, pane
  Support/    logging, defaults, accessibility permission, shared UI
VibexTests/   Swift Testing suites for layout math, spring, simctl parsing, URL handling, git, usage, skills
```

## Website

The landing page at [vibex.cc](https://vibex.cc) (in five languages), its docs at `/docs/` and the changelog at
`/changelog/` are built from `web/`, a Vite + React project, into `docs/`, which Cloudflare serves as a Worker with
static assets (`wrangler.toml`; every push to `main` deploys, with no build step on Cloudflare's side). So the built
`docs/` is committed:

```sh
cd web && npm install
npm run build     # fetches GitHub releases, builds, writes every page as static HTML into ../docs
npm run preview   # serves ../docs at http://localhost:4321
```

Strings live in `web/src/i18n/{en,ru,uz,es,zh}.json`; the build fails when a language misses a key English has.
Docs pages are Markdown in `web/src/docs/`. The animated parts are [Libraries.dev](https://libraries.dev) components
(MIT) mounted as islands over the static HTML. `web/public/` holds what is copied as is, including `_headers` and
`install.sh`, the installer behind `curl -fsSL https://vibex.cc/install.sh | sh`.

## License

Vibex is free and open source under the [MIT license](LICENSE). No account, no subscription, no tracking.

Tool logos come from [devicon](https://github.com/devicons/devicon) (MIT) and [svglogos](https://github.com/gilbarbara/logos) (CC0). The marks belong to their owners.
