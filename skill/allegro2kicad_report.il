; Export report writer.

procedure(a2k_count_pads(footprints)
  let((count fp)
    count = 0
    foreach(fp footprints
      count = count + length(a2k_prop(fp "pads"))
    )
    count
  )
)

procedure(a2k_output_count_segments_by_layer(segments)
  let((counts seg key)
    counts = makeTable("a2k_output_segment_counts" 0)
    foreach(seg segments
      key = a2k_count_key("tracks" a2k_prop(seg "layer"))
      a2k_bump_count(counts key)
      a2k_bump_count(counts "tracks:total")
    )
    counts
  )
)

procedure(a2k_output_count_zones_by_layer(zones)
  let((counts zone key)
    counts = makeTable("a2k_output_zone_counts" 0)
    foreach(zone zones
      key = a2k_count_key("zones" a2k_prop(zone "layer"))
      a2k_bump_count(counts key)
      a2k_bump_count(counts "zones:total")
    )
    counts
  )
)

procedure(a2k_render_warnings(warnings)
  let((out warning)
    out = ""
    foreach(warning warnings
      out = strcat(out sprintf(nil "Warning: %s\n" warning))
    )
    if(out == "" then "None\n" else out)
  )
)

procedure(a2k_sig_num(value)
  if(value == nil then "" else sprintf(nil "%.6f" value))
)

procedure(a2k_sig_join(items sep)
  let((out item)
    out = ""
    foreach(item items
      out = if(out == "" then a2k_string_or_empty(item) else strcat(out sep a2k_string_or_empty(item)))
    )
    out
  )
)

procedure(a2k_sig_point_list(pts)
  let((items pt)
    items = nil
    foreach(pt pts
      items = append1(items sprintf(nil "%s,%s" a2k_sig_num(car(pt)) a2k_sig_num(cadr(pt))))
    )
    a2k_sig_join(items ";")
  )
)

procedure(a2k_sig_text_hash(seed modulus multiplier)
  let((text hash i)
    text = a2k_string_or_empty(seed)
    hash = mod(strlen(text) modulus)
    for(i 1 strlen(text)
      hash = mod((hash * multiplier) + a2k_char_code(text i) + i modulus)
    )
    hash
  )
)

procedure(a2k_sig_from_entries(entries)
  let((count hash1 hash2 entry)
    count = 0
    hash1 = 0
    hash2 = 0
    foreach(entry entries
      count = count + 1
      hash1 = mod((hash1 * 17) + a2k_sig_text_hash(entry 1000003 17) + count 1000003)
      hash2 = mod((hash2 * 19) + a2k_sig_text_hash(strcat(entry ":sig2") 1000033 37) + (count * 23) 1000033)
    )
    sprintf(nil "%d:%d:%d" count hash1 hash2)
  )
)

procedure(a2k_layer_signature_entries(layers)
  let((entries layer)
    entries = nil
    foreach(layer layers
      entries = append1(entries sprintf(nil "layer|%d|%s|%s"
        a2k_prop(layer "id")
        a2k_prop(layer "name")
        a2k_prop(layer "type")
      ))
    )
    entries
  )
)

procedure(a2k_net_signature_entries(nets)
  let((entries net)
    entries = nil
    foreach(net nets
      entries = append1(entries sprintf(nil "net|%d|%s"
        a2k_prop(net "id")
        a2k_prop(net "name")
      ))
    )
    entries
  )
)

procedure(a2k_segment_signature_entries(segments)
  let((entries seg)
    entries = nil
    foreach(seg segments
      entries = append1(entries sprintf(nil "segment|%s|%d|%s|%s|%s|%s|%s"
        a2k_prop(seg "layer")
        a2k_prop(seg "netId")
        a2k_sig_num(a2k_prop(seg "x1"))
        a2k_sig_num(a2k_prop(seg "y1"))
        a2k_sig_num(a2k_prop(seg "x2"))
        a2k_sig_num(a2k_prop(seg "y2"))
        a2k_sig_num(a2k_prop(seg "width"))
      ))
    )
    entries
  )
)

procedure(a2k_via_signature_entries(vias)
  let((entries via drill)
    entries = nil
    foreach(via vias
      drill = a2k_prop(via "drill")
      entries = append1(entries sprintf(nil "via|%d|%s|%s|%s|%s|%s,%s"
        a2k_prop(via "netId")
        a2k_sig_num(a2k_prop(via "x"))
        a2k_sig_num(a2k_prop(via "y"))
        a2k_sig_num(a2k_prop(via "size"))
        a2k_sig_num(drill)
        a2k_prop(via "startLayer")
        a2k_prop(via "endLayer")
      ))
    )
    entries
  )
)

procedure(a2k_footprint_signature_entries(footprints)
  let((entries fp)
    entries = nil
    foreach(fp footprints
      entries = append1(entries sprintf(nil "footprint|%s|%s|%s|%s|%s|%s|%s"
        a2k_prop(fp "name")
        a2k_prop(fp "ref")
        a2k_prop(fp "value")
        a2k_prop(fp "layer")
        a2k_sig_num(a2k_prop(fp "x"))
        a2k_sig_num(a2k_prop(fp "y"))
        a2k_sig_num(a2k_prop(fp "rotation"))
      ))
    )
    entries
  )
)

procedure(a2k_pad_signature_entries(footprints)
  let((entries fp pad drill)
    entries = nil
    foreach(fp footprints
      foreach(pad a2k_prop(fp "pads")
        drill = a2k_prop(pad "drill")
        entries = append1(entries sprintf(nil "pad|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%d|%s"
          a2k_prop(fp "name")
          a2k_prop(fp "ref")
          a2k_prop(pad "name")
          a2k_prop(pad "type")
          a2k_prop(pad "shape")
          a2k_sig_num(a2k_prop(pad "x"))
          a2k_sig_num(a2k_prop(pad "y"))
          a2k_sig_num(a2k_prop(pad "rotation"))
          a2k_sig_num(a2k_prop(pad "sx"))
          a2k_sig_num(a2k_prop(pad "sy"))
          a2k_sig_num(drill)
          a2k_sig_join(a2k_prop(pad "layers") ",")
          a2k_prop(pad "netId")
          a2k_prop(pad "netName")
        ))
      )
    )
    entries
  )
)

procedure(a2k_zone_signature_entries(zones)
  let((entries zone)
    entries = nil
    foreach(zone zones
      entries = append1(entries sprintf(nil "zone|%s|%d|%s|%s"
        a2k_prop(zone "layer")
        a2k_prop(zone "netId")
        a2k_prop(zone "netName")
        a2k_sig_point_list(a2k_prop(zone "pts"))
      ))
    )
    entries
  )
)

procedure(a2k_graphic_signature_entries(graphics)
  let((entries graphic)
    entries = nil
    foreach(graphic graphics
      cond(
        ((a2k_prop(graphic "type") == "line")
          entries = append1(entries sprintf(nil "graphic_line|%s|%s|%s|%s|%s|%s"
            a2k_prop(graphic "layer")
            a2k_sig_num(a2k_prop(graphic "x1"))
            a2k_sig_num(a2k_prop(graphic "y1"))
            a2k_sig_num(a2k_prop(graphic "x2"))
            a2k_sig_num(a2k_prop(graphic "y2"))
            a2k_sig_num(a2k_prop(graphic "width"))
          )))
        ((a2k_prop(graphic "type") == "poly")
          entries = append1(entries sprintf(nil "graphic_poly|%s|%s|%s"
            a2k_prop(graphic "layer")
            a2k_sig_num(a2k_prop(graphic "width"))
            a2k_sig_point_list(a2k_prop(graphic "pts"))
          )))
      )
    )
    entries
  )
)

procedure(a2k_source_signature_categories()
  list("layers" "nets" "footprints" "pads" "segments" "vias" "zones" "graphics")
)

procedure(a2k_source_signature_entries(ctx category)
  cond(
    ((category == "layers") a2k_layer_signature_entries(ctx->layers))
    ((category == "nets") a2k_net_signature_entries(ctx->nets))
    ((category == "footprints") a2k_footprint_signature_entries(ctx->footprints))
    ((category == "pads") a2k_pad_signature_entries(ctx->footprints))
    ((category == "segments") a2k_segment_signature_entries(ctx->segments))
    ((category == "vias") a2k_via_signature_entries(ctx->vias))
    ((category == "zones") a2k_zone_signature_entries(ctx->zones))
    ((category == "graphics") a2k_graphic_signature_entries(ctx->graphics))
    (t nil)
  )
)

procedure(a2k_render_machine_source_signatures(ctx)
  let((out category)
    out = "\nMachine Source Signatures\n-------------------------\n"
    foreach(category a2k_source_signature_categories()
      out = strcat(out sprintf(nil "A2K_SOURCE_SIGNATURE %s %s\n"
        category
        a2k_sig_from_entries(a2k_source_signature_entries(ctx category))
      ))
    )
    out
  )
)

procedure(a2k_source_count_report_keys()
  list(
    "tracks:total"
    "vias:total"
    "pads:total"
    "pads:F.Cu"
    "pads:B.Cu"
    "pads:*.Cu"
    "pads:F.Paste"
    "pads:B.Paste"
    "pads:F.Mask"
    "pads:B.Mask"
    "pads:*.Mask"
    "zones:total"
    "nets:named"
    "footprints:total"
    "layers:exported"
    "layers:source_copper"
    "layers:compat_padding"
    "graphics:total"
    "graphics:Edge.Cuts"
    "graphics:F.SilkS"
    "graphics:B.SilkS"
    "graphics:F.Mask"
    "graphics:B.Mask"
    "graphics:F.Paste"
    "graphics:B.Paste"
  )
)

procedure(a2k_render_machine_source_counts(sourceCounts)
  let((out key)
    out = "\nMachine Source Counts\n---------------------\n"
    foreach(key a2k_source_count_report_keys()
      out = strcat(out sprintf(nil "A2K_SOURCE_COUNT %s %d\n" key sourceCounts[key]))
    )
    out
  )
)

procedure(a2k_render_report(ctx)
  let((segmentCounts zoneCounts)
    segmentCounts = a2k_output_count_segments_by_layer(ctx->segments)
    zoneCounts = a2k_output_count_zones_by_layer(ctx->zones)
    strcat(
      "Allegro2KiCad Export Report\n"
      "============================\n"
      "\nSource Counts\n"
      "-------------\n"
      sprintf(nil "Tracks: %d\n" ctx->sourceCounts["tracks:total"])
      sprintf(nil "Vias: %d\n" ctx->sourceCounts["vias:total"])
      sprintf(nil "Pads: %d\n" ctx->sourceCounts["pads:total"])
      sprintf(nil "Copper Pours: %d\n" ctx->sourceCounts["zones:total"])
      sprintf(nil "Named Nets: %d\n" ctx->sourceCounts["nets:named"])
      sprintf(nil "Footprints: %d\n" ctx->sourceCounts["footprints:total"])
      sprintf(nil "Layers: %d\n" ctx->sourceCounts["layers:exported"])
      sprintf(nil "Graphics: %d\n" ctx->sourceCounts["graphics:total"])
      "\nOutput Counts\n"
      "-------------\n"
      sprintf(nil "Segments: %d\n" segmentCounts["tracks:total"])
      sprintf(nil "Vias: %d\n" length(ctx->vias))
      sprintf(nil "Pads: %d\n" a2k_count_pads(ctx->footprints))
      sprintf(nil "Zones: %d\n" zoneCounts["zones:total"])
      sprintf(nil "Footprints: %d\n" length(ctx->footprints))
      sprintf(nil "Parser Command: %s\n" if(ctx->parserCommand then ctx->parserCommand else "not run inside Allegro"))
      sprintf(nil "Parser Result: %s\n" if(ctx->parserResult then ctx->parserResult else "not run inside Allegro"))
      a2k_render_machine_source_counts(ctx->sourceCounts)
      a2k_render_machine_source_signatures(ctx)
      "\nWarnings\n"
      "--------\n"
      a2k_render_warnings(ctx->warnings)
    )
  )
)

procedure(a2k_write_report(ctx paths)
  a2k_write_text_file(paths->reportPath a2k_render_report(ctx))
)
