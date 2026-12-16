# Build an action people can finish

## Choose the contract

Use the project’s controls and their built-in semantics. With shadcn, choose a Select to change one value, a DropdownMenu to run commands, a RadioGroup to compare visible alternatives and a Slider for an approximate range. Pair a slider with precise entry when exact values matter. Use a link for navigation, a Button for an action and tabs for panels sharing a context.

Label icon controls by outcome. Give a toggle a stable name and expose its pressed state. Keep essential actions visible on touch. Aim for a comfortable 44 × 44 CSS pixel touch area where space allows. Check adjacent targets for overlap.

## Map the commit

For an invitation, choosing a role changes a draft. Only “Send invite” commits it. Keep the email, role and consequence together through these states.

1. **Editing.** Use persistent labels. Accept paste and autofill. Let someone finish composing text before handling Enter. Submit through one path for keyboard and pointer.
2. **Invalid.** Explain the correction beside the field, mark it invalid and associate the message. On submission, focus the first invalid field or a linked error summary on a long form. Recheck on correction.
3. **Pending.** Keep the button’s place and identify the operation. Guard repeat submissions immediately. Let unrelated actions work. Explain whether leaving will stop the request.
4. **Failed.** Keep the draft and offer a safe retry. For lost confirmation, look up the invitation before sending again.
5. **Confirmed.** Show the recipient and role. Put focus where the next action belongs. Offer Undo only when the system can actually reverse the change.

## Keep a route back

Preserve filters, scroll position and the originating row on return from a detail view. Put shareable filters in the URL and keep private draft data out. Distinguish an empty collection from zero matches, missing access and offline data. Offer the appropriate next step, such as creating the first item, clearing filters or reconnecting.
