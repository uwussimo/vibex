---
title: Run
description: One button for iOS apps, Mac apps, web apps and everything else.
group: Workspace
order: 14
---
**Run** in the title bar, or `vibex_run` from Claude, works out how to run the project and does it, with output in a Run terminal tab you can watch.

| Project | What Run does |
| --- | --- |
| iOS (Xcode or XcodeGen) | Builds for the window's simulator, boots it if needed, installs and launches |
| macOS (Xcode or XcodeGen) | Builds the app and opens it |
| `package.json` with `dev`, `start` or `serve` | Starts the dev server with npm, pnpm, yarn or bun and opens it in a browser tab once it answers |
| `Package.swift`, `Cargo.toml`, `go.mod`, `make run` | Runs `swift run`, `cargo run`, `go run .` or `make run` |

Claude follows a run with `vibex_run_status`, which has the phase (building, launching, serving, failed…), the exit code and the last lines of output. `vibex_stop` stops it.

## .vibex.json

When detection isn't what you want, put a `.vibex.json` in the project root:

```json
{ "run": { "kind": "ios", "project": "Trails.xcodeproj", "scheme": "Trails", "prepare": "xcodegen generate" } }
```

```json
{ "run": { "kind": "web", "command": "pnpm dev", "url": "http://localhost:5173" } }
```

```json
{ "run": { "kind": "command", "command": "swift run" } }
```

| Key | Used by | Meaning |
| --- | --- | --- |
| `kind` | all | `ios`, `macos`, `web` or `command` |
| `project` | ios, macos | The `.xcodeproj` or `.xcworkspace`, relative to the root |
| `scheme` | ios, macos | The scheme to build |
| `prepare` | ios, macos | A step before building, such as `xcodegen generate` |
| `command` | web, command | The shell command |
| `url` | web | The page to open once the server answers |
