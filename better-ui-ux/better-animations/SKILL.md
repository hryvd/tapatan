---
name: better-animations
description: Build, refine or review UI motion, from easing and drag physics to interrupted transitions, jitter and reduced motion.
license: MIT
---

# Better Animations

Name the change someone needs to follow. Which object should their eyes stay on? How often will they repeat this action? Match the nearest working transition and reuse the project's motion tokens and tools.

Start with both states working instantly. Keep focus, input and committed changes independent of animation completion.

## Choose the smallest useful cue

- Acknowledge presses immediately inside a stable target. Skip travel on keystrokes, repeated selection and adjacent tooltips.
- Ease out from the actual trigger after placement. Ease both ends of travel between visible positions. Keep one recognizable anchor through a morph.
- Track the finger directly. On release, let velocity inform the settle. On reversal, redirect from the visible pose and cancel obsolete callbacks.

## Choose a guide only if needed

Start with the closest match. Read another only for a separate unresolved issue.

- [Build](references/build.md) for new choreography, timing, springs or number rolls.
- [Refine](references/refine.md) for stretched artwork, overlapping cards, detached gestures or jumps on reversal.
- [Review](references/review.md) for an audit or performance investigation. Keep reviews read-only unless fixes are requested.
- Consult the [principles](references/principles.json) for a specific exception, test or source.

## Check the result

Reverse halfway, repeat quickly and check the last input wins. With reduced motion, remove decorative loops, overshoot and nonessential travel. Keep feedback legible. Stop offscreen work. Report what you tested and what remains unverified.
