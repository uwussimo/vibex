---
title: Introduction
description: What Vibex is and how the pieces fit together.
group: Getting started
order: 1
---
Vibex is a native Mac workspace for coding agents. It puts Claude Code in a real terminal next to a live iOS Simulator, a browser, Git, a design canvas and a QA runner (beta), all in one window per project. Then it gives the agent **58 MCP tools** so it can run what it builds, look at it, tap it and fix what it finds.

You keep working the way you do now. It is the real Claude Code, with your `CLAUDE.md`, skills, hooks and MCP servers. Vibex adds the eyes and hands.

## The loop

Without Vibex, you are the agent's eyes: you run the app, look at it, take a screenshot and explain what broke. In Vibex, Claude goes round that loop itself:

1. **Change** the code.
2. **Run** it with `vibex_run`: an iOS app builds and launches in the window's simulator, a web app's dev server opens in a browser tab.
3. **Reach** the screen by element name with `simulator_find` or `browser_snapshot`.
4. **Look** at the accessibility tree, or a screenshot when layout matters.
5. **Check the logs** with `simulator_logs` or `browser_console`.
6. **Fix** what it found and go round again.

You come back to a fix, not a bug report.

## The window

Vibex is laid out like VS Code:

- The **activity bar** on the far left switches between Terminal, Simulator and Browser; Design and QA; Files and Git; Skills, MCP and Servers; Usage and Settings.
- The **terminal** is the main column. Claude Code runs here.
- The **editor area** on the right holds tabs: the simulator, browser tabs, diffs, files, Design and QA.
- **Run** sits in the title bar.

## Next

- [Install Vibex](/docs/install/) and run through [Get Started](/docs/get-started/).
- Learn [the loop in practice](/docs/simulator/) with the simulator.
- Look up every [MCP tool](/docs/mcp-tools/).
