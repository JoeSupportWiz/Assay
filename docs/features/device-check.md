# Device check

Reads what iOS shares about this iPhone and points out anything worth a look. It changes nothing.

**Where:** Home, or **Lab → Run check**

<p align="center">
  <img src="../app-screens/01-home-light.png" width="240" alt="Home, with the iPhone drawn in layers and each part labelled.">
  <img src="../app-screens/42-lab-checked-light.png" width="240" alt="The Lab after a check, with two things that need a look.">
</p>

## How Assay marks what it knows

| Mark | Word | Meaning |
| --- | --- | --- |
| Solid | Observed | Assay read it. |
| Half solid | Inferred | Assay worked it out from something it read. The percentage is how sure it is. |
| Dashed | Unknown | iOS doesn’t say. The gap stays a gap. |

The iPhone on Home is drawn from the same facts. A part is there only when something stands behind it, and a dashed outline is something iOS keeps to itself, such as your wallpaper.

## What it reads

On your iPhone: model, iOS version, battery level and charging state, Low Power Mode, temperature state, free storage and time since restart. All of it comes from public APIs.

On the sample device: a made-up iPhone 16 Pro with three settings left on. Two of them cause known problems, so there’s something to find and fix.

**Nothing needs a look** means none of the known problems turned up. On your own iPhone Assay can’t read the settings behind them, so the most it says is **What iOS shares looks fine**: the phone isn’t running hot and Low Power Mode is off. Neither is a clean bill of health for the hardware.

## Choose where readings come from

**More → Engine** has three choices.

| Engine | What you get |
| --- | --- |
| Demo | A sample device, and the only one whose settings Assay can change. Everything from it is stamped Demo. |
| iPhone only | Facts about this iPhone, the clock check, crash reports and edited copies of files. No settings are read or written. |
| Mac companion | The same facts, with a standard backup [handed to your Mac](usb-backup.md) as a file. There’s no live connection. |

Switching clears staged changes and the last check.

## In the code

`App/Engine` holds the three engines behind one protocol. `LocalFacts` in `DeviceEngine.swift` lists every API used. `App/DesignSystem/Drawings/PhoneDrawing.swift` draws the phone.
