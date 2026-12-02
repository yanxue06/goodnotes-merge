# goodnotes-merge

Back up a GoodNotes library without losing the notebooks that fail to export.

GoodNotes 4 (and later versions) can export your whole library as a zip in **GoodNotes format** (editable) or as **PDF** (read-only ink). The GoodNotes-format export sometimes errors on a few documents, often ones built on imported PDFs, and they silently go missing from the zip.

This script merges the two exports into one complete set:

- every notebook that exported correctly stays as an editable `.goodnotes` file
- every notebook that is missing or broken in the GoodNotes export is filled in from the PDF export

## Usage

1. In GoodNotes, select all documents and export them **twice**: once in GoodNotes format and once as PDF. Save both zips somewhere you can reach from a Mac (iCloud Drive, AirDrop, Google Drive).
2. Put both zips and `merge_goodnotes.sh` in one folder (e.g. Downloads).
3. In Terminal:

   ```sh
   cd ~/Downloads
   bash merge_goodnotes.sh
   ```

   The script detects which zip is which by looking at what's inside. To name them yourself:

   ```sh
   bash merge_goodnotes.sh "Documents.zip" "Documents 2.zip"   # GoodNotes zip first, PDF zip second
   ```

4. Import `Merged Notes.zip` into GoodNotes (**+ New → Import**).

## Output

| File | What it is |
|---|---|
| `Merged Notes/` | the merged library, with folder structure kept |
| `Merged Notes.zip` | the same, zipped for importing |
| `merge_report.txt` | which notebooks were kept as GoodNotes, filled in from PDF, or skipped as broken |

## How it decides

- A notebook is matched across the two exports by its path and name (`Folder/Lecture 3.goodnotes` ↔ `Folder/Lecture 3.pdf`), falling back to name alone if the folders differ.
- A `.goodnotes` file counts as broken if it's empty or if it is a zip that fails an integrity test. Anything else is kept as-is.
- Notebooks filled in from PDF keep all pages and your handwriting, but the old ink is flattened: you can write on top of it, but you can't erase or move it.

## Requirements

macOS, using the built-in `bash`, `unzip` and `ditto`. It also runs on Linux, using `unzip` and `zip`.

## Tests

```sh
bash tests/run_tests.sh
```

Builds fake exports (including a broken file, an empty file, nested folders, package-style notebooks and non-ASCII names) and checks the merge result.

## Limitations

- The script can't read GoodNotes' ink format, so it can't check whether a `.goodnotes` file that looks valid actually opens. Spot-check a few after importing.
- If two notebooks in different folders share a name and the folder structures of the two exports differ, the name-only fallback may pair them wrongly. The report lists every decision so you can check.

## License

MIT
