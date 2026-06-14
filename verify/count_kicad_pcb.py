import json
import re
import sys
from collections import Counter
from pathlib import Path


LAYER_RE = re.compile(r'\(layer\s+"([^"]+)"\)')
BOARD_LAYER_RE = re.compile(r'\(\s*\d+\s+"([^"]+)"')
NET_DECL_RE = re.compile(r'^\(net\s+(\d+)\s+"((?:[^"\\]|\\.)*)"\)$')
QUOTED_RE = re.compile(r'"((?:[^"\\]|\\.)*)"')
NUMBER = r"[-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?"
GRAPHIC_FORMS = ("gr_line", "gr_poly", "gr_rect", "gr_circle", "gr_arc", "gr_text")
SIGNATURE_CATEGORIES = (
    "layers",
    "nets",
    "footprints",
    "pads",
    "segments",
    "vias",
    "zones",
    "graphics",
)
SIGNATURE_MOD_1 = 1000003
SIGNATURE_MOD_2 = 1000033


def _forms(text, name):
    token = f"({name}"
    start = 0

    while True:
        index = text.find(token, start)
        if index < 0:
            return

        symbol_end = index + len(token)
        if symbol_end < len(text) and text[symbol_end] not in " \t\r\n)":
            start = index + 1
            continue

        depth = 0
        end = index
        in_string = False
        escaped = False

        while end < len(text):
            char = text[end]
            if in_string:
                if escaped:
                    escaped = False
                elif char == "\\":
                    escaped = True
                elif char == '"':
                    in_string = False
            elif char == '"':
                in_string = True
            elif char == "(":
                depth += 1
            elif char == ")":
                depth -= 1
                if depth == 0:
                    yield text[index : end + 1]
                    start = end + 1
                    break
            end += 1
        else:
            raise ValueError(f"unterminated {name} form at byte {index}")


def _first_layer(form):
    match = LAYER_RE.search(form)
    return match.group(1) if match else ""


def _quoted_strings(form):
    return [match.group(1).replace('\\"', '"') for match in QUOTED_RE.finditer(form)]


def _num_text(value):
    if value in (None, ""):
        return ""
    return f"{float(value):.6f}"


def _match(pattern, form):
    return re.search(pattern, form, re.DOTALL)


def _point(form, symbol):
    match = _match(rf"\({symbol}\s+({NUMBER})\s+({NUMBER})(?:\s+({NUMBER}))?\)", form)
    if not match:
        return ("", "", "")
    return (_num_text(match.group(1)), _num_text(match.group(2)), _num_text(match.group(3) or 0.0))


def _scalar(form, symbol):
    match = _match(rf"\({symbol}\s+({NUMBER})\)", form)
    return _num_text(match.group(1)) if match else ""


def _net_ref(form):
    match = _match(rf"\(net\s+(\d+)(?:\s+\"((?:[^\"\\]|\\.)*)\")?\)", form)
    if not match:
        return ("0", "")
    return (match.group(1), (match.group(2) or "").replace('\\"', '"'))


def _xy_points(form):
    return [
        f"{_num_text(match.group(1))},{_num_text(match.group(2))}"
        for match in re.finditer(rf"\(xy\s+({NUMBER})\s+({NUMBER})\)", form)
    ]


def _signature_text_hash(seed, modulus, multiplier):
    text = str(seed)
    value = len(text) % modulus
    for index, char in enumerate(text, start=1):
        value = ((value * multiplier) + ord(char) + index) % modulus
    return value


def _signature(entries):
    count = 0
    hash1 = 0
    hash2 = 0
    for entry in entries:
        count += 1
        hash1 = ((hash1 * 17) + _signature_text_hash(entry, SIGNATURE_MOD_1, 17) + count) % SIGNATURE_MOD_1
        hash2 = (
            (hash2 * 19) + _signature_text_hash(f"{entry}:sig2", SIGNATURE_MOD_2, 37) + (count * 23)
        ) % SIGNATURE_MOD_2
    return f"{count}:{hash1}:{hash2}"


def _net_declarations(net_forms):
    declarations = set()
    for form in net_forms:
        match = NET_DECL_RE.match(form.strip())
        if match:
            declarations.add((int(match.group(1)), match.group(2).replace('\\"', '"')))
    return declarations


def _named_net_count(net_declarations):
    return sum(1 for _net_id, name in net_declarations if name != "")


def _board_layers(text):
    layer_forms = list(_forms(text, "layers"))
    if not layer_forms:
        return []
    return BOARD_LAYER_RE.findall(layer_forms[0])


def _board_layer_entries(text):
    layer_forms = list(_forms(text, "layers"))
    if not layer_forms:
        return []
    entries = []
    for match in re.finditer(r'\(\s*(\d+)\s+"([^"]+)"\s+([^\s\)]+)', layer_forms[0]):
        entries.append(f"layer|{match.group(1)}|{match.group(2)}|{match.group(3)}")
    return entries


def _layer_list(form):
    layer_forms = list(_forms(form, "layers"))
    if not layer_forms:
        return []
    return _quoted_strings(layer_forms[0])


def _net_entries(net_forms):
    entries = []
    seen = set()
    for form in net_forms:
        match = NET_DECL_RE.match(form.strip())
        if match:
            entry = f"net|{match.group(1)}|{match.group(2).replace('\\"', '"')}"
            if entry not in seen:
                entries.append(entry)
                seen.add(entry)
    return entries


def _segment_entries(segments):
    entries = []
    for form in segments:
        x1, y1, _unused = _point(form, "start")
        x2, y2, _unused = _point(form, "end")
        net_id, _net_name = _net_ref(form)
        entries.append(
            "|".join(
                [
                    "segment",
                    _first_layer(form),
                    net_id,
                    x1,
                    y1,
                    x2,
                    y2,
                    _scalar(form, "width"),
                ]
            )
        )
    return entries


def _via_entries(vias):
    entries = []
    for form in vias:
        x, y, _rotation = _point(form, "at")
        layers = _layer_list(form)
        net_id, _net_name = _net_ref(form)
        entries.append(
            "|".join(
                [
                    "via",
                    net_id,
                    x,
                    y,
                    _scalar(form, "size"),
                    _scalar(form, "drill"),
                    ",".join(layers),
                ]
            )
        )
    return entries


def _property_value(form, name):
    match = _match(rf'\(property\s+"{re.escape(name)}"\s+"((?:[^"\\]|\\.)*)"', form)
    return match.group(1).replace('\\"', '"') if match else ""


def _footprint_at(form):
    layer_match = _match(r'\(footprint\s+"(?:[^"\\]|\\.)*"\s+\(layer\s+"[^"]+"\)\s+\(at\s+', form)
    if not layer_match:
        return _point(form, "at")
    at_start = layer_match.end() - len("(at ")
    at_form = form[at_start : form.find(")", at_start) + 1]
    return _point(at_form, "at")


def _footprint_entries(footprints):
    entries = []
    for form in footprints:
        quoted = _quoted_strings(form)
        name = quoted[0] if quoted else ""
        x, y, rotation = _footprint_at(form)
        entries.append(
            "|".join(
                [
                    "footprint",
                    name,
                    _property_value(form, "Reference"),
                    _property_value(form, "Value"),
                    _first_layer(form),
                    x,
                    y,
                    rotation,
                ]
            )
        )
    return entries


def _pad_entries(footprints):
    entries = []
    for footprint in footprints:
        fp_name = (_quoted_strings(footprint) or [""])[0]
        fp_ref = _property_value(footprint, "Reference")
        for form in _forms(footprint, "pad"):
            quoted = _quoted_strings(form)
            name = quoted[0] if quoted else ""
            head = _match(r'^\(pad\s+"(?:[^"\\]|\\.)*"\s+([^\s\)]+)\s+([^\s\)]+)', form.strip())
            pad_type = head.group(1) if head else ""
            shape = head.group(2) if head else ""
            x, y, rotation = _point(form, "at")
            size_match = _match(rf"\(size\s+({NUMBER})\s+({NUMBER})\)", form)
            sx = _num_text(size_match.group(1)) if size_match else ""
            sy = _num_text(size_match.group(2)) if size_match else ""
            net_id, net_name = _net_ref(form)
            entries.append(
                "|".join(
                    [
                        "pad",
                        fp_name,
                        fp_ref,
                        name,
                        pad_type,
                        shape,
                        x,
                        y,
                        rotation,
                        sx,
                        sy,
                        _scalar(form, "drill"),
                        ",".join(_layer_list(form)),
                        net_id,
                        net_name,
                    ]
                )
            )
    return entries


def _graphic_entries(graphics):
    entries = []
    for form in graphics:
        if form.startswith("(gr_line"):
            x1, y1, _unused = _point(form, "start")
            x2, y2, _unused = _point(form, "end")
            entries.append("|".join(["graphic_line", _first_layer(form), x1, y1, x2, y2, _scalar(form, "width")]))
        elif form.startswith("(gr_poly"):
            entries.append(
                "|".join(["graphic_poly", _first_layer(form), _scalar(form, "width"), ";".join(_xy_points(form))])
            )
        else:
            entries.append(re.sub(r"\s+", " ", form.strip()))
    return entries


def _zone_entries(zones):
    entries = []
    for form in zones:
        net_id, _unused = _net_ref(form)
        name_match = _match(r'\(net_name\s+"((?:[^"\\]|\\.)*)"\)', form)
        net_name = name_match.group(1).replace('\\"', '"') if name_match else ""
        polygon_forms = list(_forms(form, "polygon"))
        points = _xy_points(polygon_forms[0]) if polygon_forms else []
        entries.append("|".join(["zone", _first_layer(form), net_id, net_name, ";".join(points)]))
    return entries


def _signatures(text, net_forms, segments, vias, pads, zones, footprints, graphics):
    return {
        "layers": _signature(_board_layer_entries(text)),
        "nets": _signature(_net_entries(net_forms)),
        "footprints": _signature(_footprint_entries(footprints)),
        "pads": _signature(_pad_entries(footprints)),
        "segments": _signature(_segment_entries(segments)),
        "vias": _signature(_via_entries(vias)),
        "zones": _signature(_zone_entries(zones)),
        "graphics": _signature(_graphic_entries(graphics)),
    }


def count_file(path):
    text = Path(path).read_text(encoding="utf-8")
    segments = list(_forms(text, "segment"))
    vias = list(_forms(text, "via"))
    pads = list(_forms(text, "pad"))
    zones = list(_forms(text, "zone"))
    footprints = list(_forms(text, "footprint"))
    net_forms = list(_forms(text, "net"))
    net_declarations = _net_declarations(net_forms)
    layers = _board_layers(text)
    graphics = []
    for name in GRAPHIC_FORMS:
        graphics.extend(_forms(text, name))

    segment_layers = Counter()
    zone_layers = Counter()
    pad_layers = Counter()
    graphic_layers = Counter()

    for form in segments:
        segment_layers[_first_layer(form)] += 1

    for form in zones:
        zone_layers[_first_layer(form)] += 1

    for form in pads:
        for layer in _layer_list(form):
            pad_layers[layer] += 1

    for form in graphics:
        graphic_layers[_first_layer(form)] += 1

    return {
        "path": str(path),
        "totals": {
            "segments": len(segments),
            "vias": len(vias),
            "pads": len(pads),
            "zones": len(zones),
            "footprints": len(footprints),
            "nets_total": len(net_declarations),
            "named_nets": _named_net_count(net_declarations),
            "layers_total": len(layers),
            "graphics": len(graphics),
        },
        "segments_by_layer": dict(sorted(segment_layers.items())),
        "zones_by_layer": dict(sorted(zone_layers.items())),
        "pads_by_layer": dict(sorted(pad_layers.items())),
        "graphics_by_layer": dict(sorted(graphic_layers.items())),
        "signatures": _signatures(text, net_forms, segments, vias, pads, zones, footprints, graphics),
    }


def main(argv):
    if len(argv) != 2:
        print("usage: count_kicad_pcb.py <board.kicad_pcb>", file=sys.stderr)
        return 2

    print(json.dumps(count_file(argv[1]), indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
