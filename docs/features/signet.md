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
4. **Profile expiry** puts every profile on one line. **Share expiry calendar (.ics)** makes a file with reminders 14 days before, 3 days before and at expiry. Nothing reaches your calendar until you import it.
5. **Build receipt** gives you a short version as text: the app, each target, its profile and expiry date, and the file’s SHA-256. The problems Signet found aren’t in it.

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
| May this app be signed? | Apple’s profile and a matching certificate, for each target. Signet checks the profile. [Signer preflight](signer-preflight.md) checks the certificate. |
| Is the signature genuine? | Not checked here. Signet reads what a profile claims, not proof that Apple issued it. |
| Will it install? | iOS decides. Signet doesn’t sign or install anything. |
| May it use Bluetooth or your network? | You, when iOS asks. Signing again doesn’t grant it. |

## Limits

- Files up to 2 GB. Damaged archives, ZIP64, encrypted entries and paths that try to climb out of the archive are refused or skipped, with a note.
- Entitlements inside a universal program, or in a program over 8 MB, show as Unknown. If they’re stored only in Apple’s binary format, Signet says “DER only · not decoded”.
- The kind of profile, such as Development or Ad hoc, is inferred. Apple doesn’t label it.
- A matching key doesn’t prove that its values match.
- Nothing is unpacked to storage. Certificates and device IDs are counted, not kept or exported.

## In the code

`App/Features/Signet`. `SignetZip` reads the archive, `SignetInspector` collects what’s in it, `SignetModels` holds the checks and `SignetBinaryEvidence` reads the program. Checks: `tests/macho` for the program, `tests/canvas` and `tests/build-library` for the ZIP reader. The profile checks have none yet.

Next: [Signer preflight](signer-preflight.md), [Developer team](developer-team.md), [Assay builds](assay-builds.md)
