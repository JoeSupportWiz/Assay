# Crash review

Reads one crash report and says in plain words how the app stopped. It doesn’t guess why.

**Where:** **Lab → Read a crash report**

<p align="center">
  <img src="../app-screens/68-crash-review.png" width="240" alt="Where to find a crash report on your iPhone.">
  <img src="../app-screens/68-crash-example.png" width="240" alt="A made-up report: a memory access failed, on thread 2 of 2.">
</p>

## Use it

1. In Settings, open **Privacy & Security → Analytics & Improvements → Analytics Data**.
2. Open the app’s report from around the time it stopped, then **Share → Save to Files → On My iPhone**.
3. Back in Assay, tap **Choose an .ips file**. You can look at a made-up report first.

You don’t need to turn on analytics sharing or collect a sysdiagnose.

## What you get

- The iOS version, the kind of exception with a one-line explanation, the signal and what ended the app.
- Which thread crashed, counted from one, out of how many.
- **Unknown** when a value isn’t recognised or can’t be checked. **Unavailable** when the report leaves it out.

“An attempted memory access failed” describes how the app stopped. It doesn’t say which part is at fault or whether your iPhone is healthy.

## Privacy

Assay reads the file on this phone and keeps no copy. The summary leaves out file names, paths, process names, IDs, addresses, times and stack traces. Before you share it you read the exact text, and only that text is shared.

## Limits

- One `.ips` file at a time, up to 5 MB, from an app crash (report types 109 and 309). Memory, panic and other analytics reports aren’t read.
- No symbolication, no log browser, no background scan.

## In the code

`App/Features/CrashReview/CrashReview.swift` does the reading and doesn’t depend on the interface. Checks: `tests/crash-review`.
