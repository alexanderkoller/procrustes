// Baseline-grid mode for procrustes: quantizes vertical stretch to integer
// multiples of `line-height` so baselines stay aligned across columns, and
// provides explicit snapping helpers for display blocks and figures.

#let flush-grid = state("procrustes-grid", none)
#let grid-slot-counter = counter("procrustes-grid-slot")

// Local margin helper so grid-debug works standalone without circular imports.
#let grid-margin-of(side) = {
  let margin = page.margin
  if type(margin) == dictionary {
    margin = margin.at(
      side,
      default: margin.at(
        if side in ("top", "bottom") { "y" } else { "x" },
        default: margin.at("rest", default: auto),
      ),
    )
  }
  if margin == auto { return 2.5 / 21 * calc.min(page.width, page.height) }
  if type(margin) == relative {
    let base = if side in ("top", "bottom") { page.height } else { page.width }
    margin.length.to-absolute() + margin.ratio * base
  } else {
    margin.to-absolute()
  }
}

/// Normalize the `grid` argument of `flush-bottom()`.
/// Accepts `none`, a `line-height` length, or a config dictionary:
/// `(line-height: 14.5pt, font-size: auto, par-lines: auto, debug: false, debug-color: red)`.
#let normalize-grid(grid) = {
  if grid == none { return none }
  if type(grid) == length {
    return (
      line-height: grid,
      font-size: auto,
      par-lines: auto,
      debug: false,
      debug-color: red,
    )
  }
  assert(
    type(grid) == dictionary and "line-height" in grid and type(grid.line-height) == length,
    message: "procrustes: grid must be none, a length (line-height), or a dictionary with `line-height`",
  )
  (
    line-height: grid.line-height,
    font-size: grid.at("font-size", default: auto),
    par-lines: grid.at("par-lines", default: auto),
    debug: grid.at("debug", default: false),
    debug-color: grid.at("debug-color", default: red),
  )
}

/// Gap to insert between two blocks so the next baseline lands `lines` grid
/// steps lower (`lines = 1` -> next line / `leading`; `lines = 2` -> one blank line).
#let grid-gap(lines, line-height, font-size) = {
  lines * line-height - font-size
}

// Largest-remainder (Hamilton) integer apportionment of `total-lines` across
// weighted slots. Ties break deterministically by higher weight, then document order.
#let apportion(total-lines, slots) = {
  if total-lines <= 0 or slots.len() == 0 { return (:) }
  let total-weight = slots.map(s => s.weight).sum()
  if total-weight <= 0 { return (:) }
  let quotas = slots.enumerate().map(((idx, s)) => {
    let exact = total-lines * s.weight / total-weight
    let base = calc.floor(exact)
    (idx: idx, id: s.id, base: base, rem: exact - base)
  })
  let left-lines = total-lines - quotas.map(q => q.base).sum()
  let order = quotas.sorted(key: q => (-q.rem, -slots.at(q.idx).weight, q.idx))
  let bonus-ids = order.slice(0, left-lines).map(q => q.id)
  let alloc = (:)
  for q in quotas {
    alloc.insert(str(q.id), q.base + (if q.id in bonus-ids { 1 } else { 0 }))
  }
  alloc
}

// Compute the quantized stretch (integer multiple of line-height) for slot `id`
// in the current column. Call from a context.
#let grid-extra(scope, id, column-of, margin-of, cfg) = {
  if cfg == none { return 0pt }

  let pos = here().position()
  let page-num = pos.page
  let col-num = column-of(pos)

  let in-col(m) = {
    let p = m.location().position()
    p.page == page-num and column-of(p) == col-num
  }

  let m-top = margin-of("top")
  let limit = page.height - margin-of("bottom")

  // If a bottom float occupies this column, stop the target grid above it.
  let bottom-floats = query(<procrustes-float>).filter(m => {
    let p = m.location().position()
    p.page == page-num and p.y > page.height / 2 and (m.value.wide or column-of(p) == col-num)
  })
  if bottom-floats.len() > 0 {
    let float-top = calc.min(..bottom-floats.map(m => m.location().position().y.to-absolute()))
    limit = calc.min(limit, float-top - place.clearance.to-absolute())
  }

  let n-lines = calc.floor((limit - m-top + cfg.leading + 0.01pt) / cfg.line-height)
  if n-lines < 1 { return 0pt }
  let y-target = m-top + cfg.font-size + (n-lines - 1) * cfg.line-height

  // 1. Elements and paragraphs that end in this column.
  let ends = selector.or(<procrustes-par-end>, <procrustes-x-end>)
  let end-ys = query(ends)
    .filter(m => m.value.at("scope", default: none) == scope and in-col(m))
    .map(m => m.location().position().y.to-absolute())

  // 2. Paragraphs that start in this column and split into a later column/page:
  // their last baseline in this column is the last grid line at or above `limit`.
  let split-ys = ()
  let col-starts = query(<procrustes-par-start>)
    .filter(m => m.value.at("scope", default: none) == scope and in-col(m))
  for st in col-starts {
    let after-ends = query(selector(<procrustes-par-end>).after(st.location()))
      .filter(e => e.value.at("scope", default: none) == scope)
    if after-ends.len() > 0 {
      let ep = after-ends.first().location().position()
      if ep.page > page-num or (ep.page == page-num and column-of(ep) > col-num) {
        let y-s = st.location().position().y.to-absolute()
        let y-split = y-s + calc.max(0, calc.floor((limit - y-s + 0.01pt) / cfg.line-height)) * cfg.line-height
        split-ys.push(y-split)
      }
    }
  }

  let ys = end-ys + split-ys
  if ys.len() == 0 { return 0pt }
  let y-last = calc.max(..ys)

  let col-slots = query(<procrustes-grid-slot>).filter(m =>
    m.value.scope == scope and in-col(m)
  )
  if col-slots.len() == 0 { return 0pt }

  let emitted-above = col-slots
    .filter(m => m.location().position().y.to-absolute() < y-last - 0.5pt)
    .map(m => m.value.extra)
    .sum(default: 0pt)

  let natural-slack = (y-target - y-last) + emitted-above
  let total-lines = calc.max(0, calc.floor((natural-slack + 0.01pt) / cfg.line-height))
  if total-lines == 0 { return 0pt }

  let alloc = apportion(
    total-lines,
    col-slots.map(m => (id: m.value.id, weight: m.value.weight)),
  )
  alloc.at(str(id), default: 0) * cfg.line-height
}

// Emit a quantized stretch slot.
#let emit-grid-stretch(scope, weight, column-of, margin-of, cfg, par-gap: none) = {
  if weight <= 0 {
    if par-gap == none { v(0fr, weak: true) }
    return
  }
  grid-slot-counter.step()
  context {
    let id = grid-slot-counter.get().first()
    let extra = grid-extra(scope, id, column-of, margin-of, cfg)
    [#metadata((scope: scope, id: id, weight: weight, extra: extra))<procrustes-grid-slot>]
    if par-gap != none {
      v(par-gap + extra, weak: true)
    } else {
      v(0fr, weak: true)
      if extra > 0pt { v(extra) }
      v(0fr, weak: true)
    }
  }
}

// ---------------------------------------------------------------------------
// Public helpers
// ---------------------------------------------------------------------------

#let resolve-metrics(line-height, font-size) = {
  let cfg = flush-grid.get()
  let fs = if font-size != auto {
    font-size.to-absolute()
  } else if cfg != none {
    cfg.font-size
  } else {
    text.size.to-absolute()
  }
  let lh = if line-height != auto {
    line-height.to-absolute()
  } else if cfg != none {
    cfg.line-height
  } else {
    fs + par.leading.to-absolute()
  }
  (line-height: lh, font-size: fs)
}

#let resolve-gap(val, lh, fs) = {
  if val == auto {
    grid-gap(2, lh, fs)
  } else if type(val) == int {
    grid-gap(val, lh, fs)
  } else {
    val
  }
}

/// Snap a block element (display equation, table, callout, heading, etc.) to
/// `font-size + m * line-height` so following baselines remain on the grid.
#let snap-block(
  it,
  line-height: auto,
  font-size: auto,
  above: auto,
  below: auto,
  alignment: bottom + left,
  sticky: false,
) = context {
  let (line-height: lh, font-size: fs) = resolve-metrics(line-height, font-size)
  let ab = resolve-gap(above, lh, fs)
  let bl = resolve-gap(below, lh, fs)
  [#block(
    above: ab,
    below: bl,
    width: 100%,
    breakable: false,
    sticky: sticky,
    layout(bounds => {
      let h = measure(it, width: bounds.width).height
      let m = calc.max(0, calc.ceil((h - fs) / lh - 0.01))
      block(
        width: 100%,
        height: fs + m * lh,
        breakable: false,
        align(alignment, it),
      )
    }),
  )<procrustes-snapped>]
}

/// Snap a non-floating figure to the baseline grid, also aligning bottom
/// captions to start on a grid baseline. Floating figures (`placement != none`)
/// are returned unchanged.
#let snap-figure(
  it,
  line-height: auto,
  font-size: auto,
  above: auto,
  below: auto,
  alignment: top + center,
) = {
  if it.placement != none { return it }
  context {
    let cap-pos = if it.caption != none {
      it.caption.fields().at("position", default: figure.caption.position)
    } else {
      none
    }
    if it.caption == none or cap-pos != bottom {
      return snap-block(
        it,
        line-height: line-height,
        font-size: font-size,
        above: above,
        below: below,
        alignment: alignment,
      )
    }
    let (line-height: lh, font-size: fs) = resolve-metrics(line-height, font-size)
    let ab = resolve-gap(above, lh, fs)
    let bl = resolve-gap(below, lh, fs)
    [#block(
      above: ab,
      below: bl,
      width: 100%,
      breakable: false,
      layout(bounds => {
        let hb = measure(it.body, width: bounds.width).height
        let cap-gap = calc.ceil((hb + fs) / lh) * lh - hb
        let inner = stack(
          dir: ttb,
          spacing: 0pt,
          block(width: 100%, height: hb, align(center, it.body)),
          cap-gap,
          it.caption,
        )
        let h = measure(inner, width: bounds.width).height
        let m = calc.max(0, calc.ceil((h - fs) / lh - 0.01))
        block(
          width: 100%,
          height: fs + m * lh,
          breakable: false,
          align(alignment, inner),
        )
      }),
    )<procrustes-snapped>]
  }
}

/// Page background overlay showing the text area (blue), column gutter center
/// (green), and every grid baseline (red by default).
#let grid-debug(
  line-height: auto,
  font-size: auto,
  color: red,
  show-gutter: true,
) = context {
  let (line-height: lh, font-size: fs) = resolve-metrics(line-height, font-size)
  let leading = lh - fs
  let m-top = grid-margin-of("top")
  let m-bottom = grid-margin-of("bottom")
  let m-left = grid-margin-of("left")
  let m-right = grid-margin-of("right")
  let text-height = page.height - m-top - m-bottom
  let text-width = page.width - m-left - m-right
  let first-baseline = m-top + fs
  let n-lines = calc.floor((text-height + leading + 0.01pt) / lh)

  place(
    top + left,
    dx: m-left,
    dy: m-top,
    rect(width: text-width, height: text-height, stroke: 0.4pt + blue.transparentize(30%)),
  )
  if show-gutter and page.columns > 1 {
    place(
      top + left,
      dx: m-left + text-width / 2,
      dy: m-top,
      line(angle: 90deg, length: text-height, stroke: 0.4pt + green.transparentize(30%)),
    )
  }
  for i in range(calc.max(0, n-lines)) {
    place(
      top + left,
      dy: first-baseline + i * lh,
      line(length: 100%, stroke: 0.3pt + color.transparentize(30%)),
    )
  }
}