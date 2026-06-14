; Core helpers for Allegro to KiCad export.

procedure(a2k_string_or_empty(value)
  if(value then sprintf(nil "%s" value) else "")
)

procedure(a2k_escape_kicad_string(value)
  let((input output i ch)
    input = a2k_string_or_empty(value)
    output = ""
    for(i 1 strlen(input)
      ch = substring(input i 1)
      cond(
        (ch == "\\" output = strcat(output "\\\\"))
        (ch == "\"" output = strcat(output "\\\""))
        (t output = strcat(output ch))
      )
    )
    output
  )
)

procedure(a2k_quote(value)
  strcat("\"" a2k_escape_kicad_string(value) "\"")
)

procedure(a2k_num_to_mm(value units_per_mm)
  if(units_per_mm == nil || units_per_mm == 0.0 then
    value
  else
    value / units_per_mm
  )
)

procedure(a2k_pow10(count)
  let((value i)
    value = 1.0
    for(i 1 count
      value = value * 10.0
    )
    value
  )
)

procedure(a2k_units_per_mm_from_design_units(units)
  let((unitName)
    unitName = if(units then car(units) else "")
    cond(
      ((unitName == "millimeters" || unitName == "millimeter")
        1.0)
      ((unitName == "microns" || unitName == "micron")
        1000.0)
      ((unitName == "mils" || unitName == "mil")
        1000.0 / 25.4)
      ((unitName == "inches" || unitName == "inch")
        1.0 / 25.4)
      (t
        1.0)
    )
  )
)

procedure(a2k_point_to_mm(point units_per_mm)
  list(
    a2k_num_to_mm(car(point) units_per_mm)
    -a2k_num_to_mm(cadr(point) units_per_mm)
  )
)

procedure(a2k_char_code(text index)
  charToInt(stringToSymbol(substring(text index 1)))
)

procedure(a2k_hash_string(seed)
  let((text hash i)
    text = a2k_string_or_empty(seed)
    hash = 5381 + strlen(text)
    for(i 1 strlen(text)
      hash = mod((hash * 33) + a2k_char_code(text i) + i 2147483647)
    )
    hash
  )
)

procedure(a2k_dec(width value)
  let((out)
    out = sprintf(nil "%d" abs(value))
    while(strlen(out) > width
      out = substring(out 2 strlen(out) - 1)
    )
    while(strlen(out) < width
      out = strcat("0" out)
    )
    out
  )
)

procedure(a2k_stable_uuid(seed)
  let((h1 h2 h3 h4)
    h1 = a2k_hash_string(seed)
    h2 = a2k_hash_string(strcat(seed ":2"))
    h3 = a2k_hash_string(strcat(seed ":3"))
    h4 = a2k_hash_string(strcat(seed ":4"))
    strcat(
      a2k_dec(8 h1)
      "-"
      a2k_dec(4 h2)
      "-"
      a2k_dec(4 h3)
      "-"
      a2k_dec(4 h4)
      "-"
      a2k_dec(8 h1)
      a2k_dec(4 h2)
    )
  )
)

procedure(a2k_warn(ctx message)
  ctx->warnings = append1(ctx->warnings message)
  message
)

procedure(a2k_last_index_of_any(text chars)
  let((i ch found)
    found = 0
    for(i 1 strlen(text)
      ch = substring(text i 1)
      when(member(ch chars)
        found = i
      )
    )
    found
  )
)

procedure(a2k_basename_without_ext(path)
  let((slash dot name)
    slash = a2k_last_index_of_any(path list("/" "\\"))
    name = if(slash > 0 then substring(path slash + 1 strlen(path) - slash) else path)
    dot = a2k_last_index_of_any(name list("."))
    if(dot > 0 then substring(name 1 dot - 1) else name)
  )
)

procedure(a2k_dirname(path)
  let((slash)
    slash = a2k_last_index_of_any(path list("/" "\\"))
    if(slash > 0 then substring(path 1 slash) else "")
  )
)

procedure(a2k_design_drawing_path(design)
  let((drawing result)
    drawing = if(design && design->drawing then design->drawing else "")
    when((drawing == nil || drawing == "") && fboundp('axlGetDrawingName)
      result = errset(axlGetDrawingName() nil)
      when(result && car(result)
        drawing = car(result)
      )
    )
    when((drawing == nil || drawing == "") && boundp('a2k_source_board_path) && a2k_source_board_path
      drawing = a2k_source_board_path
    )
    when((drawing == nil || drawing == "") && fboundp('axlCurrentDesign)
      result = errset(axlCurrentDesign() nil)
      when(result && car(result)
        drawing = strcat(car(result) ".brd")
      )
    )
    if(drawing then drawing else "")
  )
)

procedure(a2k_output_paths(design)
  let((drawing boardName boardDir outputDir paths)
    drawing = a2k_design_drawing_path(design)
    boardName = a2k_basename_without_ext(drawing)
    boardDir = a2k_dirname(drawing)
    outputDir = strcat(boardDir boardName "_kicad")
    paths = makeTable("a2k_paths" nil)
    paths->boardName = boardName
    paths->outputDir = outputDir
    paths->pcbPath = strcat(outputDir "/" boardName ".kicad_pcb")
    paths->proPath = strcat(outputDir "/" boardName ".kicad_pro")
    paths->reportPath = strcat(outputDir "/" boardName "_export_report.txt")
    paths
  )
)
