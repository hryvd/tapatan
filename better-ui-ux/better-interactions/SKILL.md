---
name: better-interactions
description: Build, refine or review UI behavior for forms, focus, touch, keyboard, gestures, pending actions and error recovery.
license: MIT
---

# Better Interactions

Trace the requested action through the actual UI and data flow. Find the moment it commits. What can the person change before then, and how will they know what happened afterward? Match a neighboring flow’s controls, language and focus behavior.

## Make the action reliable

- Use the project’s accessible primitives. Keep targets steady as their contents move. Provide a discoverable tap and keyboard path for actions revealed by hover or drag.
- Open layers with deliberate focus. Escape closes the top dismissible layer first. Restore focus to its trigger or the next logical target if that trigger disappeared.
- Preserve input on failure. Link each correction to its field. Keep an action available for recovery even after a transient message disappears.
- Acknowledge input immediately at the control. Prevent duplicate commits, ignore stale responses and check uncertain outcomes before retrying. Announce meaningful changes once. Keep completion independent of motion.

## Choose a guide only if needed

Start with the closest match. Read another only for a separate unresolved issue.

- [Build](references/build.md) for control choices, form submission and navigation.
- [Refine](references/refine.md) for gesture conflicts, nested layers, timeouts and async races.
- [Review](references/review.md) for a focused audit. Leave code untouched unless asked to fix it.
- Consult [principles](references/principles.json) for a specific rationale, exception or test.

Verify the changed path with rapid input, keyboard, touch and reduced motion where possible. Simulate external effects with local fixtures. Report the outcome and any untested paths.
