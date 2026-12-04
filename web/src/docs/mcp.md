---
title: MCP server
description: How Claude Code, Codex and other agents connect to Vibex.
group: Agents
order: 1
---
Vibex serves an MCP server at `http://127.0.0.1:5150/mcp`, or the next free port if 5150 is taken. A bearer token guards it, and it only listens on your Mac.

## Claude Code

On launch, Vibex registers itself with the Claude Code CLI at user scope, so every Claude Code session gets the tools, in Vibex's terminal or anywhere else. Check it with:

```sh
claude mcp get vibex
```

It also installs the `vibex` skill in `~/.claude/skills/vibex` and keeps it current with each update. The skill teaches Claude the [loop](/docs/the-loop/) and which tool is fastest for each job. Remove it in the Skills sidebar to opt out; Get Started can put it back.

## Codex

If Codex has run on your Mac, Vibex adds one block, `[mcp_servers.vibex]`, to `~/.codex/config.toml` (or `$CODEX_HOME`) and keeps it pointed at the current address and token. The rest of the file is left as it was.

## Any other agent

It's a standard MCP server over HTTP. **Vibex → Copy MCP Config** puts the `claude mcp add` command and the JSON config on the clipboard, for any client that speaks MCP.

## Status and troubleshooting

- The title bar shows `mcp :5150` with a green dot while a client is active.
- **Vibex → Re-register MCP with Claude Code** registers again and rotates the token. Use it if Claude says the Vibex tools are missing.
- Calls from a project's terminal act on that project's window. See [Projects](/docs/projects/).
