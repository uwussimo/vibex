---
title: The loop
description: How Claude builds, runs, looks and checks, without you in the middle.
group: Getting started
order: 5
---
Every UI change Claude makes in Vibex goes round the same loop. It doesn't call the work done until the last step passes.

1. **Change** the code.
2. **Run** with `vibex_run`, then poll `vibex_run_status` until the app is running or the build has failed.
3. **Reach** the screen with `simulator_find` or `browser_snapshot`, then tap or click by name.
4. **Look.** Read the accessibility tree for behavior; take a screenshot only for layout, images and color.
5. **Check the logs** with `simulator_logs`, or `browser_console` and `browser_requests`. A screen that looks right can still be throwing errors.
6. **Finish** by saying what it verified and how, and saying plainly what it couldn't.

The Vibex skill teaches Claude this loop. Get Started installs it. You don't need to prompt for it, but asking for the check helps:

> Run the app and check the permit screen on a small phone. Fix anything that's cut off.

## Why it reads names, not pixels

`simulator_describe` returns every element on screen with its role, label, identifier and frame in points. Claude finds "Pay $48" by name and taps it, instead of guessing coordinates from a picture. A tree is cheaper than a screenshot and says more.

**Tip:** ask Claude to add accessibility identifiers to the views it builds. Every later check becomes one call.
