; Allegro to KiCad command loader.

procedure(a2k_load_if_available(file)
  let((candidates path loaded)
    candidates = list(
      strcat("skill/" file)
      strcat("allegro2kicad/" file)
      file
    )
    loaded = nil
    foreach(path candidates
      when(!loaded && isFile(path)
        load(path)
        loaded = t
      )
    )
    loaded
  )
)

procedure(a2k_require_loaded(file)
  unless(a2k_load_if_available(file)
    error(sprintf(nil "Cannot load Allegro2KiCad dependency %s" file))
  )
)

a2k_require_loaded("allegro2kicad_core.il")
a2k_require_loaded("allegro2kicad_writer.il")
a2k_load_if_available("allegro2kicad_layers.il")
a2k_load_if_available("allegro2kicad_collect.il")
a2k_load_if_available("allegro2kicad_report.il")

procedure(a2k_msg(message)
  if(fboundp('axlMsgPut) then axlMsgPut(message) else printf("%s\n" message))
)

procedure(a2k_debug_stage(stage)
  let((port)
    when(boundp('a2k_debug_progress_path) && a2k_debug_progress_path
      port = outfile(a2k_debug_progress_path "w")
      when(port
        fprintf(port "%s\n" stage)
        close(port)
      )
    )
  )
)

procedure(a2k_current_design()
  if(fboundp('axlDBGetDesign) then axlDBGetDesign() else nil)
)

procedure(a2k_export_current_design()
  let((design ctx paths)
    design = a2k_current_design()
    unless(design
      error("No Allegro design is open")
    )
    unless(fboundp('a2k_collect_design)
      error("Allegro2KiCad collector is not loaded")
    )
    a2k_debug_stage("collect:start")
    ctx = a2k_collect_design(design)
    a2k_debug_stage("collect:done")
    paths = a2k_output_paths(design)
    a2k_debug_stage("write:start")
    a2k_write_project_files(ctx paths)
    a2k_debug_stage("write:done")
    if(fboundp('a2k_write_report) then a2k_write_report(ctx paths))
    a2k_debug_stage("report:done")
    a2k_msg(sprintf(nil "Allegro2KiCad export complete: %s" paths->outputDir))
    paths
  )
)

procedure(allegro2kicad_export()
  a2k_export_current_design()
)

procedure(a2k_register_menu_entry()
  let((menuList existing found)
    when(fboundp('axlUIMenuRegister)
      menuList = '((popup "Allegro2KiCad") ("Export to KiCad" "allegro2kicad_export"))
      found = nil
      when(fboundp('axlUIMenuFind)
        existing = errset(axlUIMenuFind(nil "Allegro2KiCad") nil)
        when(existing
          found = car(existing)
        )
      )
      unless(found
        errset(axlUIMenuRegister(-1 menuList) nil)
      )
    )
  )
)

when(fboundp('axlCmdRegister)
  axlCmdRegister("allegro2kicad_export" 'allegro2kicad_export)
)

a2k_register_menu_entry()
