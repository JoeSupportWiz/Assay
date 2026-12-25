# File Vault

Keeps exact copies of files you choose, so you can get back to yesterday’s version.

**Where:** **Lab → File Vault**, or in Demo the yellow row on Home

<p align="center">
  <img src="../app-screens/19-file-vault-light.png" width="240" alt="File Vault before the first checkpoint, with what fits.">
  <img src="../app-screens/90-file-vault.png" width="240" alt="Dated checkpoints, with how much of each was already stored.">
</p>

## Use it

1. Tap **Choose files to save** and pick up to 32 files: 16 MB each, 64 MB together. A dated checkpoint appears once every copy has been checked.
2. After you edit a file, choose it again to keep the new version too. Assay doesn’t watch the original.
3. To go back, open the earlier checkpoint, tap **Restore** beside the file and choose a folder. If a file of that name is already there, Assay stops. Choose another folder to keep both.

Turn on **Live Activity** to see the last reported step on the Lock Screen. It never shows file names, and it doesn’t keep Assay running. If iOS has Live Activities off for Assay, the page says so.

**Keep important copies outside Assay too.** Deleting the app deletes the vault, and the vault isn’t part of an iPhone backup.

## How it works

- Copies sit in Assay’s own storage, named by their SHA-256 hash, so the same contents are stored once however many checkpoints use them.
- Every stored copy is read back before the checkpoint counts, one from an earlier checkpoint too. If one file fails, the whole checkpoint is dropped.
- A restore writes to a new temporary file in your folder, checks it, then gives it its name without replacing anything.
- Contents come back exactly. Dates, tags and permissions don’t.

## Limits

- It covers the files you pick, not a folder, another app’s data or the iPhone.
- It checks the copy on this phone. It can’t check that a cloud folder has finished syncing.
- It isn’t encrypted separately from the rest of the app’s storage.

For the whole phone, use Finder or [a USB backup](usb-backup.md).

## In the code

`App/Features/FileVault/VaultStore.swift` keeps the copies and `VaultIO.swift` reads and writes them. Checks: `tests/file-vault` covers reuse, restore, name clashes, damaged copies and a checkpoint that fails half-way.
