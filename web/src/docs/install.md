---
title: Install
description: One line in Terminal, or the DMG.
group: Getting started
order: 2
---
## Requirements

- A Mac on **macOS 26**, Apple silicon or Intel.
- **Xcode 26** with an iOS simulator runtime, for the simulator, Devices and QA. Web projects don't need it.
- **Claude Code** with your own plan. Get Started can install it for you.

## One line

```sh
curl -fsSL https://vibex.cc/install.sh | sh
```

The script downloads the latest release, checks its SHA-256, installs Vibex to `/Applications` (quitting a running copy first) and opens it. It also links the `vibex` command into the first writable folder on your `PATH`.

Downloads made with `curl` aren't quarantined, so macOS opens Vibex even though it isn't notarized yet.

| Variable | What it does |
| --- | --- |
| `VIBEX_VERSION=2.9.0` | Install a specific version |
| `VIBEX_INSTALL_DIR=~/Applications` | Install somewhere other than `/Applications` |

## The DMG

Download the DMG from [Releases](https://github.com/uwussimo/vibex/releases/latest) and drag Vibex to Applications. A DMG downloaded in a browser is blocked the first time, because Vibex isn't notarized:

1. Click **Done** in the warning.
2. Open **System Settings › Privacy & Security** and click **Open Anyway**.

Or clear the quarantine flag yourself:

```sh
xattr -d com.apple.quarantine ~/Downloads/Vibex-*.dmg
```

With the DMG, add the command line tool from **Vibex › Install 'vibex' Command**.

## Updates

Vibex checks GitHub for a new release on every launch and every six hours. One found at launch is offered right away with its release notes. Otherwise it installs when you quit, or right away with **Vibex › Restart to Update**. Every update goes through the same installer and checks the SHA-256. The log is in `~/Library/Logs/Vibex/update.log`.
