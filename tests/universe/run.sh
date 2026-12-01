#!/bin/bash
# Compiles every template with generated texts, with and without procrustes,
# and compares the PDFs (see README.md). Usage: tests/universe/run.sh [DIR]
# Needs typst, and Python with PyMuPDF: PYTHON="uv run -q --with pymupdf python".
HERE="$(cd "$(dirname "$0")" && pwd)"
DIR="${1:-$HERE/output}"
export HERE DIR PY="${PYTHON:-python3}"
"$HERE/setup.sh" "$DIR"
one() {
  t=$1; p=$2; s=$3; n=$t-$p-$s; W="$DIR/work/$n"
  rm -rf "$W"; mkdir -p "$W"; cp -R "$DIR/tpl/$t/." "$W/"
  python3 "$HERE/genbody.py" $p $s > "$W/body.typ"; cd "$W"
  typst compile wrap-base.typ base.pdf 2> base.err || { echo "{\"name\": \"$n\", \"error\": \"base: $(grep -m1 error base.err | tr '"' "'")\"}"; return; }
  typst compile wrap-flush.typ flush.pdf 2> flush.err || { echo "{\"name\": \"$n\", \"error\": \"flush: $(grep -m1 error flush.err | tr '"' "'")\"}"; return; }
  w=$(grep "^warning" flush.err | grep -v -F -f <(grep "^warning" base.err; echo "@@none@@") | head -2 | tr '"\n' "' ")
  br=$(typst eval 'query(<procrustes-flow-break>).map(m => str(m.location().page())).join(",")' --in wrap-flush.typ 2>/dev/null | tr -d '"')
  typst eval 'query(<region-bottom>).map(m => m.location().position())' --in wrap-flush.typ > probes.json 2>/dev/null
  typst eval 'query(<procrustes-x-end>).map(m => m.location().position())' --in wrap-flush.typ > ends.json 2>/dev/null
  # With all stretch zero, procrustes must leave the layout exactly as it is.
  sed -e 's/plus: 1pt/plus: 0pt/g; s/calc.max(1, 5 - level) \* 1pt/0pt/' wrap-flush.typ > wrap-zero.typ
  z=$(typst compile wrap-zero.typ zero.pdf 2>/dev/null && $PY "$HERE/samepdf.py" base.pdf zero.pdf || echo error)
  $PY "$HERE/analyze.py" base.pdf flush.pdf $n "$br" probes.json | sed "s/}\$/, \"warn\": \"$w\", \"zero\": \"$z\"}/"
}
export -f one
for t in $(ls "$DIR/tpl"); do for p in prose headings mixed floats footnotes; do for s in 1 2; do
  echo "$t $p $s"
done; done; done | xargs -P 8 -L 1 bash -c 'one "$@"' _ > "$DIR/results.jsonl"
python3 "$HERE/summ.py" "$DIR/results.jsonl"
python3 "$HERE/cats.py" "$DIR/results.jsonl" | grep -v "^     "
