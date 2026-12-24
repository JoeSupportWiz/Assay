# Signet

Opens an app file and shows what each part of it asks for, what its profiles allow and when they run out. No Apple account needed.

**Where:** **Studio → Signet**

<p align="center">
  <img src="../app-screens/14-signet-light.png" width="240" alt="A sample app with one problem and a line of expiry dates.">
  <img src="../app-screens/76-signet-target.png" width="240" alt="One extension: what needs attention and what passed.">
  <img src="../app-screens/77-signet-matrix.png" width="240" alt="Entitlements down the side, targets across the top.">
</p>

## Use it

1. Open the **Sample build**, or tap **Choose .ipa file** for an `.ipa` or a zipped `.app`.
2. Open the app, then each extension inside it. A pass for the app says nothing about its widget.
3. Compare them in the **Entitlement matrix** and **Requested vs allowed**.
4. **Profile expiry** puts every profile on one line and saves reminders for your calendar: 14 days before, 3 days before and on the day.
5. **Build receipt** gives you the whole report as text, with the file’s SHA-256.

## What it checks

- The bundle ID against the profile’s app ID.
- Whether the profile has run out, or will within 30 or 7 days.
- Whether each target has its own profile, app groups and privacy manifest.
- Entitlements the kind of extension needs, such as Network Extension for a tunnel.
- Entitlements in the program itself, read from its code signature where the format allows.
- `get-task-allow` left on in a distribution profile, and whether a signature is there at all.

Every result is marked Observed, Inferred or Unknown. **Unknown isn’t a pass.**

## Four different things

| Question | Who decides |
| --- | --- |
| May this app be signed? | Apple’s profile and a matching certificate, for each target. Signet compares them. |
| Is the signature genuine? | Not checked here. Signet reads what a profile claims, not proof that Apple issued it. |
| Will it install? | iOS decides. Signet doesn’t sign or install anything. |
| May it use Bluetooth or your network? | You, when iOS asks. Signing again doesn’t grant it. |

## Limits

- Files up to 2 GB. Damaged archives, ZIP64, encrypted entries and paths that try to climb out of the archive are refused or skipped, with a note.
- Entitlements inside a universal program, or stored only in Apple’s binary format, show as Unknown.
- The kind of profile, such as Development or Ad hoc, is inferred. Apple doesn’t label it.
- A matching key doesn’t prove that its values match.
- Nothing is unpacked to storage. Certificates and device IDs are counted, not kept or exported.

## In the code

`App/Features/Signet`. `SignetZip` reads the archive, `SignetInspector` runs the checks and `SignetBinaryEvidence` reads the program. Checks: `tests/macho` and `tests/canvas`, which share the ZIP reader.

Next: [Signer preflight](signer-preflight.md), [Developer team](developer-team.md), [Assay builds](assay-builds.md)
