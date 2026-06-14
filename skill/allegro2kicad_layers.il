; Allegro to KiCad layer mapping.

procedure(a2k_map_copper_layers(allegroNames)
  let((count layers index name kicadName layerId)
    count = length(allegroNames)
    layers = nil
    index = 0
    foreach(name allegroNames
      kicadName = cond(
        (index == 0 "F.Cu")
        (index == count - 1 "B.Cu")
        (t sprintf(nil "In%d.Cu" index))
      )
      layerId = if(index == count - 1 then 31 else index)
      layers = append1(layers list("id" layerId "name" kicadName "type" "signal" "allegro" name))
      index = index + 1
    )
    layers
  )
)

procedure(a2k_even_copper_layer_names(copperNames)
  let((count padded index name)
    count = length(copperNames)
    if((count < 2) || (mod(count 2) == 0) then
      copperNames
    else
      padded = nil
      index = 0
      foreach(name copperNames
        when(index == count - 1
          padded = append1(padded sprintf(nil "__A2K_COMPAT_UNUSED_COPPER_%d__" count))
        )
        padded = append1(padded name)
        index = index + 1
      )
      padded
    )
  )
)

procedure(a2k_layer_record_prop(record key)
  cadr(member(key record))
)

procedure(a2k_is_copper_xsection(xsection)
  if(xsection && xsection->name && (xsection->conductor || xsection->layerType == "CONDUCTOR" || xsection->layerType == "PLANE") then t else nil)
)

procedure(a2k_copper_names_from_xsections(xsections)
  let((names xsection)
    names = nil
    foreach(xsection xsections
      when(a2k_is_copper_xsection(xsection)
        names = append1(names xsection->name)
      )
    )
    names
  )
)

procedure(a2k_allegro_layer_leaf(layerName)
  let((text slash)
    text = a2k_string_or_empty(layerName)
    slash = a2k_last_index_of_any(text list("/"))
    if(slash > 0 then substring(text slash + 1 strlen(text) - slash) else text)
  )
)

procedure(a2k_kicad_copper_layer_name(layerName)
  let((leaf)
    leaf = a2k_allegro_layer_leaf(layerName)
    cond(
      ((layerName == "F.Cu" || leaf == "TOP")
        "F.Cu")
      ((layerName == "B.Cu" || leaf == "BOTTOM")
        "B.Cu")
      (rexMatchp("^In[0-9]+\\.Cu$" layerName)
        layerName)
      (t
        layerName)
    )
  )
)

procedure(a2k_build_layer_map(copperNames)
  let((map layers layer allegro kicad)
    map = makeTable("a2k_layer_map" nil)
    layers = a2k_map_copper_layers(copperNames)
    foreach(layer layers
      allegro = a2k_layer_record_prop(layer "allegro")
      kicad = a2k_layer_record_prop(layer "name")
      map[allegro] = kicad
      map[strcat("ETCH/" allegro)] = kicad
      map[kicad] = kicad
    )
    map
  )
)

procedure(a2k_kicad_copper_layer_name_from_map(layerName layerMap)
  let((name leaf mapped)
    name = a2k_string_or_empty(layerName)
    leaf = a2k_allegro_layer_leaf(name)
    mapped = nil
    when(layerMap
      mapped = layerMap[name]
      when(mapped == nil
        mapped = layerMap[leaf]
      )
      when(mapped == nil
        mapped = layerMap[strcat("ETCH/" leaf)]
      )
    )
    if(mapped then mapped else a2k_kicad_copper_layer_name(layerName))
  )
)

procedure(a2k_standard_non_copper_layers()
  list(
    list("id" 32 "name" "B.Adhes" "type" "user")
    list("id" 33 "name" "F.Adhes" "type" "user")
    list("id" 34 "name" "B.Paste" "type" "user")
    list("id" 35 "name" "F.Paste" "type" "user")
    list("id" 36 "name" "B.SilkS" "type" "user")
    list("id" 37 "name" "F.SilkS" "type" "user")
    list("id" 38 "name" "B.Mask" "type" "user")
    list("id" 39 "name" "F.Mask" "type" "user")
    list("id" 44 "name" "Edge.Cuts" "type" "user")
    list("id" 45 "name" "Margin" "type" "user")
    list("id" 46 "name" "B.CrtYd" "type" "user")
    list("id" 47 "name" "F.CrtYd" "type" "user")
    list("id" 48 "name" "B.Fab" "type" "user")
    list("id" 49 "name" "F.Fab" "type" "user")
  )
)

procedure(a2k_build_layers(copperNames)
  append(a2k_map_copper_layers(copperNames) a2k_standard_non_copper_layers())
)
