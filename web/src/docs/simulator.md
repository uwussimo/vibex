---
title: Simulator
description: A live iPhone or iPad inside your window that Claude can see and touch.
group: Workspace
order: 11
---
The simulator is the real iOS Simulator, drawn inside Vibex from the device's own framebuffer, in an iPhone frame. There is no Simulator.app window to lose behind others. Use the header for Home, Lock, screenshots and the device picker.

## Touch, trackpad and keyboard

| Do this on the Mac | The device gets |
| --- | --- |
| Click, drag | A tap, a swipe |
| Two-finger scroll | A finger dragging the content; lift and it flings |
| Pinch, rotate | Two fingers pinching or turning, around the pointer |
| Two-finger double-tap | A double-tap (zooms in Safari, Maps, Photos) |
| ⌥-drag | A pinch around the screen's center, with a mouse |
| Click the side button | Lock |

Click the device and it has your keyboard, with a ring around it, until you click somewhere else. Every key goes to it, Shift, Option, Control and Caps Lock included, whatever your Mac's keyboard layout. `⌘V` pastes your Mac's clipboard into the app, any language and emoji too; other `⌘` shortcuts stay with Vibex.

| Shortcut | Action |
| --- | --- |
| `⌘2` | Focus the simulator (and give it the keyboard) |
| `⇧⌘H` / `⇧⌘L` | Home / Lock |
| `⇧⌘S` | Copy a screenshot |

## How Claude uses it

Claude reads the screen the way a tester does, by name, not by guessing at pixels:

```text
simulator_find {"label": "Pay"}
→ [ref=r41] Button "Pay $48"  frame (24, 921, 345, 50)  — 77 pt past the bottom edge

simulator_tap_element {"ref": "r41"}
```

Screenshots are for layout, images and color. For everything else the accessibility tree is faster and cheaper. **Accessibility identifiers in your views** make every check one call.

Other tools Claude reaches for: `simulator_logs` after a crash, `simulator_open_url` for deep links, `simulator_type` and `simulator_press_key` for forms, and `simulator_snapshot` to keep a labelled before and after.

## Slim simulators

Vibex boots devices through [simslim](https://github.com/MobAI-App/simslim) when it's installed. It turns off the daemons a simulator doesn't need, which cuts memory about 4× and lets several run side by side. The leaf in the simulator header turns it on for a device (filled means slim). Spotlight, push notifications, StoreKit and universal links don't work in a slim simulator.

## Before and after

The camera in the header keeps every screenshot, and every launch from Run adds one. The **Compare** tab puts any two under a divider you can drag, or side by side, and copies the pair as one image for a pull request.
