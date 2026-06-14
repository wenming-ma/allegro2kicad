# Allegro2KiCad

Allegro2KiCad is a Cadence Allegro 23.1 SKILL exporter that reads the open
Allegro PCB database directly and writes a KiCad PCB project.

The current exporter creates:

- `<board>_kicad/<board>.kicad_pcb`
- `<board>_kicad/<board>.kicad_pro`
- `<board>_kicad/<board>_export_report.txt`

It does not use Extracta as the export data path.

## Status

This is an early exporter. It focuses on board geometry that can be mapped
directly into KiCad PCB S-expressions:

- board layers, including Allegro copper stackups
- nets
- tracks
- vias
- footprints and pads
- copper zones
- supported board/silkscreen/paste/mask graphics
- export reports with source counts and content signatures

The validation tools can compare source-side Allegro counts and signatures with
the generated KiCad board. Passing validation means the exporter preserved the
covered content classes; it does not mean every Allegro feature is supported.

## Requirements

- Windows
- Cadence Allegro 23.1
- Python 3 for verification scripts
- Optional: a KiCad checkout/build or installed KiCad CLI for parser/render
  validation

## Install

From this repository root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/install.ps1
```

By default the installer copies `skill/*.il` into:

```text
C:\Users\wenming\pcbenv\allegro2kicad
```

and ensures `C:\Users\wenming\pcbenv\allegro.ilinit` contains:

```skill
loadi("allegro2kicad/allegro2kicad.il")
```

To install into another Allegro `pcbenv`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/install.ps1 -PcbEnv "C:\path\to\pcbenv"
```

Restart Allegro after installing.

## Export From Allegro

Open a `.brd` in Allegro 23.1.

In graphical Allegro sessions, use:

```text
Allegro2KiCad -> Export to KiCad
```

The command-line entry is also available:

```skill
allegro2kicad_export
```

The output folder is created beside the source board:

```text
<source-board-folder>\<board>_kicad
```

## Batch Export

For a single board:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File verify/run_brd_batch_validation.ps1 `
  -SourcePath "D:\path\to\board.brd" `
  -OutputRoot build\single-board
```

For Cadence-installed example boards:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File verify/run_brd_batch_validation.ps1 `
  -Scope Cadence `
  -OutputRoot build\cadence-validation
```

The batch runner copies source boards into the output directory before opening
them, so generated KiCad files and Allegro journals do not modify the original
source tree.

## Validation

Count a generated KiCad PCB file:

```powershell
python verify/count_kicad_pcb.py <board>_kicad\<board>.kicad_pcb
```

Compare a generated KiCad PCB count JSON with the Allegro export report:

```powershell
python verify/count_kicad_pcb.py <board>_kicad\<board>.kicad_pcb > kicad_counts.json
python verify/compare_export_counts.py <board>_kicad\<board>_export_report.txt kicad_counts.json
```

Run parser/render validation when you have a KiCad checkout or install tree:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File verify/run_export_validation.ps1 `
  -BoardPath <board>_kicad\<board>.kicad_pcb `
  -KiCadRoot C:\path\to\kicad `
  -RequireParser
```

Without `-RequireParser`, the script still runs the standalone count checker and
skips parser validation when KiCad tools are not found.

## Tests

Run Python tests:

```powershell
python -m unittest discover tests
```

Run SKILL unit tests with Allegro 23.1:

```powershell
D:\Cadence\SPB_23.1\tools\bin\cnskill.exe -nongraph tests\skill\run_unit_tests.il
```

Run the sample batch script with an explicit board:

```powershell
$env:A2K_SAMPLE_BOARD = "D:\path\to\board.brd"
D:\Cadence\SPB_23.1\tools\bin\allegro.exe -expert -p . -nographic -s tests\skill\run_sample_export.scr
```

## Repository Layout

```text
skill/       Allegro SKILL exporter
scripts/     installer for Allegro pcbenv
verify/      KiCad S-expression counters and validation scripts
tests/       Python tests, SKILL unit tests, and minimal KiCad fixtures
```

## License

GPL-2.0-or-later. See `LICENSE`.
