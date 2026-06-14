; Allegro 23.1 smoke export for any board passed through A2K_SAMPLE_BOARD.

load("C:/Users/wenming/pcbenv/allegro2kicad/allegro2kicad.il")

procedure(a2k_run_sample_export()
  let((board opened)
    board = getShellEnvVar("A2K_SAMPLE_BOARD")
    unless(board
      error("Set A2K_SAMPLE_BOARD to an Allegro .brd path before running this script")
    )
    unless(fboundp('axlOpenDesignForBatch)
      error("axlOpenDesignForBatch is not available in this Allegro session")
    )
    opened = axlOpenDesignForBatch(board "wf")
    unless(opened
      error(sprintf(nil "Failed to open sample board %s" board))
    )
    a2k_source_board_path = board
    allegro2kicad_export()
  )
)

a2k_sample_result = errset(a2k_run_sample_export() t)
if(a2k_sample_result then exit(0) else exit(1))
