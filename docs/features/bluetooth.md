# Bluetooth

Finds Bluetooth LE devices nearby, shows how strong each one is, and reads what it offers once you connect.

**Where:** **Lab → Bluetooth**

<p align="center">
  <img src="../app-screens/12-bluetooth-light.png" width="240" alt="Every device on one signal ruler, with the named ones listed below.">
  <img src="../app-screens/80-ble-device.png" width="240" alt="One device: its signal over time and what it broadcasts.">
  <img src="../app-screens/81-ble-connected.png" width="240" alt="Connected: values grouped by service, each with a Read button.">
</p>

## Use it

1. Open the page and allow Bluetooth when iOS asks. Scanning starts.
2. Search by name, UUID or service, or show only named or connectable devices. Touch and hold a row to pin it.
3. Open a device and tap **Connect and read services**, then **Read** beside a value.
4. To write, open the Write sheet. It shows the exact bytes and waits for you to turn on the confirmation. Afterwards the page says whether the device confirmed it, refused it or was never asked to confirm.
5. **Export log** shows the text before you share it.

No Bluetooth to hand? Turn on **Demo mode**, below the list, for five made-up devices. Nothing is sent to them.

## What you see

| What | How Assay knows |
| --- | --- |
| Name, signal, services, maker data, transmit power | Observed. The signal is smoothed so the marks don’t jitter, with up to 60 samples kept, one a second. |
| Kind of device | Inferred from the services and maker it advertises, with how sure Assay is, between 25% and 85%. |
| Maker | Named for Apple, Microsoft, Google, Samsung, Nordic and Garmin. Any other shows as unknown. |
| Values | Shown as bytes, and as text or a number when they can be read that way. Assay adds a meaning only for battery level, heart rate and sensor location. |

## Limits

- Scanning stops and a connection closes when you leave the page or the app. There’s no background scan, and devices unheard for two minutes drop off unless they’re pinned or connected.
- Assay lists notifications but doesn’t subscribe to them.
- iOS hides the hardware address and gives each phone its own ID for a device. Apple devices change theirs, so one device can appear more than once.
- A device already connected to another phone usually times out. Assay gives up after 15 seconds and says so.
- Only pinned IDs are kept. The exported log holds the name, ID and broadcast data of every device in the list, the values you read, the bytes you wrote and the times.
- The Simulator has no Bluetooth, so only the sample devices have been tried on CI.

## In the code

`App/Features/Bluetooth`. `BLEModels.swift` holds the names, the decoder and the sample devices, and doesn’t import CoreBluetooth. `BLEScanner.swift` does the talking.
