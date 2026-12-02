#!/bin/bash
# Builds fake GoodNotes + PDF exports and checks merge_goodnotes.sh output.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/merge_goodnotes.sh"
fail=0

check() { # description, condition...
  desc="$1"; shift
  if "$@"; then echo "  ok   $desc"; else echo "  FAIL $desc"; fail=1; fi
}

# ---------- case 1: flat zip-style notebooks, broken + empty + missing ----------
T="$(mktemp -d)"; B="$T/build"; R="$T/run"
mkdir -p "$B/gn/Folder" "$B/inner" "$B/pdf/Folder" "$R"
echo "page data" > "$B/inner/data.txt"
(cd "$B/inner" && zip -q ../gn/A.goodnotes data.txt && zip -q "../gn/Folder/B notes.goodnotes" data.txt \
  && zip -q "../gn/Folder/数学 笔记.goodnotes" data.txt)
printf 'PKgarbage' > "$B/gn/C.goodnotes"
: > "$B/gn/Empty.goodnotes"
(cd "$B/gn" && zip -qr "$R/Documents.zip" .)
for n in A C D Empty "Lecture 1 (slides)"; do echo "%PDF-1.4 $n" > "$B/pdf/$n.pdf"; done
echo "%PDF-1.4 B" > "$B/pdf/Folder/B notes.pdf"
echo "%PDF-1.4 m" > "$B/pdf/Folder/数学 笔记.pdf"
(cd "$B/pdf" && zip -qr "$R/Documents 2.zip" .)
cp "$SCRIPT" "$R/"
(cd "$R" && bash merge_goodnotes.sh >/dev/null)
M="$R/Merged Notes"

echo "case 1: flat export with broken, empty and missing notebooks"
check "keeps good .goodnotes"            test -f "$M/A.goodnotes"
check "keeps nested .goodnotes"          test -f "$M/Folder/B notes.goodnotes"
check "keeps non-ASCII name"             test -f "$M/Folder/数学 笔记.goodnotes"
check "replaces broken with PDF"         test -f "$M/C.pdf"
check "drops broken .goodnotes"          test ! -e "$M/C.goodnotes"
check "replaces empty with PDF"          test -f "$M/Empty.pdf"
check "fills missing from PDF"           test -f "$M/D.pdf"
check "handles spaces/parens"            test -f "$M/Lecture 1 (slides).pdf"
check "no PDF duplicate of good notebook" test ! -e "$M/A.pdf"
check "writes zip"                       test -f "$R/Merged Notes.zip"
check "writes report"                    grep -q "Filled in from PDF:           4" "$R/merge_report.txt"
rm -rf "$T"

# ---------- case 2: package-style notebooks (folders), no dir entries ----------
T="$(mktemp -d)"; B="$T/build"; R="$T/run"
mkdir -p "$B/gn/X.goodnotes/attachments" "$B/pdf" "$R"
echo data > "$B/gn/X.goodnotes/index"
echo "%PDF" > "$B/gn/X.goodnotes/attachments/slides.pdf"
(cd "$B/gn" && zip -qrD "$R/GN.zip" .)
echo "%PDF X" > "$B/pdf/X.pdf"; echo "%PDF Y" > "$B/pdf/Y.pdf"
(cd "$B/pdf" && zip -q "$R/PDFs.zip" X.pdf Y.pdf)
cp "$SCRIPT" "$R/"
(cd "$R" && bash merge_goodnotes.sh >/dev/null)
M="$R/Merged Notes"

echo "case 2: package-style notebooks"
check "auto-detects zips and keeps package" test -f "$M/X.goodnotes/index"
check "keeps package contents intact"        test -f "$M/X.goodnotes/attachments/slides.pdf"
check "doesn't pull package PDFs out"        test ! -e "$M/slides.pdf"
check "no PDF duplicate of package"          test ! -e "$M/X.pdf"
check "fills missing from PDF"               test -f "$M/Y.pdf"
rm -rf "$T"

echo
if [ "$fail" -eq 0 ]; then echo "All tests passed."; else echo "Some tests failed."; exit 1; fi
