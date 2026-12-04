---
title: QA
description: Test flows in plain YAML, run on every device at once, with each failure explained.
group: Workspace
order: 8
---
In the **QA** tab (⌘5), Claude writes test flows for your app, runs them on every simulator in the [Devices](/docs/devices/) grid at once and explains each failure with a screenshot of the step. It explores the app for bugs too, and fixes them in your code when you approve.

## Flows

A flow is a Maestro-style `.yaml` file in `vibex-qa/flows/`. Config comes first, then `---`, then the steps:

```yaml
appId: com.example.trails
name: Buy a permit
tags: [checkout]
---
- launchApp:
    clearState: true
- tapOn: "Eagle Ridge"
- tapOn: { id: "buy-permit" }
- inputText: "Alex"
- hideKeyboard
- assertVisible: "Pay $48"
- tapOn: "Pay $48"
- assertVisible: "Permit confirmed"
```

A selector is text (`"Sign in"`), `{ text: "Sign in", index: 1 }`, an accessibility id (`{ id: "email" }`) or a point (`{ point: "50%,90%" }`). `env` in the config fills in `${NAME}` values.

## Supported steps

| Step | Does |
| --- | --- |
| `launchApp`, `stopApp`, `clearState` | Start, stop or reset the app |
| `tapOn`, `doubleTapOn`, `longPressOn` | Tap an element |
| `inputText`, `eraseText`, `pressKey`, `hideKeyboard` | Type |
| `assertVisible`, `assertNotVisible` | Check what's on screen |
| `scroll`, `scrollUntilVisible`, `swipe`, `back` | Move around |
| `waitForAnimationToEnd`, `extendedWaitUntil` | Wait |
| `openLink` | Open a URL or deep link |
| `takeScreenshot` | Keep a screenshot |
| `runFlow` | Run another flow file |

## From Claude

| Tool | Does |
| --- | --- |
| `qa_run` | Runs flows on every device and returns what passed and failed, with a screenshot of each failure |
| `qa_try` | Runs a few steps on one device and shows the screen and its elements, for checking selectors |
| `qa_devices` | Lists the grid's simulators, or adds more |

`qa_run` installs the app the last Run built on each device first.

> Write QA flows for sign-up and checkout, run them on all devices and fix what fails.
