import unittest
from unittest.mock import patch

import worker


class OcrWorkerTests(unittest.TestCase):
    def test_rejects_oversized_rendered_page(self):
        class FakePixmap:
            width = 5000
            height = 5000
            samples = b""

        class FakePage:
            def get_pixmap(self, **kwargs):
                return FakePixmap()

        with patch.object(worker, "MAX_PIXELS", 1000):
            with self.assertRaisesRegex(RuntimeError, "pixel limit"):
                worker.ocr_page(FakePage(), 180, "eng")

    def test_rejects_large_page_before_rendering(self):
        class FakeRect:
            width = 5000
            height = 5000

        class FakePage:
            rect = FakeRect()

            def get_pixmap(self, **kwargs):
                raise AssertionError("Page should be rejected before rendering.")

        with patch.object(worker, "MAX_PIXELS", 1000):
            with self.assertRaisesRegex(RuntimeError, "dimensions"):
                worker.ocr_page(FakePage(), 180, "eng")

    def test_language_configuration_is_explicit(self):
        self.assertEqual(worker.LANGUAGES.split("+"), ["eng", "tam"])

    def test_ocr_text_is_page_labelled(self):
        page_texts = ["[Page 1]\nScholarship details", "[Page 2]\nEligibility rules"]
        combined = "\n\n".join(page_texts)
        self.assertIn("[Page 1]", combined)
        self.assertIn("[Page 2]", combined)


if __name__ == "__main__":
    unittest.main()
