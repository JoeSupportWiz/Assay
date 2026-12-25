# Test bench

A short checklist to run before and after an iOS update, so you can see what moved.

**Where:** **Lab → Test bench**

<p align="center">
  <img src="../app-screens/69-bench.png" width="240" alt="The checklist: three ready-made ones, and a switch for each check.">
  <img src="../app-screens/69-bench-run.png" width="240" alt="After a run: what changed since last time.">
</p>

Choose any of the four checks and run them.

| Check | Looks at |
| --- | --- |
| System version | The iOS version the engine reports |
| Power & temperature | Low Power Mode and thermal state |
| File checkpoints | How many checkpoints [File Vault](file-vault.md) holds. Not read on the sample device |
| Verified preferences | How many changes were read back |

Each result sits next to the last one from the same engine. When iOS has changed in between, Assay says so and suggests checking old presets again.

## Limits

- Running the checklist doesn’t start a backup, change a setting or contact a server.
- A check you didn’t choose hasn’t passed. It didn’t run.
- Assay keeps up to 20 runs in this installation. It compares by engine, because iOS gives apps no lasting hardware identifier.

## In the code

`App/Features/TestBench`. Checks: `tests/test-bench`.
