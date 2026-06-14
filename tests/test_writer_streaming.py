import re
from pathlib import Path
import unittest


REPO_ROOT = Path(__file__).resolve().parents[1]
WRITER = REPO_ROOT / "skill" / "allegro2kicad_writer.il"


def procedure_body(source: str, name: str) -> str:
    match = re.search(rf"procedure\({re.escape(name)}\b", source)
    if not match:
      raise AssertionError(f"{name} procedure not found")
    start = match.start()
    next_match = re.search(r"\nprocedure\(", source[match.end():])
    end = len(source) if next_match is None else match.end() + next_match.start()
    return source[start:end]


class WriterStreamingTest(unittest.TestCase):
    def test_project_writer_streams_pcb_instead_of_rendering_one_large_string(self):
        source = WRITER.read_text(encoding="utf-8")

        self.assertIn("procedure(a2k_write_pcb_file", source)

        body = procedure_body(source, "a2k_write_project_files")
        compact_body = re.sub(r"\s+", " ", body)
        self.assertIn("a2k_write_pcb_file(paths->pcbPath ctx)", compact_body)
        self.assertNotIn("a2k_write_text_file(paths->pcbPath a2k_render_pcb(ctx))", compact_body)

    def test_streaming_point_writer_splits_large_point_lists_across_lines(self):
        source = WRITER.read_text(encoding="utf-8")

        body = procedure_body(source, "a2k_write_pts")
        self.assertIn('fprintf(port "\\n      (xy %.6f %.6f)"', body)

    def test_streaming_writer_flushes_output_port_between_large_sections(self):
        source = WRITER.read_text(encoding="utf-8")

        self.assertIn("procedure(a2k_drain_output", source)
        body = procedure_body(source, "a2k_write_pcb_file")
        self.assertGreaterEqual(body.count("a2k_drain_output(port)"), 6)

    def test_streaming_writer_can_record_debug_stage_markers(self):
        source = WRITER.read_text(encoding="utf-8")

        self.assertIn("procedure(a2k_write_debug_stage", source)
        body = procedure_body(source, "a2k_write_pcb_file")
        self.assertIn('a2k_write_debug_stage("zones:start")', body)


if __name__ == "__main__":
    unittest.main()
