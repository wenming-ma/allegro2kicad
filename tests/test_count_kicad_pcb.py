import json
import subprocess
import sys
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
COUNTER = ROOT / "verify" / "count_kicad_pcb.py"
FIXTURE = ROOT / "tests" / "fixtures" / "minimal_counts.kicad_pcb"


class CountKiCadPcbTests(unittest.TestCase):
    def run_counter(self):
        completed = subprocess.run(
            [sys.executable, str(COUNTER), str(FIXTURE)],
            cwd=str(ROOT),
            text=True,
            capture_output=True,
            check=True,
        )
        return json.loads(completed.stdout)

    def test_counts_segments_vias_pads_and_zones(self):
        data = self.run_counter()
        self.assertEqual(data["totals"]["segments"], 2)
        self.assertEqual(data["totals"]["vias"], 1)
        self.assertEqual(data["totals"]["pads"], 3)
        self.assertEqual(data["totals"]["zones"], 1)
        self.assertEqual(data["segments_by_layer"]["F.Cu"], 1)
        self.assertEqual(data["segments_by_layer"]["B.Cu"], 1)
        self.assertEqual(data["zones_by_layer"]["F.Cu"], 1)

    def test_counts_extended_board_metadata_and_graphics(self):
        data = self.run_counter()
        self.assertEqual(data["totals"]["footprints"], 1)
        self.assertEqual(data["totals"]["nets_total"], 3)
        self.assertEqual(data["totals"]["named_nets"], 2)
        self.assertEqual(data["totals"]["layers_total"], 9)
        self.assertEqual(data["totals"]["graphics"], 3)
        self.assertEqual(
            data["graphics_by_layer"],
            {
                "B.Mask": 1,
                "F.Paste": 1,
                "F.SilkS": 1,
            },
        )
        self.assertEqual(data["pads_by_layer"]["F.Cu"], 2)
        self.assertEqual(data["pads_by_layer"]["F.Mask"], 2)
        self.assertEqual(data["pads_by_layer"]["F.Paste"], 2)

    def test_content_signatures_include_geometry_layers_and_nets(self):
        data = self.run_counter()
        signatures = data["signatures"]

        self.assertEqual(
            set(signatures),
            {
                "layers",
                "nets",
                "footprints",
                "pads",
                "segments",
                "vias",
                "zones",
                "graphics",
            },
        )
        for signature in signatures.values():
            self.assertRegex(signature, r"^\d+:\d+:\d+$")

        self.assertEqual(signatures["segments"], "2:957627:950389")
        self.assertEqual(signatures["vias"], "1:445575:136300")
        self.assertEqual(signatures["zones"], "1:541744:900797")
        self.assertEqual(signatures["graphics"], "3:45988:636834")


if __name__ == "__main__":
    unittest.main()
