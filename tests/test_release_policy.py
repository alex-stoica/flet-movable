import unittest

from tools.check_release import release_notes, validate_release


class ReleasePolicyTests(unittest.TestCase):
    def test_patch_tag_can_skip_notes(self):
        import tempfile
        from pathlib import Path
        from unittest.mock import patch
        from tools import check_release
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            dart = root / "flet_movable/src/flutter/flet_movable/pubspec.yaml"
            dart.parent.mkdir(parents=True)
            dart.write_text("version: 0.3.1")
            for name in (check_release.PACKAGE, "pyproject.toml"):
                (root / name).write_text('[project]\nversion = "0.3.1"')
            (root / "CHANGELOG.md").write_text("")
            notes = root / "notes"
            with patch.object(check_release, "ROOT", root), patch("sys.argv", [
                "check_release", "--tag", "v0.3.1", "--notes-output", str(notes)
            ]), patch("subprocess.check_output", side_effect=[
                "v0.3.1\nv0.2.0\nv0.3.0\n", '[project]\nversion = "0.3.0"', ""
            ]) as git:
                check_release.main()
                self.assertIn("v0.3.0:", git.call_args_list[1].args[0][2])
            self.assertIn("0.3.1", notes.read_text())

    def test_minor_requires_notes(self):
        with self.assertRaises(ValueError):
            validate_release("0.2.0", "0.1.0", "")

    def test_major_requires_notes(self):
        with self.assertRaises(ValueError):
            validate_release("1.0.0", "0.9.9", "")

    def test_patch_can_skip_notes(self):
        validate_release("0.1.1", "0.1.0", "")

    def test_minor_requires_updated_content(self):
        notes = "## 0.2.0\nAdded drag cancellation and configurable outlines."
        with self.assertRaises(ValueError):
            validate_release("0.2.0", "0.1.0", notes, notes)
        validate_release("0.2.0", "0.1.0", notes)

    def test_empty_section_does_not_count_next_release(self):
        notes = (
            "## 0.2.0\n\n## 0.1.0\nAdded drag cancellation and configurable outlines."
        )
        self.assertEqual(release_notes(notes, "0.2.0"), "")
        with self.assertRaises(ValueError):
            validate_release("0.2.0", "0.1.0", notes)

    def test_downgrade_rejected(self):
        with self.assertRaises(ValueError):
            validate_release("0.1.0", "0.2.0", "")

    def test_initial_release_requires_notes(self):
        with self.assertRaises(ValueError):
            validate_release("0.1.0", None, "")

    def test_unchanged_version_allowed(self):
        validate_release("0.1.0", "0.1.0", "")
