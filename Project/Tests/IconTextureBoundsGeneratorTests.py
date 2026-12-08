"""Focused tests for measuring source alpha bounds without resizing artwork."""

import importlib.util
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from PIL import Image


source = Path(__file__).resolve().parents[1] / "DevDocs" / "GenerateIconTextureBounds.py"
spec = importlib.util.spec_from_file_location("icon_bounds_generator", source)
assert spec is not None and spec.loader is not None
generator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(generator)


class IconTextureBoundsGeneratorTests(unittest.TestCase):
    def test_transparent_padding_and_non_square_dimensions(self):
        with TemporaryDirectory() as directory:
            path = Path(directory) / "padded.dds"
            image = Image.new("RGBA", (128, 64))
            image.paste((255, 255, 255, 255), (32, 8, 96, 56))
            image.putpixel((31, 7), (255, 255, 255, 1))
            image.save(path)
            self.assertEqual(generator.measure_bounds(path), (15.5, 7, 48, 56))

    def test_fully_transparent_and_non_dds_sources_are_rejected(self):
        with TemporaryDirectory() as directory:
            image = Image.new("RGBA", (32, 32))
            transparent = Path(directory) / "transparent.dds"
            image.save(transparent)
            with self.assertRaisesRegex(ValueError, "no visible pixels"):
                generator.measure_bounds(transparent)
            wrong_format = Path(directory) / "preview.png"
            image.save(wrong_format)
            with self.assertRaisesRegex(ValueError, "Expected an ESO DDS"):
                generator.measure_bounds(wrong_format)

    def test_missing_required_sources_fail_without_a_partial_output(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            output = root / "bounds.lua"
            with self.assertRaisesRegex(FileNotFoundError, "Missing required DDS textures"):
                generator.generate(root, output)
            self.assertFalse(output.exists())


if __name__ == "__main__":
    unittest.main()
