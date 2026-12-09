---
title: Terminal and Claude Code
description: Real terminals, with Claude Code already running.
group: Workspace
order: 10
---
The terminal is the main column. Its tabs are real PTY terminals running your own login shell, drawn on the GPU. Claude Code, Codex, Gemini CLI, Aider and anything else that runs in a terminal runs here unchanged.

| Shortcut | Action |
| --- | --- |
| `⌘T` / `⌘W` | New / close tab |
| `⇧⌘[` / `⇧⌘]` | Previous / next tab |
| `⌘K` | Clear |
| `⌘1` | Focus the terminal |

Sessions in Vibex's terminal get `TERM_PROGRAM=Vibex`, `VIBEX_PROJECT`, `VIBEX_MCP_URL` and `VIBEX_MCP_TOKEN`, so scripts and agents can tell they're inside Vibex.

## When Claude needs you

When Claude Code in any tab is waiting for your approval or an answer:

- the tab gets an orange dot,
- the Terminal button shows a count,
- the menu bar bolt gets a dot and a **Waiting for You** list,
- and a notification goes out if you aren't looking.

Clicking any of them takes you to that tab. This needs **Approval alerts** from [Get Started](/docs/get-started/).

## Commands the user can watch

When Claude starts a dev server or a watcher, it uses `terminal_run`, which opens a new tab and types the command where you can see and stop it, instead of hiding it in its own background shell.

## Layouts

| Shortcut | Layout |
| --- | --- |
| `⇧⌘B` | **Build**: wide terminal, editor area as wide as the simulator needs |
| `⌥⌘W` | **Watch**: wide editor area on the browser |
| `⇧⌘0` | **Balanced**: back to your own divider |

The simulator opens exactly as wide as its device, and keeps that width when the window resizes; the terminal takes the slack. Drag a divider and Vibex remembers the width for that project (per device for the simulator); dragging near a pane's natural width snaps onto it. Double-click a divider to put the panes back to their natural widths.

| Shortcut | Panes |
| --- | --- |
| `⇧⌘↩` | Maximize the focused pane, again to restore |
| `⌃⌘←` `⌃⌘→` | Move the divider (stops at the simulator's natural width) |
| `⌥⌘0` | Reset pane sizes |

**View › Swap Panes** puts the editor area on the left. Claude can switch layouts, maximize, reset or swap with `vibex_layout`.
