# Signer preflight

Checks whether a certificate and its profiles go together before you sign. It never asks for a private key.

**Where:** **Studio → Signet → Signer preflight**

<p align="center">
  <img src="../app-screens/21-signer-preflight-light.png" width="240" alt="Choose a public certificate and up to six profiles.">
  <img src="../app-screens/92-preflight.png" width="240" alt="Results for three profiles, one of which couldn’t be read.">
</p>

## Use it

1. Choose your **public** certificate, a `.cer` or `.pem` file. Not a `.p12`.
2. Choose up to six `.mobileprovision` files together. One bad file doesn’t hide the others.
3. Type the bundle ID you’re going to sign and tap **Check target**. Do it again for each extension.

For each profile you see three answers: whether your certificate is in it, whether it has expired, and whether it covers that bundle ID.

## How it decides

- **Certificate:** the SHA-256 of the whole certificate has to match one in the profile. “Not in it” is given only when the profile’s list could be read in full.
- **Bundle ID:** `com.example.*` covers `com.example.app`, but not `com.example` or `com.examplex.app`. Case matters.
- **Expiry:** compared with this iPhone’s clock when you check.
- Anything missing, damaged or unusual gives **Unknown**, not a guess.

## Limits

- It doesn’t prove that Apple issued the profile, that the certificate is still valid with Apple, that your device is on the list or that you hold the private key.
- Certificates up to 64 KB, profiles up to 2 MB, at most 32 certificates in a profile.
- Files are read on this phone and nothing is kept. **Clear selected data** empties the page and leaves your files alone.

## In the code

`App/Features/Signet/SignerPreflightRules.swift` decides, `SignerPreflightReader.swift` reads the files and `SignerPreflightEnvelope.swift` unpacks the profile. Checks: `tests/signer-preflight`.
