# Diagnose, fix and undo

Say what’s wrong, see the likely cause, and read exactly what a fix would change before anything is written.

**Where:** **Lab → Diagnose a problem**, and **Undo history** on Home and in the Lab

<p align="center">
  <img src="../app-screens/04-symptom-light.png" width="240" alt="A problem page: the clock is stuck at 09:41 and the setting behind it is on.">
  <img src="../app-screens/05-fix-review-light.png" width="240" alt="The review: the value now, the value after, and an Apply in Demo button.">
  <img src="../app-screens/43-fix-result-light.png" width="240" alt="The receipt: one change, saved first and read back.">
</p>

## Use it

1. Type what you see, or pick a known problem: a clock stuck at 9:41, a green or red line on the Lock Screen, white dots where you touch, no Apple logo on restart, a screen that never locks while charging, a sound or banner on every paste, a flat Lock Screen clock, or slow backups. Matching happens on your phone.
2. Read the likely cause and the setting behind it.
3. Tap **Review the fix**. You see the value now, the value after, how risky it is and whether it can be undone.
4. Turn on **Dry run** to write nothing and see what would change, or tap **Apply in Demo**.
5. Say whether it worked. Assay can read a setting back, but only you can see the screen.

On a real iPhone Assay can’t read or change system settings, so you get the explanation and a preview. For a stuck clock or a coloured line, **Review the exported preset** makes a [corrected copy](display-preset.md) of a preset file instead. The sample device runs the whole thing.

**Ask for a second opinion** sends your description to an AI you’ve set up in [Alchemy](alchemy.md). The first time you use a hosted one, here or in Alchemy, you read the exact text before it goes. After that it goes straight away. The answer can point at a known problem. It can’t apply anything. If nobody is set up to answer yet, add a key from there or try Demo replies.

## How a change runs

Read the current value, write, read it back, keep a receipt. Values are read again right before writing. If one change fails or can’t be verified, the rest don’t run, and the receipt says so.

| Risk | What it means |
| --- | --- |
| Reversible | The old value is saved first and read back after. You can undo it from the receipt. |
| Caution | Depends on the iOS version. Assay checks first and keeps recovery notes. |
| Experimental | Unsupported or untested here. Opt-in only, never applied automatically. |

Riskier changes ask you to say you understand first.

## Receipts and undo

- Every run leaves a receipt: what changed, what was there before, what was read back and what you said you saw.
- Undo is offered only for verified changes made with the same engine. If the old value isn’t known, or a later change overlaps, Assay says why and leaves it alone.
- **Restore to before Assay** puts back every saved value at once, as long as they follow on from each other.
- If the history file is damaged, Assay stops making changes, keeps the damaged file and asks before it starts a new one.

## In the code

`App/Core/Knowledge.swift` holds the problems and their causes. `App/Core/Operations.swift` runs plans and keeps receipts. The screens are in `App/Features/Fix` and `App/Features/Lab`.

Checks: `tests/readiness-operations`, `tests/rollback-review`, `tests/receipt-calendar`.
