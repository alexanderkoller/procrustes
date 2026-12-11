#import "../../lib.typ": flush-bottom, glue, grid-gap, snap-block, snap-figure

#let mode = sys.inputs.at("mode", default: "grid") // "none" | "classic" | "grid"

#let fs = 12pt
#let lh = 14.5pt
#let leading = lh - fs
#let m-top = 95pt
#let m-bottom = 297mm - m-top - (fs + 44 * lh) // 45 lignes exactes jusqu'à la marge basse
#let m-x = 2.5cm

// Overlay automatique : grille grise + ligne pointillée de marge basse
// + rouge sur les lignes hors grille et l'espace vide en bas de colonne.
#let compare-overlay = context {
  let page-num = here().position().page
  let text-height = page.height - m-top - m-bottom
  let text-width = page.width - 2 * m-x
  let g = columns.gutter
  let col-gutter = if type(g) == relative {
    g.length.to-absolute() + g.ratio * text-width
  } else if type(g) == ratio {
    g * text-width
  } else {
    g.to-absolute()
  }
  let col-w = (text-width - col-gutter) / 2
  let first-baseline = m-top + fs
  let n-lines = calc.floor((text-height + leading + 0.01pt) / lh)
  let y-target = first-baseline + (n-lines - 1) * lh

  // 1. Grille de base discrète
  for i in range(n-lines) {
    place(
      top + left,
      dy: first-baseline + i * lh,
      line(length: 100%, stroke: 0.25pt + luma(215)),
    )
  }

  // 2. Ligne pointillée de marge basse
  place(
    top + left,
    dy: y-target,
    line(
      length: 100%,
      stroke: (paint: rgb("#8b3a3a"), thickness: 0.8pt, dash: (5pt, 4pt)),
    ),
  )

  // 3. Analyse des lignes de paragraphe sur la page courante
  let markers = query(<cmp-line>)
    .map(m => m.location().position())
    .filter(p => p.page == page-num)

  let err-fill = rgb("#d9534f").transparentize(78%)

  for col in (0, 1) {
    let col-x = m-x + col * (col-w + col-gutter)
    let mid-x = m-x + text-width / 2
    let col-ys = markers
      .filter(p => if col == 0 { p.x < mid-x } else { p.x >= mid-x })
      .map(p => p.y.to-absolute())

    // 3a. Lignes hors grille (écart > 0.35pt par rapport à la baseline la plus proche)
    for y in col-ys {
      let steps = (y - first-baseline) / lh
      let err = calc.abs((steps - calc.round(steps)) * lh)
      if err > 0.35pt {
        place(
          top + left,
          dx: col-x,
          dy: y - fs * 0.85,
          rect(width: col-w, height: fs * 1.05, fill: err-fill, stroke: none),
        )
      }
    }

    // 3b. Espace vide laissé en bas de colonne (au-dessus de la marge basse)
    if col-ys.len() > 0 {
      let y-last = calc.max(..col-ys)
      let gap = y-target - y-last
      if gap > 2pt {
        place(
          top + left,
          dx: col-x,
          dy: y-last + 2pt,
          rect(width: col-w, height: gap - 2pt, fill: err-fill, stroke: none),
        )
      }
    }
  }
}

#set page(
  paper: "a4",
  columns: 2,
  margin: (top: m-top, bottom: m-bottom, x: m-x),
  background: compare-overlay,
)
#set text(font: "Libertinus Serif", size: fs, top-edge: 1em, bottom-edge: "baseline")
#set par(leading: leading, spacing: grid-gap(2, lh, fs), justify: true, first-line-indent: 10pt)

// Marqueur de hauteur nulle calé exactement sur la baseline de chaque ligne
#set par.line(
  number-clearance: 0pt,
  numbering: _ => box(width: 0pt, height: 0pt)[#metadata(none)<cmp-line>],
)
#show heading: set par.line(numbering: none)
#show figure: set par.line(numbering: none)

#show: it => if mode != "none" {
  flush-bottom(
    paragraphs: glue(0pt, plus: 1pt),
    headings: level => (above: glue(0pt, plus: 2pt), below: glue(0pt, plus: 1pt)),
    grid: if mode == "grid" { (line-height: lh, par-lines: 2, debug: false) } else { none },
    it,
  )
} else { it }

#show heading: it => if mode == "grid" {
  snap-block(
    it,
    above: 2,
    below: 2,
    alignment: if it.level == 1 { top + left } else { bottom + left },
    sticky: true,
  )
} else { it }
#show math.equation.where(block: true): it => if mode == "grid" {
  snap-block(it, alignment: horizon + center)
} else { it }
#show figure: it => if mode == "grid" {
  snap-figure(it)
} else { it }

= Baseline Grid with Flush Bottoms

#lorem(35)

#lorem(30)

== First Section

#lorem(30)

$ frac(partial u, partial t) + (u dot nabla) u = -frac(1, rho) nabla p + nu nabla^2 u $

#lorem(50)

#figure(
  rect(width: 100%, height: 5.8cm, fill: luma(230), stroke: 0.5pt)[Tall figure],
  caption: [Pushed to column 2, leaving vertical slack in column 1.],
)

#lorem(60)

== Second Section

#lorem(55)

#lorem(50)

#lorem(65)