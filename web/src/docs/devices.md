---
title: Devices
description: A small phone, a large phone and an iPad, side by side.
group: Workspace
order: 12
---
The **Devices** tab shows several simulators side by side, each live and touchable. One click sets up a small phone, a large phone and an iPad.

- **Run on All** installs and launches the last app Claude built on every device.
- Claude sees them all in one image with `simulator_screenshot_all`, so a bug that only shows on a small screen is caught in the same step.
- [QA](/docs/qa/) runs its flows on every device in this grid at once. Claude can add devices with `qa_devices {"add": ["iPhone SE (3rd generation)"]}`.

Try asking:

> Check onboarding on a small phone, a large phone and an iPad.
