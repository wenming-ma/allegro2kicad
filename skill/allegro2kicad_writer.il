; KiCad S-expression and project writer.

procedure(a2k_prop(record key)
  cadr(member(key record))
)

procedure(a2k_line(text)
  strcat(text "\n")
)

procedure(a2k_render_layers(layers)
  let((out layer)
    out = a2k_line("  (layers")
    foreach(layer layers
      out = strcat(
        out
        a2k_line(sprintf(nil "    (%d %s %s)"
          a2k_prop(layer "id")
          a2k_quote(a2k_prop(layer "name"))
          a2k_prop(layer "type")
        ))
      )
    )
    strcat(out a2k_line("  )"))
  )
)

procedure(a2k_render_nets(nets)
  let((out net)
    out = ""
    foreach(net nets
      out = strcat(
        out
        a2k_line(sprintf(nil "  (net %d %s)"
          a2k_prop(net "id")
          a2k_quote(a2k_prop(net "name"))
        ))
      )
    )
    out
  )
)

procedure(a2k_render_segments(segments)
  let((out seg)
    out = ""
    foreach(seg segments
      out = strcat(
        out
        a2k_line(sprintf(nil "  (segment (start %.6f %.6f) (end %.6f %.6f) (width %.6f) (layer %s) (net %d) (uuid %s))"
          a2k_prop(seg "x1")
          a2k_prop(seg "y1")
          a2k_prop(seg "x2")
          a2k_prop(seg "y2")
          a2k_prop(seg "width")
          a2k_quote(a2k_prop(seg "layer"))
          a2k_prop(seg "netId")
          a2k_quote(a2k_prop(seg "uuid"))
        ))
      )
    )
    out
  )
)

procedure(a2k_render_vias(vias)
  let((out via)
    out = ""
    foreach(via vias
      out = strcat(
        out
        a2k_line(sprintf(nil "  (via (at %.6f %.6f) (size %.6f) (drill %.6f) (layers %s %s) (net %d) (uuid %s))"
          a2k_prop(via "x")
          a2k_prop(via "y")
          a2k_prop(via "size")
          a2k_prop(via "drill")
          a2k_quote(a2k_prop(via "startLayer"))
          a2k_quote(a2k_prop(via "endLayer"))
          a2k_prop(via "netId")
          a2k_quote(a2k_prop(via "uuid"))
        ))
      )
    )
    out
  )
)

procedure(a2k_render_layer_list(layers)
  let((out layer)
    out = ""
    foreach(layer layers
      out = strcat(out " " a2k_quote(layer))
    )
    out
  )
)

procedure(a2k_render_pad(pad)
  let((rotation drill drillText)
    rotation = a2k_prop(pad "rotation")
    when(rotation == nil
      rotation = 0.0
    )
    drill = a2k_prop(pad "drill")
    drillText = ""
    when(drill && drill > 0.0
      drillText = sprintf(nil " (drill %.6f)" drill)
    )
    sprintf(nil "    (pad %s %s %s (at %.6f %.6f %.6f) (size %.6f %.6f)%s (layers%s) (net %d %s) (uuid %s))\n"
      a2k_quote(a2k_prop(pad "name"))
      a2k_prop(pad "type")
      a2k_prop(pad "shape")
      a2k_prop(pad "x")
      a2k_prop(pad "y")
      rotation
      a2k_prop(pad "sx")
      a2k_prop(pad "sy")
      drillText
      a2k_render_layer_list(a2k_prop(pad "layers"))
      a2k_prop(pad "netId")
      a2k_quote(a2k_prop(pad "netName"))
      a2k_quote(a2k_prop(pad "uuid"))
    )
  )
)

procedure(a2k_render_footprints(footprints)
  let((out fp pad)
    out = ""
    foreach(fp footprints
      out = strcat(out sprintf(nil "  (footprint %s (layer %s)\n"
        a2k_quote(a2k_prop(fp "name"))
        a2k_quote(a2k_prop(fp "layer"))
      ))
      out = strcat(out sprintf(nil "    (at %.6f %.6f %.6f)\n"
        a2k_prop(fp "x")
        a2k_prop(fp "y")
        a2k_prop(fp "rotation")
      ))
      out = strcat(out sprintf(nil "    (property \"Reference\" %s (at 0 0 0) (layer \"F.SilkS\"))\n" a2k_quote(a2k_prop(fp "ref"))))
      out = strcat(out sprintf(nil "    (property \"Value\" %s (at 0 1 0) (layer \"F.Fab\"))\n" a2k_quote(a2k_prop(fp "value"))))
      foreach(pad a2k_prop(fp "pads")
        out = strcat(out a2k_render_pad(pad))
      )
      out = strcat(out sprintf(nil "    (uuid %s)\n" a2k_quote(a2k_prop(fp "uuid"))))
      out = strcat(out "  )\n")
    )
    out
  )
)

procedure(a2k_render_graphics(graphics)
  let((out graphic)
    out = ""
    foreach(graphic graphics
      when(a2k_prop(graphic "type") == "line"
        out = strcat(out sprintf(nil "  (gr_line (start %.6f %.6f) (end %.6f %.6f) (stroke (width %.6f) (type solid)) (layer %s) (uuid %s))\n"
          a2k_prop(graphic "x1")
          a2k_prop(graphic "y1")
          a2k_prop(graphic "x2")
          a2k_prop(graphic "y2")
          a2k_prop(graphic "width")
          a2k_quote(a2k_prop(graphic "layer"))
          a2k_quote(a2k_prop(graphic "uuid"))
        ))
      )
      when(a2k_prop(graphic "type") == "poly"
        out = strcat(out sprintf(nil "  (gr_poly (pts%s) (stroke (width %.6f) (type solid)) (fill solid) (layer %s) (uuid %s))\n"
          a2k_render_pts(a2k_prop(graphic "pts"))
          a2k_prop(graphic "width")
          a2k_quote(a2k_prop(graphic "layer"))
          a2k_quote(a2k_prop(graphic "uuid"))
        ))
      )
    )
    out
  )
)

procedure(a2k_render_pts(pts)
  let((out pt)
    out = ""
    foreach(pt pts
      out = strcat(out sprintf(nil " (xy %.6f %.6f)" car(pt) cadr(pt)))
    )
    out
  )
)

procedure(a2k_render_zones(zones)
  let((out zone)
    out = ""
    foreach(zone zones
      out = strcat(out sprintf(nil "  (zone (net %d) (net_name %s) (layer %s) (uuid %s)\n"
        a2k_prop(zone "netId")
        a2k_quote(a2k_prop(zone "netName"))
        a2k_quote(a2k_prop(zone "layer"))
        a2k_quote(a2k_prop(zone "uuid"))
      ))
      out = strcat(out sprintf(nil "    (polygon (pts%s))\n" a2k_render_pts(a2k_prop(zone "pts"))))
      out = strcat(out sprintf(nil "    (filled_polygon (layer %s) (pts%s))\n"
        a2k_quote(a2k_prop(zone "layer"))
        a2k_render_pts(a2k_prop(zone "pts"))
      ))
      out = strcat(out "  )\n")
    )
    out
  )
)

procedure(a2k_render_pcb(ctx)
  let((out)
    out = a2k_line("(kicad_pcb")
    out = strcat(out a2k_line("  (version 20240108)"))
    out = strcat(out a2k_line("  (generator \"allegro2kicad\")"))
    out = strcat(out a2k_line("  (general)"))
    out = strcat(out a2k_line("  (paper \"A4\")"))
    out = strcat(out a2k_render_layers(ctx->layers))
    out = strcat(out a2k_line("  (setup)"))
    out = strcat(out a2k_render_nets(ctx->nets))
    out = strcat(out a2k_render_graphics(ctx->graphics))
    out = strcat(out a2k_render_footprints(ctx->footprints))
    out = strcat(out a2k_render_segments(ctx->segments))
    out = strcat(out a2k_render_vias(ctx->vias))
    out = strcat(out a2k_render_zones(ctx->zones))
    out = strcat(out a2k_line("  (embedded_fonts no)"))
    strcat(out a2k_line(")"))
  )
)

procedure(a2k_render_project(board_name)
  strcat(
    "{\n"
    "  \"board\": {\n"
    "    \"design_settings\": {\n"
    "      \"defaults\": {}\n"
    "    }\n"
    "  },\n"
    "  \"meta\": {\n"
    "    \"filename\": " a2k_quote(strcat(board_name ".kicad_pro")) "\n"
    "  }\n"
    "}\n"
  )
)

procedure(a2k_write_text_file(path text)
  let((port)
    port = outfile(path "w")
    unless(port
      error(sprintf(nil "Cannot open %s for writing" path))
    )
    fprintf(port "%s" text)
    close(port)
    path
  )
)

procedure(a2k_drain_output(port)
  when(fboundp('drain)
    drain(port)
  )
)

procedure(a2k_write_debug_stage(stage)
  when(boundp('a2k_debug_progress_path) && a2k_debug_progress_path
    a2k_write_text_file(a2k_debug_progress_path strcat(stage "\n"))
  )
)

procedure(a2k_write_pts(port pts)
  let((pt count)
    count = 0
    foreach(pt pts
      fprintf(port "\n      (xy %.6f %.6f)" car(pt) cadr(pt))
      count = count + 1
      when(mod(count 512) == 0
        a2k_drain_output(port)
      )
    )
    a2k_drain_output(port)
  )
)

procedure(a2k_write_layers(port layers)
  let((layer)
    fprintf(port "  (layers\n")
    foreach(layer layers
      fprintf(port "    (%d %s %s)\n"
        a2k_prop(layer "id")
        a2k_quote(a2k_prop(layer "name"))
        a2k_prop(layer "type")
      )
    )
    fprintf(port "  )\n")
  )
)

procedure(a2k_write_nets(port nets)
  let((net)
    foreach(net nets
      fprintf(port "  (net %d %s)\n"
        a2k_prop(net "id")
        a2k_quote(a2k_prop(net "name"))
      )
    )
  )
)

procedure(a2k_write_graphics(port graphics)
  let((graphic)
    foreach(graphic graphics
      when(a2k_prop(graphic "type") == "line"
        fprintf(port "  (gr_line (start %.6f %.6f) (end %.6f %.6f) (stroke (width %.6f) (type solid)) (layer %s) (uuid %s))\n"
          a2k_prop(graphic "x1")
          a2k_prop(graphic "y1")
          a2k_prop(graphic "x2")
          a2k_prop(graphic "y2")
          a2k_prop(graphic "width")
          a2k_quote(a2k_prop(graphic "layer"))
          a2k_quote(a2k_prop(graphic "uuid"))
        )
      )
      when(a2k_prop(graphic "type") == "poly"
        fprintf(port "  (gr_poly (pts")
        a2k_write_pts(port a2k_prop(graphic "pts"))
        fprintf(port "\n    ) (stroke (width %.6f) (type solid)) (fill solid) (layer %s) (uuid %s))\n"
          a2k_prop(graphic "width")
          a2k_quote(a2k_prop(graphic "layer"))
          a2k_quote(a2k_prop(graphic "uuid"))
        )
      )
    )
  )
)

procedure(a2k_write_pad(port pad)
  let((rotation drill drillText)
    rotation = a2k_prop(pad "rotation")
    when(rotation == nil
      rotation = 0.0
    )
    drill = a2k_prop(pad "drill")
    drillText = ""
    when(drill && drill > 0.0
      drillText = sprintf(nil " (drill %.6f)" drill)
    )
    fprintf(port "    (pad %s %s %s (at %.6f %.6f %.6f) (size %.6f %.6f)%s (layers%s) (net %d %s) (uuid %s))\n"
      a2k_quote(a2k_prop(pad "name"))
      a2k_prop(pad "type")
      a2k_prop(pad "shape")
      a2k_prop(pad "x")
      a2k_prop(pad "y")
      rotation
      a2k_prop(pad "sx")
      a2k_prop(pad "sy")
      drillText
      a2k_render_layer_list(a2k_prop(pad "layers"))
      a2k_prop(pad "netId")
      a2k_quote(a2k_prop(pad "netName"))
      a2k_quote(a2k_prop(pad "uuid"))
    )
  )
)

procedure(a2k_write_footprints(port footprints)
  let((fp pad)
    foreach(fp footprints
      fprintf(port "  (footprint %s (layer %s)\n"
        a2k_quote(a2k_prop(fp "name"))
        a2k_quote(a2k_prop(fp "layer"))
      )
      fprintf(port "    (at %.6f %.6f %.6f)\n"
        a2k_prop(fp "x")
        a2k_prop(fp "y")
        a2k_prop(fp "rotation")
      )
      fprintf(port "    (property \"Reference\" %s (at 0 0 0) (layer \"F.SilkS\"))\n" a2k_quote(a2k_prop(fp "ref")))
      fprintf(port "    (property \"Value\" %s (at 0 1 0) (layer \"F.Fab\"))\n" a2k_quote(a2k_prop(fp "value")))
      foreach(pad a2k_prop(fp "pads")
        a2k_write_pad(port pad)
      )
      fprintf(port "    (uuid %s)\n" a2k_quote(a2k_prop(fp "uuid")))
      fprintf(port "  )\n")
    )
  )
)

procedure(a2k_write_segments(port segments)
  let((seg)
    foreach(seg segments
      fprintf(port "  (segment (start %.6f %.6f) (end %.6f %.6f) (width %.6f) (layer %s) (net %d) (uuid %s))\n"
        a2k_prop(seg "x1")
        a2k_prop(seg "y1")
        a2k_prop(seg "x2")
        a2k_prop(seg "y2")
        a2k_prop(seg "width")
        a2k_quote(a2k_prop(seg "layer"))
        a2k_prop(seg "netId")
        a2k_quote(a2k_prop(seg "uuid"))
      )
    )
  )
)

procedure(a2k_write_vias(port vias)
  let((via)
    foreach(via vias
      fprintf(port "  (via (at %.6f %.6f) (size %.6f) (drill %.6f) (layers %s %s) (net %d) (uuid %s))\n"
        a2k_prop(via "x")
        a2k_prop(via "y")
        a2k_prop(via "size")
        a2k_prop(via "drill")
        a2k_quote(a2k_prop(via "startLayer"))
        a2k_quote(a2k_prop(via "endLayer"))
        a2k_prop(via "netId")
        a2k_quote(a2k_prop(via "uuid"))
      )
    )
  )
)

procedure(a2k_write_zones(port zones)
  let((zone)
    foreach(zone zones
      fprintf(port "  (zone (net %d) (net_name %s) (layer %s) (uuid %s)\n"
        a2k_prop(zone "netId")
        a2k_quote(a2k_prop(zone "netName"))
        a2k_quote(a2k_prop(zone "layer"))
        a2k_quote(a2k_prop(zone "uuid"))
      )
      fprintf(port "    (polygon (pts")
      a2k_write_pts(port a2k_prop(zone "pts"))
      fprintf(port "\n    ))\n")
      fprintf(port "    (filled_polygon (layer %s) (pts"
        a2k_quote(a2k_prop(zone "layer"))
      )
      a2k_write_pts(port a2k_prop(zone "pts"))
      fprintf(port "\n    ))\n")
      fprintf(port "  )\n")
    )
  )
)

procedure(a2k_write_pcb_file(path ctx)
  let((port)
    a2k_write_debug_stage("pcb:start")
    port = outfile(path "w")
    unless(port
      error(sprintf(nil "Cannot open %s for writing" path))
    )
    fprintf(port "(kicad_pcb\n")
    fprintf(port "  (version 20240108)\n")
    fprintf(port "  (generator \"allegro2kicad\")\n")
    fprintf(port "  (general)\n")
    fprintf(port "  (paper \"A4\")\n")
    a2k_drain_output(port)
    a2k_write_debug_stage("layers:start")
    a2k_write_layers(port ctx->layers)
    a2k_drain_output(port)
    a2k_write_debug_stage("layers:done")
    fprintf(port "  (setup)\n")
    a2k_write_debug_stage("nets:start")
    a2k_write_nets(port ctx->nets)
    a2k_drain_output(port)
    a2k_write_debug_stage("nets:done")
    a2k_write_debug_stage("graphics:start")
    a2k_write_graphics(port ctx->graphics)
    a2k_drain_output(port)
    a2k_write_debug_stage("graphics:done")
    a2k_write_debug_stage("footprints:start")
    a2k_write_footprints(port ctx->footprints)
    a2k_drain_output(port)
    a2k_write_debug_stage("footprints:done")
    a2k_write_debug_stage("segments:start")
    a2k_write_segments(port ctx->segments)
    a2k_drain_output(port)
    a2k_write_debug_stage("segments:done")
    a2k_write_debug_stage("vias:start")
    a2k_write_vias(port ctx->vias)
    a2k_drain_output(port)
    a2k_write_debug_stage("vias:done")
    a2k_write_debug_stage("zones:start")
    a2k_write_zones(port ctx->zones)
    a2k_drain_output(port)
    a2k_write_debug_stage("zones:done")
    fprintf(port "  (embedded_fonts no)\n")
    fprintf(port ")\n")
    a2k_drain_output(port)
    close(port)
    a2k_write_debug_stage("pcb:done")
    path
  )
)

procedure(a2k_write_project_files(ctx paths)
  unless(isDir(paths->outputDir)
    createDir(paths->outputDir)
  )
  a2k_write_pcb_file(paths->pcbPath ctx)
  a2k_write_text_file(paths->proPath a2k_render_project(paths->boardName))
)
