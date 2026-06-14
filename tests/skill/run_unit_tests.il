; Allegro2KiCad SKILL unit smoke tests.
; Run from Allegro 23.1:
; Run from the repository root with cnskill:

procedure(a2k_test_assert_equal(label actual expected)
  unless(actual == expected
    error(sprintf(nil "FAIL %s actual=%L expected=%L" label actual expected))
  )
  printf("PASS %s\n" label)
)

procedure(a2k_test_assert_true(label actual)
  unless(actual
    error(sprintf(nil "FAIL %s actual=%L expected=truthy" label actual))
  )
  printf("PASS %s\n" label)
)

procedure(a2k_run_unit_tests()
  load("skill/allegro2kicad_core.il")

  a2k_test_assert_equal("escape plain" a2k_escape_kicad_string("R1") "R1")
  a2k_test_assert_equal("escape quote" a2k_escape_kicad_string("A\"B") "A\\\"B")
  a2k_test_assert_equal("escape slash" a2k_escape_kicad_string("A\\B") "A\\\\B")
  a2k_test_assert_equal("coord x" car(a2k_point_to_mm(list(1000 2000) 1000.0)) 1.0)
  a2k_test_assert_equal("coord y flipped" cadr(a2k_point_to_mm(list(1000 2000) 1000.0)) -2.0)
  a2k_test_assert_equal("mm design units" a2k_units_per_mm_from_design_units(list("millimeters" 4 10000)) 1.0)
  a2k_test_assert_equal("mil design units" sprintf(nil "%.6f" a2k_units_per_mm_from_design_units(list("mils" 3 1000))) "39.370079")
  a2k_test_assert_equal("uuid stable" a2k_stable_uuid("net:GND") a2k_stable_uuid("net:GND"))
  a2k_test_uuid = a2k_stable_uuid("net:GND")
  a2k_test_assert_equal("uuid length" strlen(a2k_test_uuid) 36)
  a2k_test_assert_equal("uuid dash 1" substring(a2k_test_uuid 9 1) "-")
  a2k_test_assert_equal("uuid dash 2" substring(a2k_test_uuid 14 1) "-")
  a2k_test_assert_equal("uuid dash 3" substring(a2k_test_uuid 19 1) "-")
  a2k_test_assert_equal("uuid dash 4" substring(a2k_test_uuid 24 1) "-")

  load("skill/allegro2kicad_writer.il")

  a2k_test_ctx = makeTable("a2k_test_ctx" nil)
  a2k_test_ctx->layers = list(
    list("id" 0 "name" "F.Cu" "type" "signal")
    list("id" 31 "name" "B.Cu" "type" "signal")
    list("id" 44 "name" "Edge.Cuts" "type" "user")
  )
  a2k_test_ctx->nets = list(list("id" 0 "name" "") list("id" 1 "name" "GND"))
  a2k_test_ctx->segments = nil
  a2k_test_ctx->vias = nil
  a2k_test_ctx->footprints = nil
  a2k_test_ctx->zones = nil
  a2k_test_ctx->graphics = nil

  a2k_test_board = a2k_render_pcb(a2k_test_ctx)
  a2k_test_assert_equal("pcb has root" rexMatchp("kicad_pcb" a2k_test_board) t)
  a2k_test_assert_equal("pcb has fcu" rexMatchp("\"F.Cu\"" a2k_test_board) t)
  a2k_test_assert_equal("pcb has embedded fonts" rexMatchp("embedded_fonts no" a2k_test_board) t)

  a2k_test_project = a2k_render_project("unit_test")
  a2k_test_assert_equal("project has board name" rexMatchp("unit_test" a2k_test_project) t)

  load("skill/allegro2kicad.il")
  a2k_test_assert_true("entry command function" fboundp('allegro2kicad_export))

  a2k_test_design = makeTable("a2k_test_design" nil)
  a2k_test_design->drawing = "C:/boards/demo.brd"
  a2k_test_paths = a2k_output_paths(a2k_test_design)
  a2k_test_assert_equal("output board name" a2k_test_paths->boardName "demo")
  a2k_test_assert_equal("output pcb path" a2k_test_paths->pcbPath "C:/boards/demo_kicad/demo.kicad_pcb")
  a2k_source_board_path = "C:/boards/fallback.brd"
  a2k_test_design->drawing = nil
  a2k_test_fallback_paths = a2k_output_paths(a2k_test_design)
  a2k_test_assert_equal("output fallback board name" a2k_test_fallback_paths->boardName "fallback")
  a2k_test_assert_equal("output fallback pcb path" a2k_test_fallback_paths->pcbPath "C:/boards/fallback_kicad/fallback.kicad_pcb")
  a2k_source_board_path = nil

  a2k_test_file = "C:/tmp/allegro2kicad_writer_test.txt"
  when(isFile(a2k_test_file)
    deleteFile(a2k_test_file)
  )
  a2k_write_text_file(a2k_test_file "hello")
  a2k_test_assert_equal("write text file" isFile(a2k_test_file) t)
  deleteFile(a2k_test_file)

  unless(fboundp('a2k_map_copper_layers)
    load("skill/allegro2kicad_layers.il")
  )
  a2k_test_layers = a2k_map_copper_layers(list("TOP" "GND" "BOTTOM"))
  a2k_test_assert_equal("first copper" a2k_prop(car(a2k_test_layers) "name") "F.Cu")
  a2k_test_assert_equal("inner copper" a2k_prop(cadr(a2k_test_layers) "name") "In1.Cu")
  a2k_test_assert_equal("last copper" a2k_prop(caddr(a2k_test_layers) "name") "B.Cu")
  a2k_test_assert_equal("etch top layer" a2k_kicad_copper_layer_name("ETCH/TOP") "F.Cu")
  a2k_test_assert_equal("etch bottom layer" a2k_kicad_copper_layer_name("ETCH/BOTTOM") "B.Cu")
  a2k_test_xs_top = makeTable("a2k_test_xs_top" nil)
  a2k_test_xs_top->name = "TOP"
  a2k_test_xs_top->layerType = "CONDUCTOR"
  a2k_test_xs_dielectric = makeTable("a2k_test_xs_dielectric" nil)
  a2k_test_xs_dielectric->name = nil
  a2k_test_xs_dielectric->layerType = "DIELECTRIC"
  a2k_test_xs_gnd = makeTable("a2k_test_xs_gnd" nil)
  a2k_test_xs_gnd->name = "GND"
  a2k_test_xs_gnd->conductor = t
  a2k_test_xs_bottom = makeTable("a2k_test_xs_bottom" nil)
  a2k_test_xs_bottom->name = "BOTTOM"
  a2k_test_xs_bottom->layerType = "CONDUCTOR"
  a2k_test_assert_equal(
    "xsection copper names"
    a2k_copper_names_from_xsections(list(a2k_test_xs_top a2k_test_xs_dielectric a2k_test_xs_gnd a2k_test_xs_bottom))
    list("TOP" "GND" "BOTTOM")
  )

  unless(fboundp('a2k_collect_design)
    load("skill/allegro2kicad_collect.il")
  )
  a2k_test_odd_ctx = a2k_make_context_for_layers(list("TOP" "S1" "S2" "S3" "BOTTOM"))
  a2k_test_assert_equal("odd copper exports even KiCad layer count" a2k_test_odd_ctx->sourceCounts["layers:exported"] 20)
  a2k_test_assert_equal("odd copper records source copper layer count" a2k_test_odd_ctx->sourceCounts["layers:source_copper"] 5)
  a2k_test_assert_equal("odd copper records compatibility padding" a2k_test_odd_ctx->sourceCounts["layers:compat_padding"] 1)
  a2k_test_assert_equal("odd copper keeps last source layer on bottom" a2k_test_odd_ctx->layerMap["ETCH/BOTTOM"] "B.Cu")
  a2k_test_assert_equal("odd copper keeps last inner source layer mapping" a2k_test_odd_ctx->layerMap["ETCH/S3"] "In3.Cu")
  a2k_test_pts_sig1 = a2k_points_signature(list(list(0.0 0.0) list(1.0 -1.0) list(2.0 -2.0)))
  a2k_test_pts_sig2 = a2k_points_signature(list(list(0.0 0.0) list(1.0 -1.0) list(3.0 -3.0)))
  a2k_test_assert_equal("point signature includes count" rexMatchp("pts:3:" a2k_test_pts_sig1) t)
  a2k_test_assert_equal("point signature distinguishes points" a2k_test_pts_sig1 != a2k_test_pts_sig2 t)

  a2k_test_net1 = makeTable("a2k_test_net1" nil)
  a2k_test_net1->name = "GND"
  a2k_test_net2 = makeTable("a2k_test_net2" nil)
  a2k_test_net2->name = "VCC"
  a2k_test_collect_design = makeTable("a2k_test_collect_design" nil)
  a2k_test_collect_design->nets = list(a2k_test_net1 a2k_test_net2)
  a2k_test_collect_ctx = a2k_collect_design(a2k_test_collect_design)
  a2k_test_assert_equal("collect nets includes net zero" length(a2k_test_collect_ctx->nets) 3)
  a2k_test_assert_equal("collect first named net" a2k_prop(cadr(a2k_test_collect_ctx->nets) "name") "GND")
  a2k_test_assert_equal("source named net count" a2k_test_collect_ctx->sourceCounts["nets:named"] 2)
  a2k_test_assert_equal("source exported layer count" a2k_test_collect_ctx->sourceCounts["layers:exported"] 16)

  a2k_test_ctx->segments = list(list("x1" 0.0 "y1" 0.0 "x2" 1.0 "y2" 0.0 "width" 0.25 "layer" "F.Cu" "netId" 1 "uuid" "11111111-1111-1111-1111-111111111111"))
  a2k_test_ctx->vias = list(list("x" 1.0 "y" 0.0 "size" 0.8 "drill" 0.4 "startLayer" "F.Cu" "endLayer" "B.Cu" "netId" 1 "uuid" "22222222-2222-2222-2222-222222222222"))
  a2k_test_board2 = a2k_render_pcb(a2k_test_ctx)
  a2k_test_assert_equal("segment emitted" rexMatchp("segment" a2k_test_board2) t)
  a2k_test_assert_equal("via emitted" rexMatchp("via" a2k_test_board2) t)

  a2k_test_seg = makeTable("a2k_test_seg" nil)
  a2k_test_seg->startEnd = list(list(0 0) list(1000 0))
  a2k_test_seg->width = 250
  a2k_test_seg->layer = "F.Cu"
  a2k_test_cline = makeTable("a2k_test_cline" nil)
  a2k_test_cline->segments = list(a2k_test_seg)
  a2k_test_branch = makeTable("a2k_test_branch" nil)
  a2k_test_branch->clines = list(a2k_test_cline)
  a2k_test_net1->branches = list(a2k_test_branch)
  a2k_test_via = makeTable("a2k_test_via" nil)
  a2k_test_via->xy = list(1000 0)
  a2k_test_via->diameter = 800
  a2k_test_via->drill = 400
  a2k_test_via->net = a2k_test_net1
  a2k_test_collect_design->vias = list(a2k_test_via)
  a2k_test_routed_ctx = a2k_collect_design(a2k_test_collect_design)
  a2k_test_assert_equal("collect one segment" length(a2k_test_routed_ctx->segments) 1)
  a2k_test_assert_equal("collect one via" length(a2k_test_routed_ctx->vias) 1)

  a2k_test_via_no_size = makeTable("a2k_test_via_no_size" nil)
  a2k_test_via_no_size->xy = list(1.0 0.0)
  a2k_test_via_no_size_ctx = a2k_make_context()
  a2k_collect_via_object(a2k_test_via_no_size nil a2k_test_via_no_size_ctx 1.0)
  a2k_test_assert_equal("via default size mm" a2k_prop(car(a2k_test_via_no_size_ctx->vias) "size") 0.8)
  a2k_test_assert_equal("via default drill mm" a2k_prop(car(a2k_test_via_no_size_ctx->vias) "drill") 0.4)

  a2k_test_inner_via = makeTable("a2k_test_inner_via" nil)
  a2k_test_inner_via->xy = list(1.0 0.0)
  a2k_test_inner_via->diameter = 0.8
  a2k_test_inner_via->drill = 0.4
  a2k_test_inner_via->startEnd = list("ETCH/GND" "ETCH/BOTTOM")
  a2k_test_inner_via_ctx = a2k_make_context_for_layers(list("TOP" "GND" "BOTTOM"))
  a2k_collect_via_object(a2k_test_inner_via nil a2k_test_inner_via_ctx 1.0)
  a2k_test_inner_collected_via = car(a2k_test_inner_via_ctx->vias)
  a2k_test_assert_equal("via maps inner start layer" a2k_prop(a2k_test_inner_collected_via "startLayer") "In1.Cu")
  a2k_test_assert_equal("via maps bottom end layer" a2k_prop(a2k_test_inner_collected_via "endLayer") "B.Cu")

  a2k_test_child_seg = makeTable("a2k_test_child_seg" nil)
  a2k_test_child_seg->startEnd = list(list(0 0) list(2000 0))
  a2k_test_child_seg->width = 500
  a2k_test_child_seg->layer = "ETCH/TOP"
  a2k_test_child_path = makeTable("a2k_test_child_path" nil)
  a2k_test_child_path->objType = "path"
  a2k_test_child_path->segments = list(a2k_test_child_seg)
  a2k_test_child_via = makeTable("a2k_test_child_via" nil)
  a2k_test_child_via->objType = "via"
  a2k_test_child_via->xy = list(2000 0)
  a2k_test_child_via->diameter = 900
  a2k_test_child_via->drill = 450
  a2k_test_child_via->net = a2k_test_net1
  a2k_test_child_branch = makeTable("a2k_test_child_branch" nil)
  a2k_test_child_branch->children = list(a2k_test_child_path a2k_test_child_via)
  a2k_test_net1->branches = list(a2k_test_child_branch)
  a2k_test_collect_design->vias = nil
  a2k_test_child_ctx = a2k_collect_design(a2k_test_collect_design)
  a2k_test_assert_equal("collect branch child segment" length(a2k_test_child_ctx->segments) 1)
  a2k_test_assert_equal("collect maps etch top" a2k_prop(car(a2k_test_child_ctx->segments) "layer") "F.Cu")
  a2k_test_assert_equal("collect branch child via" length(a2k_test_child_ctx->vias) 1)

  a2k_test_inner_seg = makeTable("a2k_test_inner_seg" nil)
  a2k_test_inner_seg->startEnd = list(list(0 0) list(1000 0))
  a2k_test_inner_seg->width = 250
  a2k_test_inner_seg->layer = "ETCH/GND"
  a2k_test_inner_cline = makeTable("a2k_test_inner_cline" nil)
  a2k_test_inner_cline->segments = list(a2k_test_inner_seg)
  a2k_test_inner_branch = makeTable("a2k_test_inner_branch" nil)
  a2k_test_inner_branch->clines = list(a2k_test_inner_cline)
  a2k_test_inner_net = makeTable("a2k_test_inner_net" nil)
  a2k_test_inner_net->name = "GND"
  a2k_test_inner_net->branches = list(a2k_test_inner_branch)
  a2k_test_inner_design = makeTable("a2k_test_inner_design" nil)
  a2k_test_inner_design->a2kCopperLayers = list("TOP" "GND" "BOTTOM")
  a2k_test_inner_design->nets = list(a2k_test_inner_net)
  a2k_test_inner_ctx = a2k_collect_design(a2k_test_inner_design)
  a2k_test_assert_equal("collect declares inner copper layer" a2k_prop(cadr(a2k_test_inner_ctx->layers) "name") "In1.Cu")
  a2k_test_assert_equal("collect maps inner etch layer" a2k_prop(car(a2k_test_inner_ctx->segments) "layer") "In1.Cu")

  a2k_test_inner_pad = makeTable("a2k_test_inner_pad" nil)
  a2k_test_inner_pad->type = "REGULAR"
  a2k_test_inner_pad->layer = "ETCH/GND"
  a2k_test_inner_pad->bBox = list(list(-500 -500) list(500 500))
  a2k_test_inner_pin = makeTable("a2k_test_inner_pin" nil)
  a2k_test_inner_pin->name = "1"
  a2k_test_inner_pin->number = "1"
  a2k_test_inner_pin->relxy = list(0 0)
  a2k_test_inner_pin->xy = list(0 0)
  a2k_test_inner_pin->bBox = list(list(-500 -500) list(500 500))
  a2k_test_inner_pin->pads = list(a2k_test_inner_pad)
  a2k_test_inner_symbol = makeTable("a2k_test_inner_symbol" nil)
  a2k_test_inner_symbol->name = "SB1"
  a2k_test_inner_symbol->refdes = "SB1"
  a2k_test_inner_symbol->deviceType = "SHORT"
  a2k_test_inner_symbol->xy = list(0 0)
  a2k_test_inner_symbol->rotation = 0.0
  a2k_test_inner_symbol->mirror = nil
  a2k_test_inner_symbol->pins = list(a2k_test_inner_pin)
  a2k_test_inner_symbol_design = makeTable("a2k_test_inner_symbol_design" nil)
  a2k_test_inner_symbol_design->a2kCopperLayers = list("TOP" "GND" "BOTTOM")
  a2k_test_inner_symbol_design->symbols = list(a2k_test_inner_symbol)
  a2k_test_inner_symbol_ctx = a2k_collect_design(a2k_test_inner_symbol_design)
  a2k_test_inner_symbol_fp = car(a2k_test_inner_symbol_ctx->footprints)
  a2k_test_inner_symbol_pad = car(a2k_prop(a2k_test_inner_symbol_fp "pads"))
  a2k_test_assert_equal("collect maps inner footprint layer" a2k_prop(a2k_test_inner_symbol_fp "layer") "In1.Cu")
  a2k_test_assert_equal("collect maps inner pad layer" a2k_prop(a2k_test_inner_symbol_pad "layers") list("In1.Cu"))

  a2k_test_ctx->footprints = list(list(
    "name" "A2K:U1"
    "ref" "U1"
    "value" "TEST"
    "layer" "F.Cu"
    "x" 0.0
    "y" 0.0
    "rotation" 0.0
    "uuid" "33333333-3333-3333-3333-333333333333"
    "pads" list(
      list("name" "1" "type" "smd" "shape" "rect" "x" 0.0 "y" 0.0 "rotation" 90.0 "sx" 1.0 "sy" 1.0 "layers" list("F.Cu" "F.Paste" "F.Mask") "netId" 1 "netName" "GND" "uuid" "44444444-4444-4444-4444-444444444444")
    )
  ))
  a2k_test_board3 = a2k_render_pcb(a2k_test_ctx)
  a2k_test_assert_equal("footprint emitted" rexMatchp("footprint" a2k_test_board3) t)
  a2k_test_assert_equal("pad emitted" rexMatchp("pad \"1\" smd rect" a2k_test_board3) t)
  a2k_test_assert_equal("pad rotation emitted" rexMatchp("(at 0.000000 0.000000 90.000000)" a2k_test_board3) t)

  a2k_test_ctx->footprints = list(list(
    "name" "A2K:J1"
    "ref" "J1"
    "value" "CONN"
    "layer" "F.Cu"
    "x" 0.0
    "y" 0.0
    "rotation" 0.0
    "uuid" "77777777-7777-7777-7777-777777777777"
    "pads" list(
      list("name" "1" "type" "thru_hole" "shape" "oval" "x" 0.0 "y" 0.0 "rotation" 0.0 "sx" 2.0 "sy" 1.6 "drill" 1.2 "layers" list("*.Cu" "*.Mask") "netId" 1 "netName" "GND" "uuid" "88888888-8888-8888-8888-888888888888")
    )
  ))
  a2k_test_through_board = a2k_render_pcb(a2k_test_ctx)
  a2k_test_assert_equal("through pad emitted" rexMatchp("pad \"1\" thru_hole oval" a2k_test_through_board) t)
  a2k_test_assert_equal("through pad drill emitted" rexMatchp("(drill 1.200000)" a2k_test_through_board) t)
  a2k_test_assert_equal("through pad layers emitted" rexMatchp("\"\\*\\.Cu\" \"\\*\\.Mask\"" a2k_test_through_board) t)

  a2k_test_pin = makeTable("a2k_test_pin" nil)
  a2k_test_pin->name = "1"
  a2k_test_pin->xy = list(2000 0)
  a2k_test_pin->relxy = list(2000 3000)
  a2k_test_pin->rotation = 90.0
  a2k_test_pin->bBox = list(list(1500 2500) list(2500 3500))
  a2k_test_pin->net = a2k_test_net1
  a2k_test_symbol = makeTable("a2k_test_symbol" nil)
  a2k_test_symbol->name = "U1"
  a2k_test_symbol->refdes = "U1"
  a2k_test_symbol->deviceType = "TEST"
  a2k_test_symbol->xy = list(0 0)
  a2k_test_symbol->rotation = 0.0
  a2k_test_symbol->mirror = nil
  a2k_test_symbol->pins = list(a2k_test_pin)
  a2k_test_collect_design->symbols = list(a2k_test_symbol)
  a2k_test_fp_ctx = a2k_collect_design(a2k_test_collect_design)
  a2k_test_assert_equal("collect one footprint" length(a2k_test_fp_ctx->footprints) 1)
  a2k_test_assert_equal("source footprint count" a2k_test_fp_ctx->sourceCounts["footprints:total"] 1)
  a2k_test_assert_equal("collect one pad" length(a2k_prop(car(a2k_test_fp_ctx->footprints) "pads")) 1)
  a2k_test_assert_equal("source front copper pad layer count" a2k_test_fp_ctx->sourceCounts["pads:F.Cu"] 1)
  a2k_test_assert_equal("source front paste pad layer count" a2k_test_fp_ctx->sourceCounts["pads:F.Paste"] 1)
  a2k_test_assert_equal("source front mask pad layer count" a2k_test_fp_ctx->sourceCounts["pads:F.Mask"] 1)
  a2k_test_collected_pad = car(a2k_prop(car(a2k_test_fp_ctx->footprints) "pads"))
  a2k_test_assert_equal("collect pad local x" a2k_prop(a2k_test_collected_pad "x") 2.0)
  a2k_test_assert_equal("collect pad local y" a2k_prop(a2k_test_collected_pad "y") -3.0)
  a2k_test_assert_equal("collect pad rotation" a2k_prop(a2k_test_collected_pad "rotation") 90.0)
  a2k_test_assert_equal("collect pad size x" a2k_prop(a2k_test_collected_pad "sx") 1.0)
  a2k_test_assert_equal("collect pad size y" a2k_prop(a2k_test_collected_pad "sy") 1.0)

  a2k_test_regular_etch_pad = makeTable("a2k_test_regular_etch_pad" nil)
  a2k_test_regular_etch_pad->type = "REGULAR"
  a2k_test_regular_etch_pad->layer = "ETCH/TOP"
  a2k_test_regular_etch_pad->bBox = list(list(-600 -450) list(600 450))
  a2k_test_padstack_pin = makeTable("a2k_test_padstack_pin" nil)
  a2k_test_padstack_pin->name = "1"
  a2k_test_padstack_pin->number = "1"
  a2k_test_padstack_pin->relxy = list(0 0)
  a2k_test_padstack_pin->xy = list(0 0)
  a2k_test_padstack_pin->bBox = list(list(-700 -550) list(700 550))
  a2k_test_padstack_pin->pads = list(a2k_test_regular_etch_pad)
  a2k_test_padstack_symbol = makeTable("a2k_test_padstack_symbol" nil)
  a2k_test_padstack_symbol->name = "U2"
  a2k_test_padstack_symbol->refdes = "U2"
  a2k_test_padstack_symbol->deviceType = "TEST"
  a2k_test_padstack_symbol->xy = list(0 0)
  a2k_test_padstack_symbol->rotation = 0.0
  a2k_test_padstack_symbol->mirror = nil
  a2k_test_padstack_symbol->pins = list(a2k_test_padstack_pin)
  a2k_test_padstack_design = makeTable("a2k_test_padstack_design" nil)
  a2k_test_padstack_design->symbols = list(a2k_test_padstack_symbol)
  a2k_test_padstack_ctx = a2k_collect_design(a2k_test_padstack_design)
  a2k_test_padstack_collected_pad = car(a2k_prop(car(a2k_test_padstack_ctx->footprints) "pads"))
  a2k_test_assert_equal("collect padstack copper size x" a2k_prop(a2k_test_padstack_collected_pad "sx") 1.2)
  a2k_test_assert_equal("collect padstack copper size y" a2k_prop(a2k_test_padstack_collected_pad "sy") 0.9)

  a2k_test_circle_etch_pad = makeTable("a2k_test_circle_etch_pad" nil)
  a2k_test_circle_etch_pad->type = "REGULAR"
  a2k_test_circle_etch_pad->layer = "ETCH/TOP"
  a2k_test_circle_etch_pad->figureName = "CIRCLE"
  a2k_test_circle_etch_pad->bBox = list(list(-500 -500) list(500 500))
  a2k_test_circle_pin = makeTable("a2k_test_circle_pin" nil)
  a2k_test_circle_pin->name = "1"
  a2k_test_circle_pin->number = "1"
  a2k_test_circle_pin->relxy = list(0 0)
  a2k_test_circle_pin->xy = list(0 0)
  a2k_test_circle_pin->bBox = list(list(-500 -500) list(500 500))
  a2k_test_circle_pin->pads = list(a2k_test_circle_etch_pad)
  a2k_test_oblong_etch_pad = makeTable("a2k_test_oblong_etch_pad" nil)
  a2k_test_oblong_etch_pad->type = "REGULAR"
  a2k_test_oblong_etch_pad->layer = "ETCH/TOP"
  a2k_test_oblong_etch_pad->figureName = "OBLONG_X"
  a2k_test_oblong_etch_pad->bBox = list(list(-800 -400) list(800 400))
  a2k_test_oblong_pin = makeTable("a2k_test_oblong_pin" nil)
  a2k_test_oblong_pin->name = "2"
  a2k_test_oblong_pin->number = "2"
  a2k_test_oblong_pin->relxy = list(2000 0)
  a2k_test_oblong_pin->xy = list(2000 0)
  a2k_test_oblong_pin->bBox = list(list(1200 -400) list(2800 400))
  a2k_test_oblong_pin->pads = list(a2k_test_oblong_etch_pad)
  a2k_test_shape_symbol = makeTable("a2k_test_shape_symbol" nil)
  a2k_test_shape_symbol->name = "U4"
  a2k_test_shape_symbol->refdes = "U4"
  a2k_test_shape_symbol->deviceType = "TEST"
  a2k_test_shape_symbol->xy = list(0 0)
  a2k_test_shape_symbol->rotation = 0.0
  a2k_test_shape_symbol->mirror = nil
  a2k_test_shape_symbol->pins = list(a2k_test_circle_pin a2k_test_oblong_pin)
  a2k_test_shape_design = makeTable("a2k_test_shape_design" nil)
  a2k_test_shape_design->symbols = list(a2k_test_shape_symbol)
  a2k_test_shape_ctx = a2k_collect_design(a2k_test_shape_design)
  a2k_test_shape_pads = a2k_prop(car(a2k_test_shape_ctx->footprints) "pads")
  a2k_test_assert_equal("collect circle pad shape" a2k_prop(car(a2k_test_shape_pads) "shape") "circle")
  a2k_test_assert_equal("collect oblong pad shape" a2k_prop(cadr(a2k_test_shape_pads) "shape") "oval")

  a2k_test_bottom_etch_pad = makeTable("a2k_test_bottom_etch_pad" nil)
  a2k_test_bottom_etch_pad->type = "REGULAR"
  a2k_test_bottom_etch_pad->layer = "ETCH/BOTTOM"
  a2k_test_bottom_etch_pad->bBox = list(list(-600 -450) list(600 450))
  a2k_test_bottom_pin = makeTable("a2k_test_bottom_pin" nil)
  a2k_test_bottom_pin->name = "1"
  a2k_test_bottom_pin->number = "1"
  a2k_test_bottom_pin->relxy = list(0 0)
  a2k_test_bottom_pin->xy = list(0 0)
  a2k_test_bottom_pin->bBox = list(list(-700 -550) list(700 550))
  a2k_test_bottom_pin->pads = list(a2k_test_bottom_etch_pad)
  a2k_test_bottom_symbol = makeTable("a2k_test_bottom_symbol" nil)
  a2k_test_bottom_symbol->name = "U3"
  a2k_test_bottom_symbol->refdes = "U3"
  a2k_test_bottom_symbol->deviceType = "TEST"
  a2k_test_bottom_symbol->xy = list(0 0)
  a2k_test_bottom_symbol->rotation = 0.0
  a2k_test_bottom_symbol->mirror = nil
  a2k_test_bottom_symbol->pins = list(a2k_test_bottom_pin)
  a2k_test_bottom_design = makeTable("a2k_test_bottom_design" nil)
  a2k_test_bottom_design->symbols = list(a2k_test_bottom_symbol)
  a2k_test_bottom_ctx = a2k_collect_design(a2k_test_bottom_design)
  a2k_test_bottom_fp = car(a2k_test_bottom_ctx->footprints)
  a2k_test_bottom_collected_pad = car(a2k_prop(a2k_test_bottom_fp "pads"))
  a2k_test_assert_equal("collect bottom footprint layer" a2k_prop(a2k_test_bottom_fp "layer") "B.Cu")
  a2k_test_assert_equal("collect bottom pad layers" a2k_prop(a2k_test_bottom_collected_pad "layers") list("B.Cu" "B.Paste" "B.Mask"))
  a2k_test_assert_equal("source bottom paste pad layer count" a2k_test_bottom_ctx->sourceCounts["pads:B.Paste"] 1)
  a2k_test_assert_equal("source bottom mask pad layer count" a2k_test_bottom_ctx->sourceCounts["pads:B.Mask"] 1)

  a2k_test_thru_definition = makeTable("a2k_test_thru_definition" nil)
  a2k_test_thru_definition->isThrough = t
  a2k_test_thru_definition->type = "through"
  a2k_test_thru_definition->drillDiameter = 1200
  a2k_test_thru_pin = makeTable("a2k_test_thru_pin" nil)
  a2k_test_thru_pin->name = "THRU_PIN"
  a2k_test_thru_pin->number = "1"
  a2k_test_thru_pin->isThrough = t
  a2k_test_thru_pin->relxy = list(0 0)
  a2k_test_thru_pin->xy = list(0 0)
  a2k_test_thru_pin->bBox = list(list(-1000 -800) list(1000 800))
  a2k_test_thru_pin->rotation = 0.0
  a2k_test_thru_pin->definition = a2k_test_thru_definition
  a2k_test_thru_pin->net = a2k_test_net1
  a2k_test_thru_symbol = makeTable("a2k_test_thru_symbol" nil)
  a2k_test_thru_symbol->name = "J1"
  a2k_test_thru_symbol->refdes = "J1"
  a2k_test_thru_symbol->deviceType = "CONN"
  a2k_test_thru_symbol->xy = list(0 0)
  a2k_test_thru_symbol->rotation = 0.0
  a2k_test_thru_symbol->mirror = nil
  a2k_test_thru_symbol->pins = list(a2k_test_thru_pin)
  a2k_test_thru_design = makeTable("a2k_test_thru_design" nil)
  a2k_test_thru_design->nets = list(a2k_test_net1)
  a2k_test_thru_design->symbols = list(a2k_test_thru_symbol)
  a2k_test_thru_ctx = a2k_collect_design(a2k_test_thru_design)
  a2k_test_thru_pad = car(a2k_prop(car(a2k_test_thru_ctx->footprints) "pads"))
  a2k_test_assert_equal("collect through pad type" a2k_prop(a2k_test_thru_pad "type") "thru_hole")
  a2k_test_assert_equal("collect through pad shape" a2k_prop(a2k_test_thru_pad "shape") "oval")
  a2k_test_assert_equal("collect through pad drill" a2k_prop(a2k_test_thru_pad "drill") 1.2)
  a2k_test_assert_equal("collect through pad copper layers" a2k_prop(a2k_test_thru_pad "layers") list("*.Cu" "*.Mask"))
  a2k_test_assert_equal("source through copper pad layer count" a2k_test_thru_ctx->sourceCounts["pads:*.Cu"] 1)
  a2k_test_assert_equal("source through mask pad layer count" a2k_test_thru_ctx->sourceCounts["pads:*.Mask"] 1)

  a2k_test_numbered_pin1 = makeTable("a2k_test_numbered_pin1" nil)
  a2k_test_numbered_pin1->name = "RES_PIN"
  a2k_test_numbered_pin1->number = "1"
  a2k_test_numbered_pin1->relxy = list(1000 0)
  a2k_test_numbered_pin1->xy = list(1000 0)
  a2k_test_numbered_pin1->bBox = list(list(500 -500) list(1500 500))
  a2k_test_numbered_pin2 = makeTable("a2k_test_numbered_pin2" nil)
  a2k_test_numbered_pin2->name = "RES_PIN"
  a2k_test_numbered_pin2->number = "2"
  a2k_test_numbered_pin2->relxy = list(2000 0)
  a2k_test_numbered_pin2->xy = list(2000 0)
  a2k_test_numbered_pin2->bBox = list(list(1500 -500) list(2500 500))
  a2k_test_numbered_symbol = makeTable("a2k_test_numbered_symbol" nil)
  a2k_test_numbered_symbol->name = "R1"
  a2k_test_numbered_symbol->refdes = "R1"
  a2k_test_numbered_symbol->deviceType = "R"
  a2k_test_numbered_symbol->xy = list(0 0)
  a2k_test_numbered_symbol->rotation = 0.0
  a2k_test_numbered_symbol->mirror = nil
  a2k_test_numbered_symbol->pins = list(a2k_test_numbered_pin1 a2k_test_numbered_pin2)
  a2k_test_numbered_design = makeTable("a2k_test_numbered_design" nil)
  a2k_test_numbered_design->symbols = list(a2k_test_numbered_symbol)
  a2k_test_numbered_ctx = a2k_collect_design(a2k_test_numbered_design)
  a2k_test_numbered_pads = a2k_prop(car(a2k_test_numbered_ctx->footprints) "pads")
  a2k_test_assert_equal("collect pad number as name" a2k_prop(car(a2k_test_numbered_pads) "name") "1")
  a2k_test_assert_equal("collect unique pad uuid" a2k_prop(car(a2k_test_numbered_pads) "uuid") != a2k_prop(cadr(a2k_test_numbered_pads) "uuid") t)

  a2k_test_numbered_symbol2 = makeTable("a2k_test_numbered_symbol2" nil)
  a2k_test_numbered_symbol2->name = "R1"
  a2k_test_numbered_symbol2->refdes = "R2"
  a2k_test_numbered_symbol2->deviceType = "R"
  a2k_test_numbered_symbol2->xy = list(5000 0)
  a2k_test_numbered_symbol2->rotation = 0.0
  a2k_test_numbered_symbol2->mirror = nil
  a2k_test_numbered_symbol2->pins = list(a2k_test_numbered_pin1)
  a2k_test_ref_uuid_design = makeTable("a2k_test_ref_uuid_design" nil)
  a2k_test_ref_uuid_design->symbols = list(a2k_test_numbered_symbol a2k_test_numbered_symbol2)
  a2k_test_ref_uuid_ctx = a2k_collect_design(a2k_test_ref_uuid_design)
  a2k_test_ref_uuid_pad1 = car(a2k_prop(car(a2k_test_ref_uuid_ctx->footprints) "pads"))
  a2k_test_ref_uuid_pad2 = car(a2k_prop(cadr(a2k_test_ref_uuid_ctx->footprints) "pads"))
  a2k_test_assert_equal("collect pad uuid includes refdes" a2k_prop(a2k_test_ref_uuid_pad1 "uuid") != a2k_prop(a2k_test_ref_uuid_pad2 "uuid") t)

  a2k_test_ctx->graphics = list(
    list("type" "line" "layer" "Edge.Cuts" "x1" 0.0 "y1" 0.0 "x2" 10.0 "y2" 0.0 "width" 0.1 "uuid" "55555555-5555-5555-5555-555555555555")
    list("type" "poly" "layer" "F.Paste" "pts" list(list(0.0 0.0) list(1.0 0.0) list(1.0 -1.0)) "width" 0.1 "uuid" "55555555-5555-5555-5555-555555555556")
  )
  a2k_test_ctx->zones = list(list("layer" "F.Cu" "netId" 1 "netName" "GND" "pts" list(list(0.0 0.0) list(10.0 0.0) list(10.0 -10.0) list(0.0 -10.0)) "uuid" "66666666-6666-6666-6666-666666666666"))
  a2k_test_board4 = a2k_render_pcb(a2k_test_ctx)
  a2k_test_assert_equal("edge line emitted" rexMatchp("gr_line" a2k_test_board4) t)
  a2k_test_assert_equal("paste poly emitted" rexMatchp("gr_poly" a2k_test_board4) t)
  a2k_test_assert_equal("zone emitted" rexMatchp("zone" a2k_test_board4) t)

  a2k_test_edge_shape = makeTable("a2k_test_edge_shape" nil)
  a2k_test_edge_shape->layer = "BOARD GEOMETRY/OUTLINE"
  a2k_test_edge_seg = makeTable("a2k_test_edge_seg" nil)
  a2k_test_edge_seg->startEnd = list(list(0 0) list(10000 0))
  a2k_test_edge_shape->segments = list(a2k_test_edge_seg)
  a2k_test_copper_shape = makeTable("a2k_test_copper_shape" nil)
  a2k_test_copper_shape->net = a2k_test_net1
  a2k_test_copper_shape->layer = "F.Cu"
  a2k_test_copper_shape->points = list(list(0 0) list(10000 0) list(10000 10000) list(0 10000))
  a2k_test_shape_ctx = a2k_make_context()
  a2k_collect_nets(a2k_test_collect_design a2k_test_shape_ctx)
  a2k_collect_shape_list(list(a2k_test_edge_shape a2k_test_copper_shape) a2k_test_shape_ctx 1000.0)
  a2k_test_assert_equal("collect one edge graphic" length(a2k_test_shape_ctx->graphics) 1)
  a2k_test_assert_equal("collect one zone" length(a2k_test_shape_ctx->zones) 1)

  a2k_test_silk_shape = makeTable("a2k_test_silk_shape" nil)
  a2k_test_silk_shape->layer = "PACKAGE GEOMETRY/SILKSCREEN_TOP"
  a2k_test_silk_shape->segments = list(a2k_test_edge_seg)
  a2k_test_paste_shape = makeTable("a2k_test_paste_shape" nil)
  a2k_test_paste_shape->layer = "PACKAGE GEOMETRY/PASTEMASK_TOP"
  a2k_test_paste_shape->points = list(list(0 0) list(1000 0) list(1000 1000))
  a2k_test_non_copper_ctx = a2k_make_context()
  a2k_collect_shape_list(list(a2k_test_silk_shape a2k_test_paste_shape) a2k_test_non_copper_ctx 1000.0)
  a2k_test_assert_equal("collect non-copper graphics" length(a2k_test_non_copper_ctx->graphics) 2)
  a2k_test_assert_equal("collect silk graphic layer" a2k_prop(car(a2k_test_non_copper_ctx->graphics) "layer") "F.SilkS")
  a2k_test_assert_equal("collect paste graphic layer" a2k_prop(cadr(a2k_test_non_copper_ctx->graphics) "layer") "F.Paste")
  a2k_test_assert_equal("source silk graphic count" a2k_test_non_copper_ctx->sourceCounts["graphics:F.SilkS"] 1)
  a2k_test_assert_equal("source paste graphic count" a2k_test_non_copper_ctx->sourceCounts["graphics:F.Paste"] 1)
  a2k_test_assert_equal("source graphic total count" a2k_test_non_copper_ctx->sourceCounts["graphics:total"] 2)

  a2k_test_segment_zone_shape = makeTable("a2k_test_segment_zone_shape" nil)
  a2k_test_segment_zone_shape->net = a2k_test_net1
  a2k_test_segment_zone_shape->layer = "F.Cu"
  a2k_test_zone_seg1 = makeTable("a2k_test_zone_seg1" nil)
  a2k_test_zone_seg1->startEnd = list(list(0 0) list(10000 0))
  a2k_test_zone_seg2 = makeTable("a2k_test_zone_seg2" nil)
  a2k_test_zone_seg2->startEnd = list(list(10000 0) list(10000 10000))
  a2k_test_zone_seg3 = makeTable("a2k_test_zone_seg3" nil)
  a2k_test_zone_seg3->startEnd = list(list(10000 10000) list(0 10000))
  a2k_test_zone_seg4 = makeTable("a2k_test_zone_seg4" nil)
  a2k_test_zone_seg4->startEnd = list(list(0 10000) list(0 0))
  a2k_test_segment_zone_shape->segments = list(a2k_test_zone_seg1 a2k_test_zone_seg2 a2k_test_zone_seg3 a2k_test_zone_seg4)
  a2k_test_segment_zone_ctx = a2k_make_context()
  a2k_collect_nets(a2k_test_collect_design a2k_test_segment_zone_ctx)
  a2k_collect_shape_list(list(a2k_test_segment_zone_shape) a2k_test_segment_zone_ctx 1000.0)
  a2k_test_assert_equal("collect segment zone" length(a2k_test_segment_zone_ctx->zones) 1)

  a2k_test_poly = makeTable("a2k_test_poly" nil)
  a2k_test_poly->vertices = list(
    list(list(0 0) 0.0)
    list(list(10000 0) 0.0)
    list(list(10000 5000) 0.0)
    list(list(0 5000) 0.0)
  )
  a2k_test_poly_shape = makeTable("a2k_test_poly_shape" nil)
  a2k_test_poly_shape->net = a2k_test_net1
  a2k_test_poly_shape->layer = "F.Cu"
  a2k_test_poly_shape->points = list(list(5000 5000))
  a2k_test_poly_shape->a2kPolygons = list(a2k_test_poly)
  a2k_test_poly_ctx = a2k_make_context()
  a2k_collect_nets(a2k_test_collect_design a2k_test_poly_ctx)
  a2k_collect_shape_list(list(a2k_test_poly_shape) a2k_test_poly_ctx 1000.0)
  a2k_test_assert_equal("collect polygon zone" length(a2k_test_poly_ctx->zones) 1)
  a2k_test_poly_pts = a2k_prop(car(a2k_test_poly_ctx->zones) "pts")
  a2k_test_assert_equal("collect polygon zone point count" length(a2k_test_poly_pts) 4)
  a2k_test_assert_equal("collect polygon zone vertex x" car(cadr(a2k_test_poly_pts)) 10.0)
  a2k_test_assert_equal("collect polygon zone vertex y" cadr(caddr(a2k_test_poly_pts)) -5.0)

  a2k_test_package_shape = makeTable("a2k_test_package_shape" nil)
  a2k_test_package_shape->layer = "PACKAGE GEOMETRY/PLACE_BOUND_TOP"
  a2k_test_package_shape->segments = list(a2k_test_edge_seg)
  a2k_test_package_ctx = a2k_make_context()
  a2k_collect_shape_list(list(a2k_test_package_shape) a2k_test_package_ctx 1000.0)
  a2k_test_assert_equal("skip package geometry shape" length(a2k_test_package_ctx->graphics) 0)

  unless(fboundp('a2k_render_report)
    load("skill/allegro2kicad_report.il")
  )
  a2k_test_ctx->sourceCounts = makeTable("a2k_test_source_counts" 0)
  a2k_test_ctx->sourceCounts["tracks:total"] = 1
  a2k_test_ctx->sourceCounts["vias:total"] = 1
  a2k_test_ctx->sourceCounts["pads:total"] = 1
  a2k_test_ctx->sourceCounts["pads:F.Cu"] = 1
  a2k_test_ctx->sourceCounts["pads:F.Paste"] = 1
  a2k_test_ctx->sourceCounts["pads:F.Mask"] = 1
  a2k_test_ctx->sourceCounts["zones:total"] = 1
  a2k_test_ctx->sourceCounts["nets:named"] = 2
  a2k_test_ctx->sourceCounts["footprints:total"] = 1
  a2k_test_ctx->sourceCounts["layers:exported"] = 16
  a2k_test_ctx->sourceCounts["graphics:total"] = 2
  a2k_test_ctx->sourceCounts["graphics:F.SilkS"] = 1
  a2k_test_ctx->sourceCounts["graphics:F.Paste"] = 1
  a2k_test_ctx->warnings = list("sample warning")
  a2k_report_text = a2k_render_report(a2k_test_ctx)
  a2k_test_assert_equal("report source counts" rexMatchp("Source Counts" a2k_report_text) t)
  a2k_test_assert_equal("report output counts" rexMatchp("Output Counts" a2k_report_text) t)
  a2k_test_assert_equal("report segments" rexMatchp("Segments:" a2k_report_text) t)
  a2k_test_assert_equal("report vias" rexMatchp("Vias:" a2k_report_text) t)
  a2k_test_assert_equal("report pads" rexMatchp("Pads:" a2k_report_text) t)
  a2k_test_assert_equal("report copper pours" rexMatchp("Copper Pours:" a2k_report_text) t)
  a2k_test_assert_equal("report machine named nets" rexMatchp("A2K_SOURCE_COUNT nets:named 2" a2k_report_text) t)
  a2k_test_assert_equal("report machine silk graphics" rexMatchp("A2K_SOURCE_COUNT graphics:F\\.SilkS 1" a2k_report_text) t)
  a2k_test_assert_equal("report machine segment signature" rexMatchp("A2K_SOURCE_SIGNATURE segments" a2k_report_text) t)
  a2k_test_assert_equal("report machine pad signature" rexMatchp("A2K_SOURCE_SIGNATURE pads" a2k_report_text) t)
  a2k_test_assert_equal("report warning" rexMatchp("sample warning" a2k_report_text) t)

  printf("A2K SKILL unit tests completed\n")
)

a2k_test_result = errset(a2k_run_unit_tests() t)
if(a2k_test_result then exit(0) else exit(1))
