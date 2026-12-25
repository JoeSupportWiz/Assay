# Assay builds

Fetches an unsigned build of Assay from this repository and checks it before you keep it.

**Where:** **Studio → Signet → Assay builds**, or **More → Browse Assay builds**

<p align="center">
  <img src="../app-screens/28-build-library-light.png" width="240" alt="The page before a token is entered.">
  <img src="../app-screens/93-builds-listed.png" width="240" alt="Three builds, by when they were made, with what to know before downloading one.">
  <img src="../app-screens/93-builds.png" width="240" alt="One build, checked and ready to save.">
</p>

## Use it

1. Make a [fine-grained GitHub token](https://github.com/settings/personal-access-tokens) for this repository alone, with **Actions: Read**. It stays in memory while the page is open.
2. Tap **List available builds** and choose one by when it was built.
3. Assay downloads it and accepts it only if the workflow, the source revision and the SHA-256 all match, and it holds one Assay app with the bundle ID it expects.
4. Save the IPA, then open it in [Signet](signet.md).

## Limits

- The build is unsigned, so iOS won’t install it until you sign it.
- A match shows that the file is the one GitHub built from that revision. It says nothing about an Apple signature.
- Builds expire on GitHub, and only runs made with the `ipa` option have one. Assay lists those made from `main`. [How to make one](../TESTING.md#make-an-unsigned-build).

## In the code

`App/Features/BuildLibrary`. Checks: `tests/build-library`.
