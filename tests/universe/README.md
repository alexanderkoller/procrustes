# procrustes with templates from Typst Universe

`run.sh` checks that procrustes works with templates it was not written for.
It downloads 18 templates from Typst Universe (`templates.txt`: papers
with one and two columns, reports, books, theses), adds two plain Typst
setups with one and two columns, and compiles each with ten generated texts,
once as is and once with procrustes applied after the template's show rule:

```typ
#show: flush-bottom.with(
  paragraphs: glue(0pt, plus: 1pt),
  headings: level => (above: glue(0pt, plus: calc.max(1, 5 - level) * 1pt), below: glue(0pt, plus: 1pt)),
)
```

```sh
PYTHON="uv run -q --with pymupdf python" tests/universe/run.sh
```

The texts (`genbody.py`) come in five profiles, two random texts each:
`prose` (long paragraphs, few headings), `headings` (many headings of three
levels, short paragraphs), `mixed` (lists, enumerations, term lists,
equations, code, quotes, tables and figures between paragraphs), `floats`
(floating figures) and `footnotes` (many footnotes). Every paragraph starts
with a token `P1.`, `P2.`, ... that marks the body.

`analyze.py` compares the two PDFs of each document and prints a JSON line:

- `n_break_diff`: in how many columns the text in the body's size differs
  between the two PDFs. procrustes should never move a line to another page
  or column. (Footnotes and captions are not compared: where they are
  depends on the stretch.)
- `short2`: completed columns of the body that do not end at the bottom of
  their region. `genbody.py` places a probe (`place(bottom + left,
  metadata(...))`) after every paragraph and element; its position is the
  bottom of the region as Typst sees it (without footnotes and bottom
  floats). Each entry gives the column, how much is missing, the last text
  of the column, the first text of the next one, how far procrustes moved the
  column's bottom, and how many paragraphs start inside the column. The
  last column of the body, columns before an explicit page break and empty
  pages are not counted.
- `above_float`: completed columns that end higher, above a floating
  figure at their bottom, with stretch there (as LaTeX's `\textfloatsep`).
  They are not counted in `short2`.
- `short`: the same, measured from the PDF alone (to the bottom margin or
  the footnote separator); less exact.
- `warn`: warnings that only the procrustes version has (e.g. a layout that
  does not converge).
- `zero`: the pages that differ from the PDF without procrustes when all
  stretch is set to zero (`wrap-zero.typ`, compared by `samepdf.py`). With
  zero stretch, procrustes must not change anything.

`summ.py` sums these up per template, and `cats.py` sorts the short columns
by what follows them and whether procrustes stretched them at all.

`summ.py` also prints how far procrustes moved the bottom of the completed
columns, to show that the texts need very different amounts of stretch
(from none to more than 50pt, e.g. in front of a large figure that moved on).

`fr-footnote.typ` shows a behavior of Typst itself that moves lines and
footnotes in a few documents: inside a `columns` container, whether a column
contains added space at all changes where a footnote goes whose reference is
at the end of the column.
