# Review motion in context

Reproduce the requested action using realistic data and the available browser or device. For a code-only review, label predicted failures and give the shortest way to confirm each one.

## Follow one interaction

1. **First response.** Try a quick tap and a deliberate press. Does the target acknowledge both? Compare with motion disabled. Flag any wait introduced solely to finish an effect.
2. **Midpoint.** Follow one detail through the change at slow speed. Inspect a round icon, a text baseline and the clipping edge. Look for a double image, unintentional stretching or an early layer switch.
3. **Interruption.** Open, close and reopen before the first entrance ends. Cancel a drag during a settle. Verify the last intent, focus and visible state still agree after every old timer has fired.
4. **Repetition.** Hold an arrow key, release and immediately confirm. Test a long list. Selection should track input and the last item should remain usable. Remove replayed entrances before tuning their curves.
5. **Alternatives.** Check keyboard and touch. Enable reduced motion and verify each state remains understandable. A static destination and persistent status should convey the same result.

## Investigate a hitch

Record the failing gesture if profiling is available. Compare the same path before and after one change.

- A jump on first open suggests late font, image or content sizing. Check reserved space and component remounts.
- Repeated layout events suggest alternating measurements and writes. Batch reads first. Use transforms and opacity for visual movement. Reserve real layout updates for cases where siblings must reflow.
- A hitch during overlap warrants isolating large blurs, masks and shadows one by one. Check paint area before promoting layers.
- Work continuing after dismissal warrants checking listeners, observers, frame callbacks and offscreen loops.

Lead with the most disruptive reproducible issue. Give the trigger, visible consequence, smallest correction and retest. Quantify performance only from a trace. Separate perceptual preferences from functional defects.
