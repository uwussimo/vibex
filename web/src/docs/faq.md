---
title: FAQ and troubleshooting
description: Common questions, and what to do when something doesn't work.
group: Reference
order: 3
---
## Claude says the Vibex tools aren't there

Make sure Vibex is open, then choose **Vibex → Re-register MCP with Claude Code** and start a new Claude session. `claude mcp get vibex` should list it.

## macOS won't open the app

The DMG isn't notarized yet. Use the install command, which doesn't need it, or follow the steps in [Install](/docs/install/).

## The simulator tab is empty

Vibex needs Xcode 26 with an iOS simulator runtime. Get Started can download the runtime. Then pick a device in the simulator header.

## Run picked the wrong command

Add a [`.vibex.json`](/docs/run/) to the project root.

## Is my code sent anywhere?

Vibex sends your code nowhere itself. Claude Code talks to Anthropic as it always does. The MCP server listens only on your Mac, behind a token. Usage numbers are read from local logs.

## Is it free?

Yes. It's open source under the MIT license, with no paid tier, no trial, no account and no tracking. You pay only for your own Claude plan.

## Where do I report a bug?

On [GitHub Issues](https://github.com/uwussimo/vibex/issues).
