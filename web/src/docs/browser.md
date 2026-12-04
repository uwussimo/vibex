---
title: Browser
description: Your dev server in a tab next to Claude, with the console and network in reach.
group: Workspace
order: 13
---
Browser tabs live in the editor area. Your localhost previews open in their own tabs, and Claude can click through them, type into forms and read the console and network itself, so you never have to paste an error again.

| Shortcut | Action |
| --- | --- |
| `⌘3` | Focus the browser |
| `⌘L` | Open location |
| `⌘R` | Reload |
| `⌘[` / `⌘]` | Back / forward |

## How Claude uses it

```text
browser_new_tab {"url": "http://localhost:5173/checkout"}
browser_snapshot
→ button "Place order" [ref=e31]
browser_click {"ref": "e31"}
browser_console
browser_requests {"failedOnly": true}
→ POST /api/orders 500 (212 ms)
```

Claude opens its own tabs with `browser_new_tab` and never navigates one you opened, since you may be watching something in it.
