#!/bin/bash
# Downloads the templates in templates.txt with `typst init` and makes, for
# each, wrap-base.typ (the template's preamble and body.typ) and
# wrap-flush.typ (the same with procrustes). Also makes two plain Typst
# "templates" with one and two columns. Usage: tests/universe/setup.sh [DIR]
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
DIR="${1:-$HERE/output}"; mkdir -p "$DIR/tpl"; cd "$DIR/tpl"
while read name version; do
  [ -d "$name" ] || typst init "@preview/$name:$version" "$name" >/dev/null
done < "$HERE/templates.txt"
mkdir -p plain-1col plain-2col
printf '#set page(paper: "a4")\n#set par(justify: true)\n#set heading(numbering: "1.1")\n' > plain-1col/main.typ
printf '#set page(paper: "us-letter", columns: 2)\n#set par(justify: true, first-line-indent: 1em)\n#set text(10pt)\n#set heading(numbering: "1.1")\n' > plain-2col/main.typ
python3 "$HERE/mkwrap.py" */
