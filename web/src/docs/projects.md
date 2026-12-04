---
title: Projects and the vibex command
description: One window per folder, opened from Finder or a terminal.
group: Getting started
order: 4
---
Vibex works like VS Code: **one window per project folder**. Each window keeps its own terminal tabs (starting in the folder), browser tabs, simulator and layout. Open windows come back when you relaunch, and a welcome window lists recent projects when none are open.

## Opening a project

- **File › Open Folder…** (`⌘O`) or **Open Recent**.
- Drop a folder on the Dock icon.
- From any terminal:

```sh
vibex .              # this folder
vibex ~/code/app     # another one
vibex api web        # several, each in its own window
```

When you open a project, its first terminal tab starts Claude Code for you. Turn that off in **Settings › General** if you'd rather start with a plain shell.

## Which window Claude drives

Claude Code running in a project's terminal drives **that project's** window. Other callers, such as Claude Code in another terminal app, act on the window you used last. With several projects open, tool results start with `[project: name]`, and Claude can list and open projects with `vibex_projects` and `vibex_open_project`.
