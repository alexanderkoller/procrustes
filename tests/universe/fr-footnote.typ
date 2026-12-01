// Typst alone, without procrustes: inside a `columns` container (which many
// templates put around the body), whether a column contains added space
// changes where a footnote goes whose reference is near the end of the
// column. The space below is how procrustes stretches between paragraphs: the
// natural spacing as strong spacing plus fractional spacing, which at
// `0fr` gives exactly the natural layout. Compare `--input add=0fr` (the
// natural layout: the line with the reference is on page 2, its footnote
// on page 1) with `--input add=1fr` (the line on page 1, the footnote on
// page 2). Fixed space (`--input add=2pt`) moves them the same way.
// Without the container (`--input container=0`), fractional space does
// not move them, but fixed space does. (Note that the natural layout
// already separates the footnote from its reference.)
#set page(height: 300pt, width: 300pt)
#let add = eval(sys.inputs.at("add", default: "0fr"))
#let container = sys.inputs.at("container", default: "1") == "1"

#let body = [
  #lorem(36)

  #lorem(30)
  #context v(par.spacing)
  #if type(add) == fraction { v(add, weak: true) } else { v(add) }

  The reference#footnote[The footnote. #lorem(20)] is in the first line of
  this paragraph, which goes on for a while. #lorem(60)
]
#if container { columns(1, body) } else { body }
