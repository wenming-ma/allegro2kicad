import json
import re
import sys
from dataclasses import dataclass
from pathlib import Path


SOURCE_COUNT_RE = re.compile(r"^A2K_SOURCE_COUNT\s+(\S+)\s+(-?\d+)\s*$")
SOURCE_SIGNATURE_RE = re.compile(r"^A2K_SOURCE_SIGNATURE\s+(\S+)\s+(\d+:\d+:\d+)\s*$")

EXACT_TOTAL_MAP = {
    "nets:named": "named_nets",
    "footprints:total": "footprints",
    "vias:total": "vias",
    "pads:total": "pads",
    "zones:total": "zones",
    "layers:exported": "layers_total",
    "graphics:total": "graphics",
}


@dataclass(frozen=True)
class CountMismatch:
    source_key: str
    expected: int | str
    actual: int | str
    output_key: str


@dataclass(frozen=True)
class ComparisonResult:
    mismatches: list[CountMismatch]

    @property
    def failed_keys(self) -> list[str]:
        return [mismatch.source_key for mismatch in self.mismatches]

    @property
    def ok(self) -> bool:
        return not self.mismatches


def parse_source_counts(report_text: str, include_signatures: bool = False):
    counts = {}
    signatures = {}
    for line in report_text.splitlines():
        match = SOURCE_COUNT_RE.match(line)
        if match:
            counts[match.group(1)] = int(match.group(2))
            continue
        match = SOURCE_SIGNATURE_RE.match(line)
        if match:
            signatures[match.group(1)] = match.group(2)
    if include_signatures:
        return counts, signatures
    return counts


def _total(kicad_counts: dict, key: str) -> int:
    return int(kicad_counts.get("totals", {}).get(key, 0))


def _graphics_layer_count(kicad_counts: dict, layer: str) -> int:
    return int(kicad_counts.get("graphics_by_layer", {}).get(layer, 0))


def _pad_layer_count(kicad_counts: dict, layer: str) -> int:
    return int(kicad_counts.get("pads_by_layer", {}).get(layer, 0))


def compare_counts(
    source_counts: dict[str, int],
    kicad_counts: dict,
    source_signatures: dict[str, str] | None = None,
) -> ComparisonResult:
    mismatches = []
    source_signatures = source_signatures or {}

    for source_key, output_key in EXACT_TOTAL_MAP.items():
        if source_key not in source_counts:
            continue
        expected = int(source_counts[source_key])
        actual = _total(kicad_counts, output_key)
        if actual != expected:
            mismatches.append(CountMismatch(source_key, expected, actual, f"totals.{output_key}"))

    for source_key, expected in sorted(source_counts.items()):
        if not source_key.startswith("graphics:") or source_key == "graphics:total":
            continue
        layer = source_key[len("graphics:") :]
        actual = _graphics_layer_count(kicad_counts, layer)
        if actual != int(expected):
            mismatches.append(CountMismatch(source_key, int(expected), actual, f"graphics_by_layer.{layer}"))

    for source_key, expected in sorted(source_counts.items()):
        if not source_key.startswith("pads:") or source_key == "pads:total":
            continue
        layer = source_key[len("pads:") :]
        actual = _pad_layer_count(kicad_counts, layer)
        if actual != int(expected):
            mismatches.append(CountMismatch(source_key, int(expected), actual, f"pads_by_layer.{layer}"))

    kicad_signatures = kicad_counts.get("signatures", {})
    for category, expected in sorted(source_signatures.items()):
        actual = kicad_signatures.get(category, "")
        if actual != expected:
            mismatches.append(CountMismatch(f"signature:{category}", expected, actual, f"signatures.{category}"))

    return ComparisonResult(mismatches)


def _result_to_dict(result: ComparisonResult) -> dict:
    return {
        "ok": result.ok,
        "mismatches": [
            {
                "source_key": mismatch.source_key,
                "expected": mismatch.expected,
                "actual": mismatch.actual,
                "output_key": mismatch.output_key,
            }
            for mismatch in result.mismatches
        ],
    }


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print("usage: compare_export_counts.py <export-report.txt> <kicad-counts.json>", file=sys.stderr)
        return 2

    report_text = Path(argv[1]).read_text(encoding="utf-8")
    kicad_counts = json.loads(Path(argv[2]).read_text(encoding="utf-8"))
    source_counts, source_signatures = parse_source_counts(report_text, include_signatures=True)
    result = compare_counts(source_counts, kicad_counts, source_signatures)
    print(json.dumps(_result_to_dict(result), indent=2, sort_keys=True))
    return 0 if result.ok else 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
