# Allegro2KiCad

Allegro2KiCad is a Cadence Allegro SKILL plugin for exporting an open Allegro
PCB board into a KiCad project.

## What It Does

The plugin reads the currently open Allegro `.brd` database and creates a KiCad
project next to the source board:

```text
<board>_kicad/
  <board>.kicad_pcb
  <board>.kicad_pro
  <board>_export_report.txt
```

The exporter currently covers common PCB content such as:

- board layers and copper stackups
- nets
- tracks
- vias
- footprints and pads
- copper zones
- supported board outline, silkscreen, paste, and mask graphics

It reads Allegro data directly through SKILL APIs. It does not use Extracta as
the export data path.

## Compatibility

This plugin is written for Cadence Allegro with SKILL support. It has been
tested with Allegro 23.1, and may work with other Allegro versions that provide
compatible SKILL database and UI APIs.

## Install

Clone or download this repository, then run this command from the repository
root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/install.ps1
```

The installer copies the plugin into your Allegro `pcbenv` folder and updates
`allegro.ilinit` so Allegro loads the plugin at startup.

If your `pcbenv` folder is somewhere else, pass it explicitly:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/install.ps1 -PcbEnv "C:\path\to\pcbenv"
```

Restart Allegro after installing.

## Use

1. Open a `.brd` file in Allegro.
2. Choose `Allegro2KiCad -> Export to KiCad` from the Allegro menu.
3. Open the generated `<board>_kicad/<board>.kicad_pro` project in KiCad.

The command-line entry is also available inside Allegro:

```skill
allegro2kicad_export
```

## License

GPL-2.0-or-later. See `LICENSE`.
