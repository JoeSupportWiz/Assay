# Developer team

Asks Apple for a development profile for one app and one device, through Apple’s own API.

**Where:** **Studio → Signet → Developer team**

<p align="center">
  <img src="../app-screens/22-apple-team-light.png" width="240" alt="Issuer ID, key ID and what happens to the key.">
  <img src="../app-screens/94-team.png" width="240" alt="The question before Apple is asked to create the profile.">
  <img src="../app-screens/94-team-profile.png" width="240" alt="The profile Apple returned, not saved yet.">
</p>

## Use it

1. Enter the issuer ID and key ID from App Store Connect and choose your team’s `.p8` key. Nothing is sent yet.
2. Tap **Load team from Apple**. Assay reads your app IDs, current development certificates and enabled devices.
3. Choose one of each, name the profile and tap **Review profile request**.
4. **Create development profile** asks Apple to make it. Save it to Files before you leave the page, because Assay doesn’t keep it. If you forget, it’s in your Apple account.

**Step 4 changes your developer account.** It makes one new profile. It doesn’t change identifiers, capabilities or certificates, and it never happens by itself.

## What happens to the key

- It stays in memory while the page is open and is never saved.
- Apple gets a token that lasts five minutes, not the key.
- Requests go only to Apple’s API over HTTPS. Redirects are refused.
- Assay never asks for your Apple ID password.

## Limits

- It doesn’t sign or install an app. A `.p8` key is for the API; it isn’t a signing certificate. Choosing a certificate doesn’t mean its private key is on this iPhone.
- It lists explicit app IDs, not wildcards.
- Your role, Apple’s agreements and account limits decide whether a request succeeds. CI checks the token and the request with a throwaway key and never contacts Apple, so this hasn’t been tried on a live account.
- The profile holds device and team identifiers. Keep it private.

## In the code

`App/Features/AppleTeam/TeamPortal.swift`. Checks: `tests/apple-team`. Apple’s pages: [create a profile](https://developer.apple.com/documentation/appstoreconnectapi/post-v1-profiles), [bundle IDs](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-bundleids), [certificates](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-certificates), [devices](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-devices).
