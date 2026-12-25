# USB backup with a Mac

Hands a standard iPhone backup to your Mac over USB and brings the result back.

**Where:** **Lab → USB backup with a Mac**. It isn’t there in Demo: choose **iPhone only** or **Mac companion** under **More → Engine** first.

<p align="center">
  <img src="../app-screens/91-usb-pending.png" width="240" alt="A request is saved. The page explains what to do on the Mac and waits for its result.">
  <img src="../app-screens/67-mac-helper.png" width="240" alt="Sending the helper to the Mac, once.">
  <img src="../app-screens/91-usb-completed.png" width="240" alt="The Mac reports a completed backup with a fresh manifest. No restore was tested.">
</p>

## Use it

1. Create a request and save it to Files, then AirDrop it to your Mac. Send the Mac helper across too, the first time. It ships inside Assay.
2. Connect this iPhone by USB, unlock it and approve Trust if asked. On the Mac, open **Assay USB Backup.command** and choose the request. Press Return to name the folder `My-iPhone`, or type another name, then type **BACK UP**.
3. When it stops, bring the small result file back to Files and open it in Assay. Leave the backup itself on the Mac.

A folder name you’ve used before updates that backup, so pick a new one if the old backup is your only good copy. The backup is encrypted only if you’ve already turned that on for this iPhone.

| Result | What the Mac says |
| --- | --- |
| Backup completed | The backup tool succeeded and left a fresh, finished manifest. |
| Finished, not verified | The tool succeeded, but the manifest wasn’t fresh or couldn’t be checked. |
| Failed or cancelled | Nothing to rely on. Keep your last good backup. |

You need Python 3.8 or later and `libimobiledevice` on the Mac. The helper installs nothing. [More about the helper](../../Mac/usb-backup/README.md).

**Prefer Finder?** Connect the iPhone and use **Finder → your iPhone → General → Back Up Now**. You don’t need Assay for that.

## Limits

- This is Apple’s ordinary backup. It isn’t a rollback for system settings.
- The result is the Mac’s own report. It isn’t signed, no restore is tested, and it can’t prove that everything came across. Open only results from your own Mac.
- Each request works once.
- The helper’s checks use made-up data. It hasn’t been tried with an iPhone and a cable yet.

## In the code

`App/Features/USBHandoff` and `Mac/usb-backup`. Checks: `tests/usb-handoff`, and the Python tests beside the helper.
