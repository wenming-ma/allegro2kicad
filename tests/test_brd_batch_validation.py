import json
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "verify" / "run_brd_batch_validation.ps1"


class BrdBatchValidationTests(unittest.TestCase):
    def test_list_only_discovers_manual_source_board(self):
        with tempfile.TemporaryDirectory() as tmp:
            source_board = Path(tmp) / "sample.brd"
            source_board.write_text("fixture", encoding="utf-8")
            output_root = Path(tmp) / "out"
            completed = subprocess.run(
                [
                    "powershell",
                    "-NoProfile",
                    "-ExecutionPolicy",
                    "Bypass",
                    "-File",
                    str(SCRIPT),
                    "-SourcePath",
                    str(source_board),
                    "-ListOnly",
                    "-OutputRoot",
                    str(output_root),
                ],
                cwd=str(ROOT),
                text=True,
                capture_output=True,
                check=True,
            )
            self.assertIn("discovered", completed.stdout)
            summary = json.loads((output_root / "summary.json").read_text(encoding="utf-8"))
            manifest = json.loads((output_root / "manifest.json").read_text(encoding="utf-8"))
            self.assertEqual(summary["discovered"], 1)
            self.assertEqual(summary["attempted"], 0)
            self.assertEqual(summary["scope"], "All")
            self.assertEqual(summary["discovered"], len(manifest["boards"]))
            self.assertIn("sourceOpenFailed", summary)
            self.assertIn("compareFailed", summary)
            self.assertEqual(manifest["boards"][0]["sourcePath"], str(source_board))

    def test_default_export_timeout_is_generous_for_large_boards(self):
        source = SCRIPT.read_text(encoding="utf-8")
        match = re.search(r"\[int\]\$ExportTimeoutSeconds\s*=\s*(\d+)", source)
        self.assertIsNotNone(match)
        self.assertGreaterEqual(int(match.group(1)), 14400)

    def test_batch_exports_enable_skill_stage_diagnostics(self):
        source = SCRIPT.read_text(encoding="utf-8")
        self.assertIn("a2k_debug_progress_path", source)
        self.assertIn("a2k_export_debug.stage", source)

    def test_batch_runs_count_and_signature_compare_before_parser(self):
        source = SCRIPT.read_text(encoding="utf-8")
        self.assertLess(source.index("$countRun ="), source.index("$validationRun ="))
        self.assertLess(source.index("$compareRun ="), source.index("$validationRun ="))

    def test_batch_skips_parser_when_not_required(self):
        source = SCRIPT.read_text(encoding="utf-8")
        parser_block = re.search(
            r"if \(\$RequireParser\) \{\s+\$validationArgs = .*?\$result\.parserPassed = \$true\s+\}",
            source,
            re.DOTALL,
        )
        self.assertIsNotNone(parser_block)

    def test_dbdoctor_failure_does_not_skip_direct_open_attempt(self):
        source = SCRIPT.read_text(encoding="utf-8")
        dbdoctor_failure = source.index("DB Doctor failed with exit code")
        allegro_launch = source.index("& $AllegroExe -expert")
        self.assertLess(dbdoctor_failure, allegro_launch)
        between = source[dbdoctor_failure:allegro_launch]
        self.assertNotIn("return [pscustomobject]$result", between)


if __name__ == "__main__":
    unittest.main()
