# Refine the point of friction

Reproduce one failure in its real container. Locate the first mismatch between the person’s intent and the state the UI displays. Keep the fix local.

## A popup gets lost in a dialog

Check the popup’s mount point, clipping ancestors and the dialog’s focus boundary. Use the primitive’s supported portal container inside the active dialog when necessary. Retest beside a viewport edge and with the keyboard visible. Keep the selected item and focus indicator in view after the popup flips.

Let the innermost layer handle dismissal. In a role picker, the first Escape dismisses the options and focuses the picker. A second Escape can close the dialog and return to the invite button. Check that a single outside press cannot activate the control underneath.

## Dragging steals scroll or triggers a click

Leave ordinary content available for scrolling. For horizontal swipes on the web, allow vertical panning and pinch zoom on the gesture region. Use a dedicated handle when reordering competes with vertical scroll.

Track one pointer. Wait for meaningful travel in the intended direction before claiming the drag. Keep the starting order separately. Use capture for a recognized drag, preview changes locally and commit once on release. Suppress the click that follows a real drag. On cancellation, Escape or unexpected capture loss, restore the original order. Clear active drag state before releasing capture so normal completion survives.

Offer Move up and Move down actions. Keep focus on the moved item and announce its final position.

## A late response changes the wrong thing

For search, tie results to the latest query. Try clearing the field just before results arrive. For saves, track the submitted version separately from new edits. A success response for an earlier draft must leave newer edits marked unsaved.

For a reversible optimistic toggle, reconcile by item and request. Roll back a failed change only if it still represents the latest intent. For an uncertain irreversible request, check server status or reuse an existing operation key when supported. Closing a view or aborting a client request alone cannot establish that the server stopped.

If an invite times out, retain the recipient and role. Keep another send blocked until the result is known. Offer a status check if available. Otherwise explain how to verify the invite and avoid claiming that a check is running.
