# Clock & Lock Screen

Finds out whether your iPhone’s clock is wrong, or only the time on show.

**Where:** **Lab → Clock & Lock Screen**

<p align="center">
  <img src="../app-screens/18-clock-evidence-light.png" width="240" alt="The iPhone’s own clock, and a field for what the status bar shows.">
  <img src="../app-screens/66-clock-wait.png" width="240" alt="The first reading is recorded and a countdown shows when the second one opens.">
  <img src="../app-screens/66-clock-result.png" width="240" alt="The two readings side by side and what they show.">
</p>

## Use it

Assay can read the device’s time but not the status bar, so you type what you see.

1. Look at the very top of the phone and type the time it shows. Add the time from a clock you trust if you have one, with two digits for the hour, such as 09:41 or 21:41.
2. Tap **Record first reading**. A countdown shows when the second one opens, a minute later.
3. Record the second reading within ten minutes, or start again.

| Answer | Why |
| --- | --- |
| This points to the display, not the clock | You saw 9:41 twice while the iPhone’s own clock moved on and matched the clock you trust both times. |
| Needs a clock you trust | You saw 9:41 twice, but without two matching trusted readings Assay can’t rule out the iPhone’s own clock. |
| Check this iPhone’s own clock | The clock you trust disagreed with the iPhone. Look in **Settings → General → Date & Time**. |
| Too close to 9:41 to tell | It really was about 9:41. Try again later. |
| Not two reports of 9:41 | The status bar didn’t show 9:41 both times. |
| This pair can’t be compared | More than ten minutes passed, or the clock or time zone changed in between. |

**If only the status bar is wrong,** stop any screen recording or mirroring and look again. **If a coloured line shows outside the Lock Screen too,** have the screen looked at. No setting will fix that.

You can also report a coloured line on the Lock Screen, and open a GoldenNugget Mobile log to see whether its presets ever asked for either setting. That shows history, not what’s set now.

## Limits

The status bar, the trusted clock and the Lock Screen line are your reports, and Assay labels them that way. The check doesn’t prove a cause, diagnose a damaged screen or change anything. Readings go when you leave the page, so share the summary first if you want to keep it. **Read the exact text** shows what it says.

## In the code

`App/Features/DisplayCheck/DisplayClockReport.swift` compares the readings. Checks: `tests/display-check`.
