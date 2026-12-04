---
title: Get Started
description: The first launch, and the one button that sets everything up.
group: Getting started
order: 3
---
The first time you open Vibex, **Settings** opens on **Get Started**. It checks everything Vibex needs and shows each item as ready, needed or failed. **Set Up Everything** does every step it can in one go, so a fresh download is ready in about a minute.

| Item | Why | What the button does |
| --- | --- | --- |
| Full Disk Access | So Claude can read projects anywhere on your Mac | Opens the right pane in System Settings |
| Folders | Desktop, Documents and Downloads access | Asks macOS |
| Notifications | Approval alerts and finished tasks | Asks macOS |
| Xcode | The simulator frameworks | Downloads the iOS runtime, or opens the App Store |
| Claude Code | The agent itself | Runs Anthropic's installer |
| Vibex skill | Teaches Claude how to use Vibex's tools | Installs `~/.claude/skills/vibex` |
| Approval alerts | Tells you when Claude is waiting | Adds hooks to `~/.claude/settings.json` |
| Command line | `vibex .` from any terminal | Links the `vibex` command |

You can come back to it any time from **Settings › Get Started** (`⌘,`).

## What Vibex changes outside the app

Vibex is careful about this, and every change can be undone:

- It registers its MCP server with Claude Code at user scope (`claude mcp get vibex` shows it), and with Codex in `~/.codex/config.toml`.
- It installs the `vibex` skill in `~/.claude/skills/vibex` and `~/.agents/skills/vibex`, and keeps it current with each update. Remove it in the Skills sidebar to opt out.
- It adds async hooks for `PermissionRequest`, `Notification` and `Stop` to `~/.claude/settings.json`, backing the file up first. Your own hooks stay.
