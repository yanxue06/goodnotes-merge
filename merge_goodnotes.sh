#!/bin/bash
# Merge a GoodNotes-format export and a PDF export of the same library.
# Keeps every notebook as .goodnotes when that export worked, and fills in
# the PDF version for any notebook that is missing or broken in the
# GoodNotes export.
#
# Usage (in Terminal, from the folder holding both zips and this script):
#   bash merge_goodnotes.sh                       # auto-detects the two zips
#   bash merge_goodnotes.sh GOODNOTES.zip PDF.zip # or name them yourself

set -u
cd "$(dirname "$0")" || exit 1

list_zip() { unzip -Z1 "$1" 2>/dev/null; }

count_gn()  { list_zip "$1" | grep -Eci '\.goodnotes(/|$)'; }
count_pdf() { list_zip "$1" | grep -vi '\.goodnotes/' | grep -ci '\.pdf$'; }

GN_ZIP="${1:-}"
PDF_ZIP="${2:-}"

if [ -z "$GN_ZIP" ] || [ -z "$PDF_ZIP" ]; then
  best_gn=0; best_pdf=0
  for z in *.zip; do
    [ -f "$z" ] || continue
    case "$z" in "Merged Notes.zip") continue ;; esac
    g=$(count_gn "$z"); p=$(count_pdf "$z")
    if [ "$g" -gt "$p" ] && [ "$g" -gt "$best_gn" ]; then GN_ZIP="$z"; best_gn=$g; fi
    if [ "$p" -gt "$g" ] && [ "$p" -gt "$best_pdf" ]; then PDF_ZIP="$z"; best_pdf=$p; fi
  done
fi

if [ -z "$GN_ZIP" ] || [ -z "$PDF_ZIP" ]; then
  echo "Couldn't find both zips in this folder."
  echo "Put the GoodNotes-format zip and the PDF zip next to this script, or run:"
  echo "  bash merge_goodnotes.sh GOODNOTES.zip PDF.zip"
  exit 1
fi

echo "GoodNotes export: $GN_ZIP"
echo "PDF export:       $PDF_ZIP"

WORK="$(mktemp -d)"
GN_DIR="$WORK/gn"; PDF_DIR="$WORK/pdf"
OUT="Merged Notes"
REPORT="merge_report.txt"
mkdir -p "$GN_DIR" "$PDF_DIR"

extract() {
  if command -v ditto >/dev/null 2>&1; then ditto -x -k "$1" "$2"
  else unzip -q "$1" -d "$2"; fi
}

echo "Unzipping (a 1 GB export can take a minute)..."
extract "$GN_ZIP" "$GN_DIR" || { echo "Couldn't unzip $GN_ZIP"; exit 1; }
extract "$PDF_ZIP" "$PDF_DIR" || { echo "Couldn't unzip $PDF_ZIP"; exit 1; }
rm -rf "$GN_DIR/__MACOSX" "$PDF_DIR/__MACOSX"

# A .goodnotes counts as broken if it is empty, or if it is a zip that fails
# its integrity test. Anything else is kept as-is.
is_broken() {
  f="$1"
  if [ -d "$f" ]; then
    [ -z "$(ls -A "$f" 2>/dev/null)" ] && return 0
    return 1
  fi
  [ -s "$f" ] || return 0
  if [ "$(head -c 2 "$f")" = "PK" ]; then
    unzip -tq "$f" >/dev/null 2>&1 || return 0
  fi
  return 1
}

if [ -e "$OUT" ]; then
  echo "\"$OUT\" already exists here. Rename or delete it, then run again."
  exit 1
fi
mkdir -p "$OUT"
: > "$REPORT.tmp_kept"; : > "$REPORT.tmp_filled"; : > "$REPORT.tmp_broken"

# 1) Copy every working .goodnotes file.
while IFS= read -r -d '' f; do
  rel="${f#$GN_DIR/}"
  if is_broken "$f"; then
    echo "$rel" >> "$REPORT.tmp_broken"
    continue
  fi
  mkdir -p "$OUT/$(dirname "$rel")"
  cp -R "$f" "$OUT/$rel"
  echo "$rel" >> "$REPORT.tmp_kept"
done < <(find "$GN_DIR" -iname '*.goodnotes' -prune -print0)

# 2) For each PDF, add it only if there's no working .goodnotes of the same name.
while IFS= read -r -d '' f; do
  rel="${f#$PDF_DIR/}"
  stem="${rel%.*}"
  base="$(basename "$stem")"
  have=""
  # same path in the merged folder?
  for cand in "$OUT/$stem.goodnotes" "$OUT/$stem.GOODNOTES"; do
    [ -e "$cand" ] && have=1
  done
  # same name anywhere else in the merged folder?
  if [ -z "$have" ]; then
    hit=$(find "$OUT" -iname "$base.goodnotes" -prune -print 2>/dev/null | head -n 1)
    [ -n "$hit" ] && have=1
  fi
  if [ -z "$have" ]; then
    mkdir -p "$OUT/$(dirname "$rel")"
    cp "$f" "$OUT/$rel"
    echo "$rel" >> "$REPORT.tmp_filled"
  fi
done < <(find "$PDF_DIR" -path '*.goodnotes' -prune -o -iname '*.pdf' -type f -print0)

kept=$(wc -l < "$REPORT.tmp_kept" | tr -d ' ')
filled=$(wc -l < "$REPORT.tmp_filled" | tr -d ' ')
broken=$(wc -l < "$REPORT.tmp_broken" | tr -d ' ')

{
  echo "Merge report"
  echo "GoodNotes export: $GN_ZIP"
  echo "PDF export:       $PDF_ZIP"
  echo
  echo "Kept as GoodNotes (editable): $kept"
  echo "Filled in from PDF:           $filled"
  echo "Broken GoodNotes files skipped (PDF used instead if one existed): $broken"
  echo
  echo "== Filled in from PDF =="
  sort "$REPORT.tmp_filled"
  echo
  echo "== Broken .goodnotes files =="
  sort "$REPORT.tmp_broken"
  echo
  echo "== Kept as GoodNotes =="
  sort "$REPORT.tmp_kept"
} > "$REPORT"
rm -f "$REPORT.tmp_kept" "$REPORT.tmp_filled" "$REPORT.tmp_broken"

echo "Zipping the merged folder..."
if command -v ditto >/dev/null 2>&1; then
  ditto -c -k --sequesterRsrc --keepParent "$OUT" "Merged Notes.zip"
else
  zip -qr "Merged Notes.zip" "$OUT"
fi
rm -rf "$WORK"

echo
echo "Done."
echo "  Kept as GoodNotes: $kept"
echo "  Filled from PDF:   $filled"
echo "  Broken skipped:    $broken"
echo "Output: \"$OUT\" folder, \"Merged Notes.zip\", and $REPORT"
