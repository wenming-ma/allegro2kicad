import sys
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
VERIFY_DIR = ROOT / "verify"
sys.path.insert(0, str(VERIFY_DIR))

from compare_export_counts import compare_counts, parse_source_counts


class CompareExportCountsTests(unittest.TestCase):
    def test_compare_fails_on_named_net_mismatch(self):
        result = compare_counts(
            {"nets:named": 2},
            {"totals": {"named_nets": 1}, "graphics_by_layer": {}},
        )
        self.assertEqual(result.failed_keys, ["nets:named"])

    def test_compare_allows_segment_count_differences(self):
        result = compare_counts(
            {"tracks:total": 1},
            {"totals": {"segments": 3}, "graphics_by_layer": {}},
        )
        self.assertEqual(result.failed_keys, [])

    def test_compare_fails_on_graphics_layer_mismatch(self):
        result = compare_counts(
            {"graphics:total": 1, "graphics:F.SilkS": 1},
            {"totals": {"graphics": 1}, "graphics_by_layer": {"F.SilkS": 0}},
        )
        self.assertEqual(result.failed_keys, ["graphics:F.SilkS"])

    def test_compare_fails_on_pad_layer_mismatch(self):
        result = compare_counts(
            {"pads:total": 2, "pads:F.Paste": 2},
            {"totals": {"pads": 2}, "pads_by_layer": {"F.Paste": 1}},
        )
        self.assertEqual(result.failed_keys, ["pads:F.Paste"])

    def test_parse_source_counts_from_report(self):
        counts = parse_source_counts(
            "\n".join(
                [
                    "A2K_SOURCE_COUNT nets:named 2",
                    "A2K_SOURCE_COUNT footprints:total 5",
                    "A2K_SOURCE_COUNT graphics:F.SilkS 1",
                ]
            )
        )
        self.assertEqual(counts["nets:named"], 2)
        self.assertEqual(counts["footprints:total"], 5)
        self.assertEqual(counts["graphics:F.SilkS"], 1)

    def test_compare_fails_on_content_signature_mismatch(self):
        result = compare_counts(
            {},
            {"totals": {}, "signatures": {"segments": "1:111:222"}},
            {"segments": "1:999:222"},
        )
        self.assertEqual(result.failed_keys, ["signature:segments"])

    def test_parse_source_signatures_from_report(self):
        counts, signatures = parse_source_counts(
            "\n".join(
                [
                    "A2K_SOURCE_COUNT pads:total 2",
                    "A2K_SOURCE_SIGNATURE pads 2:111:222",
                    "A2K_SOURCE_SIGNATURE footprints 1:333:444",
                ]
            ),
            include_signatures=True,
        )
        self.assertEqual(counts["pads:total"], 2)
        self.assertEqual(signatures["pads"], "2:111:222")
        self.assertEqual(signatures["footprints"], "1:333:444")


if __name__ == "__main__":
    unittest.main()
