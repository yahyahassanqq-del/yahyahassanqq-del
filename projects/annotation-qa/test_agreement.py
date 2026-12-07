from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from agreement import compare, read_labels


class AnnotationQATests(unittest.TestCase):
    def test_sample_flags_disagreements_and_missing_items(self):
        folder = Path(__file__).parent
        result = compare(read_labels(folder / "labels-a.jsonl"),
                         read_labels(folder / "labels-b.jsonl"))
        self.assertEqual(result["paired_items"], 5)
        self.assertAlmostEqual(result["raw_agreement"], 0.6)
        self.assertAlmostEqual(result["cohens_kappa"], 0.375)
        self.assertEqual([r["item_id"] for r in result["disagreements"]],
                         ["ticket-03", "ticket-05"])
        self.assertEqual(result["only_in_left"], ["ticket-06"])
        self.assertEqual(result["only_in_right"], ["ticket-07"])

    def test_empty_overlap_and_constant_labels(self):
        empty = compare({"one": "x"}, {"two": "x"})
        self.assertIsNone(empty["raw_agreement"])
        self.assertIsNone(empty["cohens_kappa"])
        single = compare({"one": "x"}, {"one": "x"})
        self.assertEqual(single["raw_agreement"], 1)
        self.assertIsNone(single["cohens_kappa"])

    def test_perfect_and_inverse_agreement(self):
        left = {"one": "x", "two": "y"}
        self.assertEqual(compare(left, left)["cohens_kappa"], 1)
        self.assertEqual(compare(left, {"one": "y", "two": "x"})["cohens_kappa"], -1)

    def test_duplicate_items_cannot_silently_replace_labels(self):
        with TemporaryDirectory() as directory:
            path = Path(directory) / "duplicate.jsonl"
            path.write_text(
                '{"item_id":"one","label":"billing"}\n'
                '{"item_id":" one ","label":"other"}\n',
                encoding="utf-8",
            )
            with self.assertRaisesRegex(ValueError, r"duplicate\.jsonl:2: duplicate"):
                read_labels(path)
