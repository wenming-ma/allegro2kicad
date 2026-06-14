from pathlib import Path
import unittest


REPO_ROOT = Path(__file__).resolve().parents[1]
LOADER = REPO_ROOT / "skill" / "allegro2kicad.il"


class SkillLoaderTests(unittest.TestCase):
    def test_loader_refreshes_plugin_dependencies_for_batch_runs(self):
        source = LOADER.read_text(encoding="utf-8")

        self.assertIn('a2k_require_loaded("allegro2kicad_writer.il")', source)
        absolute_candidate = 'strcat("skill/" file)'
        relative_candidate = 'strcat("allegro2kicad/" file)'
        self.assertLess(source.index(absolute_candidate), source.index(relative_candidate))
        self.assertNotIn("unless(fboundp('a2k_render_pcb)", source)

    def test_loader_registers_allegro_menu_entry_when_ui_is_available(self):
        source = LOADER.read_text(encoding="utf-8")

        self.assertIn("procedure(a2k_register_menu_entry()", source)
        self.assertIn("axlUIMenuRegister", source)
        self.assertIn('popup "Allegro2KiCad"', source)
        self.assertIn('"Export to KiCad" "allegro2kicad_export"', source)
        self.assertLess(
            source.index('axlCmdRegister("allegro2kicad_export"'),
            source.rindex("a2k_register_menu_entry()"),
        )


if __name__ == "__main__":
    unittest.main()
