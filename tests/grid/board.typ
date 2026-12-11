#set page(width: auto, height: auto, margin: 14pt, fill: white)
#set text(font: "Libertinus Sans", size: 13pt)

#let panel(title, img) = stack(
  dir: ttb,
  spacing: 6pt,
  text(size: 14pt)[#title],
  box(
    stroke: 0.8pt + luma(160),
    fill: white,
    image(img, width: 7.5cm),
  ),
)

#stack(
  dir: ttb,
  spacing: 10pt,
  grid(
    columns: 3,
    gutter: 14pt,
    panel([Typst], "_cmp-none.png"),
    panel([Typst + procrustes], "_cmp-classic.png"),
    panel([Typst + procrustes (grid)], "_cmp-grid.png"),
  ),
  text(size: 10pt, fill: luma(60))[
    Dashed line: bottom margin. Red shading: lines off the baseline grid and space left empty at the bottom of a column.
  ],
)