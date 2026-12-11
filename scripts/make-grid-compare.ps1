$ErrorActionPreference = "Stop"

foreach ($mode in @("none", "classic", "grid")) {
    typst compile --root . --pages 1 --ppi 240 --input "mode=$mode" `
        tests/grid/grid-compare.typ "tests/grid/_cmp-$mode.png"
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

typst compile --root . --ppi 240 tests/grid/board.typ docs/grid-compare.png
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Remove-Item tests/grid/_cmp-none.png, tests/grid/_cmp-classic.png, tests/grid/_cmp-grid.png
Write-Host "Generated docs/grid-compare.png"