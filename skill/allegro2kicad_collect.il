; Direct Allegro database collection.

procedure(a2k_make_context_for_layers(copperNames)
  let((ctx exportCopperNames paddingCount)
    exportCopperNames = a2k_even_copper_layer_names(copperNames)
    paddingCount = length(exportCopperNames) - length(copperNames)
    ctx = makeTable("a2k_ctx" nil)
    ctx->warnings = nil
    ctx->layers = a2k_build_layers(exportCopperNames)
    ctx->layerMap = a2k_build_layer_map(exportCopperNames)
    ctx->nets = list(list("id" 0 "name" ""))
    ctx->segments = nil
    ctx->vias = nil
    ctx->footprints = nil
    ctx->zones = nil
    ctx->graphics = nil
    ctx->sourceCounts = makeTable("a2k_source_counts" 0)
    ctx->outputCounts = makeTable("a2k_output_counts" 0)
    ctx->sourceCounts["layers:exported"] = length(ctx->layers)
    ctx->sourceCounts["layers:source_copper"] = length(copperNames)
    ctx->sourceCounts["layers:compat_padding"] = paddingCount
    when(paddingCount > 0
      a2k_warn(ctx sprintf(nil "Inserted %d empty compatibility copper layer(s) because KiCad requires an even copper layer count." paddingCount))
    )
    ctx
  )
)

procedure(a2k_make_context()
  a2k_make_context_for_layers(list("TOP" "BOTTOM"))
)

procedure(a2k_default_copper_layer_names()
  list("TOP" "BOTTOM")
)

procedure(a2k_design_copper_layer_names(design)
  let((result names)
    names = nil
    when(design && design->a2kCopperLayers
      names = design->a2kCopperLayers
    )
    when((names == nil) && fboundp('axlXSectionGet)
      result = errset(axlXSectionGet(nil 'all) nil)
      when(result && car(result)
        names = a2k_copper_names_from_xsections(car(result))
      )
    )
    if(names then names else a2k_default_copper_layer_names())
  )
)

procedure(a2k_collect_nets(design ctx)
  let((net id name)
    id = 1
    foreach(net design->nets
      name = if(net->name then net->name else sprintf(nil "N-%d" id))
      ctx->nets = append1(ctx->nets list("id" id "name" name "dbid" net))
      a2k_bump_source_count(ctx "nets:named")
      id = id + 1
    )
  )
)

procedure(a2k_net_id_for_name(ctx netName)
  let((net found)
    found = 0
    foreach(net ctx->nets
      when(a2k_prop(net "name") == netName
        found = a2k_prop(net "id")
      )
    )
    found
  )
)

procedure(a2k_count_key(prefix layer)
  strcat(prefix ":" if(layer then layer else ""))
)

procedure(a2k_bump_count(table key)
  table[key] = table[key] + 1
)

procedure(a2k_bump_source_count(ctx key)
  a2k_bump_count(ctx->sourceCounts key)
)

procedure(a2k_collect_path_segment(segment net ctx units_per_mm)
  let((p1 p2 layerName netName netId width)
    when(segment->startEnd
      netName = if(net && net->name then net->name else "")
      layerName = a2k_kicad_copper_layer_name_from_map(if(segment->layer then segment->layer else "F.Cu") ctx->layerMap)
      a2k_bump_count(ctx->sourceCounts a2k_count_key("tracks" layerName))
      a2k_bump_count(ctx->sourceCounts "tracks:total")
      p1 = a2k_point_to_mm(car(segment->startEnd) units_per_mm)
      p2 = a2k_point_to_mm(cadr(segment->startEnd) units_per_mm)
      width = if(segment->width then segment->width else 0.0)
      netId = a2k_net_id_for_name(ctx netName)
      ctx->segments = append1(ctx->segments list(
        "x1" car(p1) "y1" cadr(p1)
        "x2" car(p2) "y2" cadr(p2)
        "width" a2k_num_to_mm(width units_per_mm)
        "layer" layerName
        "netId" netId
        "uuid" a2k_stable_uuid(sprintf(nil "seg:%s:%L:%L" netName p1 p2))
      ))
    )
  )
)

procedure(a2k_collect_path(path net ctx units_per_mm)
  let((segment)
    foreach(segment path->segments
      a2k_collect_path_segment(segment net ctx units_per_mm)
    )
  )
)

procedure(a2k_via_span_layers(via ctx)
  let((span definition)
    span = if(via->startEnd then via->startEnd else nil)
    definition = via->definition
    when((span == nil) && definition && definition->startEnd
      span = definition->startEnd
    )
    if(span && car(span) && cadr(span) then
      list(
        a2k_kicad_copper_layer_name_from_map(car(span) ctx->layerMap)
        a2k_kicad_copper_layer_name_from_map(cadr(span) ctx->layerMap)
      )
    else
      list("F.Cu" "B.Cu")
    )
  )
)

procedure(a2k_collect_via_object(via net ctx units_per_mm)
  let((pt netName netId diameter drill spanLayers)
    when(via->xy
      a2k_bump_count(ctx->sourceCounts "vias:total")
      pt = a2k_point_to_mm(via->xy units_per_mm)
      netName = ""
      when(net && net->name
        netName = net->name
      )
      when(via->net && via->net->name
        netName = via->net->name
      )
      netId = a2k_net_id_for_name(ctx netName)
      diameter = if(via->diameter then via->diameter else 0.8 * units_per_mm)
      drill = if(via->drill then via->drill else 0.4 * units_per_mm)
      spanLayers = a2k_via_span_layers(via ctx)
      ctx->vias = append1(ctx->vias list(
        "x" car(pt)
        "y" cadr(pt)
        "size" a2k_num_to_mm(diameter units_per_mm)
        "drill" a2k_num_to_mm(drill units_per_mm)
        "startLayer" car(spanLayers)
        "endLayer" cadr(spanLayers)
        "netId" netId
        "uuid" a2k_stable_uuid(sprintf(nil "via:%s:%L" netName pt))
      ))
    )
  )
)

procedure(a2k_collect_branch_child(child net ctx units_per_mm)
  when(child
    cond(
      ((child->objType == "path")
        a2k_collect_path(child net ctx units_per_mm))
      ((child->objType == "via")
        a2k_collect_via_object(child net ctx units_per_mm))
      ((child->segments)
        a2k_collect_path(child net ctx units_per_mm))
    )
  )
)

procedure(a2k_collect_clines_from_net(net ctx units_per_mm)
  let((branch cline child)
    foreach(branch net->branches
      foreach(cline branch->clines
        a2k_collect_path(cline net ctx units_per_mm)
      )
      foreach(child branch->children
        a2k_collect_branch_child(child net ctx units_per_mm)
      )
    )
  )
)

procedure(a2k_collect_vias(design ctx units_per_mm)
  let((via)
    foreach(via design->vias
      a2k_collect_via_object(via nil ctx units_per_mm)
    )
  )
)

procedure(a2k_pad_layers_for_symbol(symbol)
  if(symbol->mirror then list("B.Cu" "B.Paste" "B.Mask") else list("F.Cu" "F.Paste" "F.Mask"))
)

procedure(a2k_pad_layers_for_kicad_copper(kicadLayer symbol)
  let((isInner)
    isInner = rexMatchp("^In[0-9]+\\.Cu$" kicadLayer)
    cond(
      ((kicadLayer == "F.Cu")
        list("F.Cu" "F.Paste" "F.Mask"))
      ((kicadLayer == "B.Cu")
        list("B.Cu" "B.Paste" "B.Mask"))
      (isInner
        list(kicadLayer))
      (t
        a2k_pad_layers_for_symbol(symbol))
    )
  )
)

procedure(a2k_pad_layers_for_pin(pin symbol ctx)
  let((layer kicadLayer)
    if(a2k_pin_is_through(pin) then
      list("*.Cu" "*.Mask")
    else
      layer = a2k_pin_regular_etch_layer(pin)
      if(layer then
        kicadLayer = a2k_kicad_copper_layer_name_from_map(layer ctx->layerMap)
        a2k_pad_layers_for_kicad_copper(kicadLayer symbol)
      else
        a2k_pad_layers_for_symbol(symbol)
      )
    )
  )
)

procedure(a2k_abs_num(value)
  if(value < 0.0 then -value else value)
)

procedure(a2k_min_num(a b)
  if(a < b then a else b)
)

procedure(a2k_bbox_size_to_mm(bBox units_per_mm)
  let((p1 p2 sx sy)
    when(bBox && car(bBox) && cadr(bBox)
      p1 = car(bBox)
      p2 = cadr(bBox)
      sx = a2k_num_to_mm(a2k_abs_num(car(p2) - car(p1)) units_per_mm)
      sy = a2k_num_to_mm(a2k_abs_num(cadr(p2) - cadr(p1)) units_per_mm)
      when(sx > 0.0 && sy > 0.0
        list(sx sy)
      )
    )
  )
)

procedure(a2k_is_regular_etch_pad(pad)
  let((layer)
    layer = a2k_string_or_empty(pad->layer)
    if((pad->type == "REGULAR") && rexMatchp("ETCH/" layer) then t else nil)
  )
)

procedure(a2k_pin_regular_etch_pad(pin)
  let((pad found)
    found = nil
    foreach(pad pin->pads
      when((found == nil) && a2k_is_regular_etch_pad(pad) && a2k_bbox_size_to_mm(pad->bBox 1.0)
        found = pad
      )
    )
    found
  )
)

procedure(a2k_pin_regular_etch_pad_size(pin units_per_mm)
  let((pad)
    pad = a2k_pin_regular_etch_pad(pin)
    when(pad
      a2k_bbox_size_to_mm(pad->bBox units_per_mm)
    )
  )
)

procedure(a2k_pin_regular_etch_layer(pin)
  let((pad)
    pad = a2k_pin_regular_etch_pad(pin)
    when(pad
      pad->layer
    )
  )
)

procedure(a2k_symbol_layer(symbol ctx)
  let((pin layer)
    layer = nil
    foreach(pin symbol->pins
      when(layer == nil
        layer = a2k_pin_regular_etch_layer(pin)
      )
    )
    if(layer then a2k_kicad_copper_layer_name_from_map(layer ctx->layerMap) else if(symbol->mirror then "B.Cu" else "F.Cu"))
  )
)

procedure(a2k_pin_local_point(pin symbol units_per_mm)
  let((pinPt symbolPt)
    cond(
      ((pin->relxy)
        a2k_point_to_mm(pin->relxy units_per_mm))
      ((pin->xy && symbol->xy)
        pinPt = pin->xy
        symbolPt = symbol->xy
        a2k_point_to_mm(list(car(pinPt) - car(symbolPt) cadr(pinPt) - cadr(symbolPt)) units_per_mm))
      ((pin->xy)
        a2k_point_to_mm(pin->xy units_per_mm))
      (t
        list(0.0 0.0))
    )
  )
)

procedure(a2k_pin_pad_size(pin units_per_mm)
  let((size)
    size = a2k_pin_regular_etch_pad_size(pin units_per_mm)
    when(size == nil
      size = a2k_bbox_size_to_mm(pin->bBox units_per_mm)
    )
    if(size then size else list(1.0 1.0))
  )
)

procedure(a2k_pin_is_through(pin)
  let((definition type)
    definition = pin->definition
    type = if(definition && definition->type then definition->type else "")
    if(pin->isThrough || (definition && definition->isThrough) || type == "through" then t else nil)
  )
)

procedure(a2k_pin_pad_type(pin)
  if(a2k_pin_is_through(pin) then "thru_hole" else "smd")
)

procedure(a2k_pin_pad_shape(pin padSize)
  let((pad figureName)
    pad = a2k_pin_regular_etch_pad(pin)
    figureName = if(pad && pad->figureName then pad->figureName else "")
    cond(
      (a2k_pin_is_through(pin)
        if(a2k_abs_num(car(padSize) - cadr(padSize)) < 0.001 then "circle" else "oval"))
      (rexMatchp("CIRCLE" figureName)
        "circle")
      (rexMatchp("OBLONG" figureName)
        "oval")
      (t
        "rect")
    )
  )
)

procedure(a2k_pin_drill_to_mm(pin units_per_mm padSize)
  let((definition drill)
    definition = pin->definition
    drill = nil
    when(definition
      when(definition->drillDiameter && definition->drillDiameter > 0.0
        drill = definition->drillDiameter
      )
      when((drill == nil) && definition->drillFigureWidth && definition->drillFigureWidth > 0.0
        drill = definition->drillFigureWidth
      )
    )
    if(drill && drill > 0.0 then
      a2k_num_to_mm(drill units_per_mm)
    else
      if(a2k_pin_is_through(pin) then 0.5 * a2k_min_num(car(padSize) cadr(padSize)) else nil)
    )
  )
)

procedure(a2k_collect_symbols(design ctx units_per_mm)
  let((symbol pin pt fp pads ref value netName netId pinName symbolPt rotation padSize padRotation padType padShape padLayers padLayer padDrill)
    foreach(symbol design->symbols
      a2k_bump_source_count(ctx "footprints:total")
      pads = nil
      ref = if(symbol->refdes then symbol->refdes else if(symbol->name then symbol->name else "REF**"))
      value = if(symbol->deviceType then symbol->deviceType else "VAL**")
      foreach(pin symbol->pins
        a2k_bump_count(ctx->sourceCounts "pads:total")
        pt = a2k_pin_local_point(pin symbol units_per_mm)
        padSize = a2k_pin_pad_size(pin units_per_mm)
        padRotation = if(pin->rotation then pin->rotation else 0.0)
        padType = a2k_pin_pad_type(pin)
        padShape = a2k_pin_pad_shape(pin padSize)
        padLayers = a2k_pad_layers_for_pin(pin symbol ctx)
        foreach(padLayer padLayers
          a2k_bump_source_count(ctx a2k_count_key("pads" padLayer))
        )
        padDrill = a2k_pin_drill_to_mm(pin units_per_mm padSize)
        netName = if(pin->net then pin->net->name else "")
        netId = a2k_net_id_for_name(ctx netName)
        pinName = if(pin->number then pin->number else if(pin->name then pin->name else "?"))
        pads = append1(pads list(
          "name" pinName
          "type" padType
          "shape" padShape
          "x" car(pt)
          "y" cadr(pt)
          "rotation" padRotation
          "sx" car(padSize)
          "sy" cadr(padSize)
          "drill" padDrill
          "layers" padLayers
          "netId" netId
          "netName" netName
          "uuid" a2k_stable_uuid(sprintf(nil "pad:%s:%s:%L" ref pinName pt))
        ))
      )
      symbolPt = a2k_point_to_mm(if(symbol->xy then symbol->xy else list(0 0)) units_per_mm)
      rotation = if(symbol->rotation then symbol->rotation else 0.0)
      fp = list(
        "name" strcat("A2K:" a2k_escape_kicad_string(ref))
        "ref" ref
        "value" value
        "layer" a2k_symbol_layer(symbol ctx)
        "x" car(symbolPt)
        "y" cadr(symbolPt)
        "rotation" rotation
        "uuid" a2k_stable_uuid(sprintf(nil "fp:%s" ref))
        "pads" pads
      )
      ctx->footprints = append1(ctx->footprints fp)
    )
  )
)

procedure(a2k_is_board_outline_layer(layer)
  let((name)
    name = a2k_string_or_empty(layer)
    if(rexMatchp("BOARD GEOMETRY" name) && rexMatchp("OUTLINE" name) then t else nil)
  )
)

procedure(a2k_segment_points_to_edge_lines(shape ctx units_per_mm)
  let((seg p1 p2)
    foreach(seg shape->segments
      when(seg->startEnd
        p1 = a2k_point_to_mm(car(seg->startEnd) units_per_mm)
        p2 = a2k_point_to_mm(cadr(seg->startEnd) units_per_mm)
        a2k_bump_source_count(ctx "graphics:total")
        a2k_bump_source_count(ctx "graphics:Edge.Cuts")
        ctx->graphics = append1(ctx->graphics list(
          "type" "line"
          "layer" "Edge.Cuts"
          "x1" car(p1)
          "y1" cadr(p1)
          "x2" car(p2)
          "y2" cadr(p2)
          "width" 0.1
          "uuid" a2k_stable_uuid(sprintf(nil "edge:%L:%L" p1 p2))
        ))
      )
    )
  )
)

procedure(a2k_kicad_non_copper_layer_name(layer)
  let((name)
    name = a2k_string_or_empty(layer)
    cond(
      (rexMatchp("SILKSCREEN_TOP" name)
        "F.SilkS")
      (rexMatchp("SILKSCREEN_BOTTOM" name)
        "B.SilkS")
      (rexMatchp("SOLDERMASK_TOP" name)
        "F.Mask")
      (rexMatchp("SOLDERMASK_BOTTOM" name)
        "B.Mask")
      (rexMatchp("PASTEMASK_TOP" name)
        "F.Paste")
      (rexMatchp("PASTEMASK_BOTTOM" name)
        "B.Paste")
      (t
        nil
      )
    )
  )
)

procedure(a2k_add_graphic_count(ctx layerName)
  a2k_bump_source_count(ctx "graphics:total")
  a2k_bump_source_count(ctx a2k_count_key("graphics" layerName))
)

procedure(a2k_points_signature(pts)
  let((count hash pt pointText)
    count = 0
    hash = 5381
    foreach(pt pts
      count = count + 1
      pointText = sprintf(nil "%.6f,%.6f" car(pt) cadr(pt))
      hash = mod((hash * 33) + a2k_hash_string(pointText) + count 2147483647)
    )
    sprintf(nil "pts:%d:%d" count hash)
  )
)

procedure(a2k_shape_to_graphics(shape layerName ctx units_per_mm)
  let((seg p1 p2 pts)
    foreach(seg shape->segments
      when(seg->startEnd
        p1 = a2k_point_to_mm(car(seg->startEnd) units_per_mm)
        p2 = a2k_point_to_mm(cadr(seg->startEnd) units_per_mm)
        a2k_add_graphic_count(ctx layerName)
        ctx->graphics = append1(ctx->graphics list(
          "type" "line"
          "layer" layerName
          "x1" car(p1)
          "y1" cadr(p1)
          "x2" car(p2)
          "y2" cadr(p2)
          "width" 0.1
          "uuid" a2k_stable_uuid(sprintf(nil "graphic:%s:%L:%L" layerName p1 p2))
        ))
      )
    )
    when(length(shape->segments) == 0
      pts = a2k_points_from_shape(shape units_per_mm)
      when(pts && length(pts) > 1
        a2k_add_graphic_count(ctx layerName)
        ctx->graphics = append1(ctx->graphics list(
          "type" "poly"
          "layer" layerName
          "pts" pts
          "width" 0.1
          "uuid" a2k_stable_uuid(sprintf(nil "graphic-poly:%s:%s" layerName a2k_points_signature(pts)))
        ))
      )
    )
  )
)

procedure(a2k_polygons_from_shape(shape)
  let((polygons result)
    polygons = nil
    result = errset(shape->a2kPolygons nil)
    when(result
      polygons = car(result)
    )
    when((polygons == nil) && fboundp('axlPolyFromDB)
      result = errset(axlPolyFromDB(shape) nil)
      when(result
        polygons = car(result)
      )
    )
    polygons
  )
)

procedure(a2k_points_from_polygon(poly units_per_mm)
  let((pts vertices result vertex point)
    pts = nil
    result = errset(poly->vertices nil)
    when(result
      vertices = car(result)
    )
    foreach(vertex vertices
      point = car(vertex)
      when(point
        pts = append1(pts a2k_point_to_mm(point units_per_mm))
      )
    )
    pts
  )
)

procedure(a2k_points_from_polygons(polygons units_per_mm)
  let((pts poly polyPts)
    pts = nil
    foreach(poly polygons
      when(pts == nil
        polyPts = a2k_points_from_polygon(poly units_per_mm)
        when(polyPts
          pts = polyPts
        )
      )
    )
    pts
  )
)

procedure(a2k_points_from_shape(shape units_per_mm)
  let((pts polygons points segments result point seg)
    polygons = a2k_polygons_from_shape(shape)
    pts = a2k_points_from_polygons(polygons units_per_mm)
    when(pts == nil
      result = errset(shape->points nil)
      when(result
        points = car(result)
      )
      foreach(point points
        pts = append1(pts a2k_point_to_mm(point units_per_mm))
      )
    )
    result = errset(shape->segments nil)
    when(result
      segments = car(result)
    )
    when((pts == nil) && segments
      foreach(seg segments
        when(seg->startEnd
          pts = append1(pts a2k_point_to_mm(car(seg->startEnd) units_per_mm))
        )
      )
    )
    pts
  )
)

procedure(a2k_shape_to_zone(shape ctx units_per_mm)
  let((pts point netName netId layerName)
    pts = a2k_points_from_shape(shape units_per_mm)
    when(pts
      layerName = a2k_kicad_copper_layer_name_from_map(if(shape->layer then shape->layer else "F.Cu") ctx->layerMap)
      a2k_bump_count(ctx->sourceCounts a2k_count_key("zones" layerName))
      a2k_bump_count(ctx->sourceCounts "zones:total")
      netName = if(shape->net then shape->net->name else "")
      netId = a2k_net_id_for_name(ctx netName)
      ctx->zones = append1(ctx->zones list(
        "layer" layerName
        "netId" netId
        "netName" netName
        "pts" pts
        "uuid" a2k_stable_uuid(sprintf(nil "zone:%s:%s" netName a2k_points_signature(pts)))
      ))
    )
  )
)

procedure(a2k_collect_shape_list(shapes ctx units_per_mm)
  let((shape nonCopperLayer)
    foreach(shape shapes
      cond(
        (shape->net
          a2k_shape_to_zone(shape ctx units_per_mm)
        )
        (a2k_is_board_outline_layer(shape->layer)
          a2k_segment_points_to_edge_lines(shape ctx units_per_mm)
        )
        (t
          nonCopperLayer = a2k_kicad_non_copper_layer_name(shape->layer)
          when(nonCopperLayer
            a2k_shape_to_graphics(shape nonCopperLayer ctx units_per_mm)
          )
        )
      )
    )
  )
)

procedure(a2k_collect_shapes(ctx units_per_mm)
  let((shapes)
    shapes = if(fboundp('axlDBGetShapes) then axlDBGetShapes(nil) else nil)
    when(shapes
      a2k_collect_shape_list(shapes ctx units_per_mm)
    )
  )
)

procedure(a2k_collect_design(design)
  let((ctx units_per_mm net)
    ctx = a2k_make_context_for_layers(a2k_design_copper_layer_names(design))
    units_per_mm = if(fboundp('axlDBGetDesignUnits) then a2k_units_per_mm_from_design_units(axlDBGetDesignUnits()) else 1000.0)
    when(design && design->nets
      a2k_collect_nets(design ctx)
      foreach(net design->nets
        when(net->branches
          a2k_collect_clines_from_net(net ctx units_per_mm)
        )
      )
    )
    when(design && design->vias
      a2k_collect_vias(design ctx units_per_mm)
    )
    when(design && design->symbols
      a2k_collect_symbols(design ctx units_per_mm)
    )
    a2k_collect_shapes(ctx units_per_mm)
    ctx
  )
)
