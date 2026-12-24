# Testing

## Review renders (no install needed)
1. GitHub › **Actions** › **Assay iOS CI** › **Run workflow**, mode `screenshots`.
2. Wait ~10 min. Open the run › **Artifacts** › `Assay-screens`.
3. Pick a smaller `capture_set` (`pages`, `states` or `themes`) to photograph one part of the app sooner, or `sizes` for the smallest and the largest iPhone. Copies of the latest set are kept in [`docs/app-screens/`](app-screens/README.md).
4. Set `system` to `18` to see the app on iOS 18, where the bars look different. `17` is the oldest version Assay runs on. The run downloads it first, so allow another ten minutes.
5. Each picture is taken once the screen has stopped changing. A page that comes out empty fails the run and is named at the end of the log. The pictures are uploaded either way.

## Install on your iPhone
1. Run the workflow with mode `ipa`.
2. Download `Assay-unsigned-ipa`.
3. Sign it with your own certificate (Sideloadly, your signing tool or Signet once it lands) and install.

## What works in which build
| Area | Simulator | Your iPhone, unsigned → self-signed |
|---|---|---|
| UI, themes, motion | ✅ | ✅ |
| Demo engine (sample device) | ✅ | ✅ (labelled **Demo**) |
| On-device facts (model, iOS, storage, battery) | partial | ✅ |
| Bluetooth / local network | ✗ | ✅ after permission |
| Loopback tunnel, system backup, real tweak writes | Not included | Not included; importing a pairing file or re-signing will not enable them in this version. Choose Demo for the simulated flow. |
| StoreKit Pro | ✅ with `Assay.storekit` | sandbox only |

Anything running on the Demo engine shows a **Demo** tag. Nothing is presented as live device data unless it was observed.
