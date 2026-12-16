# Review a complete interaction

Keep a review read-only unless fixes are requested. Use a test account or local simulation for side effects. Choose the probes that could change the outcome of this task.

## Follow one realistic path

Start from the normal entry point with no remembered selection. Identify the expected result and the action that would commit it. Try the intended flow, then change one condition at a time.

| Probe | Evidence to inspect |
| --- | --- |
| Keyboard only | Tab order follows reading order. Focus stays visible past sticky controls. Arrow keys work inside composite widgets. Escape dismisses one layer at a time. |
| Phone or narrow view | Open the keyboard and reach the primary action. Tap near adjacent icons. Check that scrolling through a draggable region still works. |
| Assistive feedback | Check accessible names, selected or expanded states and linked errors. Listen for one meaningful status announcement when a screen reader is available. |
| Rapid changes | Double-submit, reverse a toggle and switch records before a response arrives. Count committed writes and inspect which record changed. |
| Slow or failed request | Simulate offline, a confirmed rejection and a timeout after a possible commit. Confirm retained input, truthful status and a safe way forward. |
| Return and recovery | Navigate back, reopen, remove the focused item or undo. Check the selected item, scroll position and next focus target. |
| Reduced motion | Disable transitions. Verify completion, focus and error feedback still work without animation events. |

## Report the smallest useful finding

Lead with a blocked task or possible data loss, then accessibility barriers and friction. Give the reproduction, observed impact, likely cause if supported, smallest remedy and a check that would confirm it. Separate simulated results, code inspection and real device observations.

Example — Open Invite, choose a role and submit an incomplete email. The form resets the role, so correcting the address can grant unintended access. Preserve both draft fields on rejection and verify the second submission uses the original role.
