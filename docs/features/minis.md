# Analyse with Minis

Prepares a report about this iPhone that you read in full, then hand to the Minis app or anyone else you like.

**Where:** **Lab → Analyse with Minis**, or from Alchemy

<p align="center">
  <img src="../app-screens/16-minis-light.png" width="240" alt="What the report will hold, before it’s prepared.">
  <img src="../app-screens/17-minis-review-light.png" width="240" alt="The whole report, ready to read.">
  <img src="../app-screens/95-minis-reviewed.png" width="240" alt="Reviewed, with ways to hand it over.">
</p>

## Use it

1. Choose what goes in. You can add up to 20 receipt summaries, and on an iPhone a backup log, from which Assay keeps counts only.
2. Tap **Prepare report**. The review opens with the complete JSON. If you close it, **Review the report** brings it back.
3. Tap **Use this report**. Copying and sharing open up only now.
4. **Copy report and open Minis** puts the report and a suggested prompt on the clipboard for three minutes and opens a new chat. You paste it and send it yourself. Or share the JSON, or save it to Files.

The report never holds your name, identifiers, file paths, log lines or the values inside a receipt. Assay sends nothing by itself. Minis is a separate app and may use a hosted model.

## Compare reports over time

Minis can read reports you’ve saved, through a small read-only server.

1. In Files, make a folder called **Assay Reports** and save each report there.
2. In Minis, open **Settings → Mount External Folders**, choose that folder, name the mount `Assay Reports` and leave **Allow writes** off. Mount that folder alone, not all of Documents.
3. From a copy of this repository in Minis, run `sh integrations/minis/setup.sh`. It registers the server and won’t replace one that’s already there.

| Tool | What it returns |
| --- | --- |
| `assay_status` | How many reports there are, when the oldest and newest were made, how old the newest is and how many files were skipped |
| `assay_latest` | The newest report, with how each value is known |
| `assay_compare` | What differs between the two newest reports, and how far apart they are |

Pass `{"engine":"demo"}` for reports from the sample device. The server can’t run commands, open other paths or write. To switch it off, run `minis-mcp-cli disable assay-reports` and remove the mount.

## Limits

- A report is a snapshot. Two reports from the same engine may still come from different phones, because identifiers are left out.
- Counts from a log can mix several runs. They aren’t timings for one backup, and no recognised lines doesn’t mean a healthy one.

## In the code

`App/Features/Minis` and `integrations/minis`. Checks: `python3 -m unittest discover -s integrations/minis/tests`.
