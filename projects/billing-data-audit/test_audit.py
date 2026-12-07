from io import StringIO
from pathlib import Path
import unittest

from audit import audit, parse_row


class BillingAuditTests(unittest.TestCase):
    def test_sample_reconciles_without_double_counting(self):
        with Path(__file__).with_name("sample.csv").open() as source:
            result = audit(source)
        self.assertEqual(result["input_rows"], 6)
        self.assertEqual(result["accepted_rows"], 3)
        self.assertEqual(result["rejected_rows"], 3)
        self.assertEqual(result["total_cents"], 215_000)
        self.assertEqual(result["by_service_area"], [
            {"service_area": "north", "bills": 2, "total_cents": 129_975},
            {"service_area": "south", "bills": 1, "total_cents": 85_025},
        ])

    def test_invalid_first_occurrence_does_not_reserve_id(self):
        source = StringIO(
            "bill_id,service_area,bill_date,amount_kes\n"
            "x,north,2026-02-29,12.00\n"
            "X,north,2024-02-29,0.10\n"
        )
        result = audit(source)
        self.assertEqual(result["accepted_rows"], 1)
        self.assertEqual(result["total_cents"], 10)

    def test_non_decimal_amount_and_ambiguous_date_are_rejected(self):
        for day, amount in [("04/05/2026", "1.00"), ("2026-04-05", "1e3"),
                            ("2026-04-05", "1.005"), ("2026-04-05", "NaN")]:
            with self.subTest(day=day, amount=amount), self.assertRaises(ValueError):
                parse_row(["a", "north", day, amount])

    def test_bad_header_is_not_treated_as_an_empty_report(self):
        with self.assertRaisesRegex(ValueError, "expected CSV header"):
            audit(StringIO("id,date,amount\n"))
