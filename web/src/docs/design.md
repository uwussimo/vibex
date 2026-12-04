---
title: Design
description: See every screen on a canvas before anyone builds it.
group: Workspace
order: 16
---
**Vibex Design** (`⌘4`) is where you and Claude decide what to build before building it. Describe an app or a site, and Claude draws it screen by screen, in real device frames.

- Designs are JSON in `vibex-design/` in your project: a `design.json` plus one file per screen. They can be reviewed and committed like code.
- Designing from scratch, Claude builds the **UI kit first**: tokens, components, props and variants. Change the kit or the Style panel and every screen follows.
- **Edit like Figma**: click any element to change it, or describe the change. Text edits stay on that one use; style edits reach every use unless you pick **Only here**. Layers reorder, duplicate, hide and delete, with undo.
- Click a screen to talk about just that one.
- **Build This** hands the design to Claude Code in a new terminal tab.

From any Claude session, `design_open` opens the tab and returns the format, and `design_screenshot` shows how the files really render, with a list of problems such as unknown tokens or icons that aren't SF Symbols. When Claude builds a design, it compares the running app against it.
