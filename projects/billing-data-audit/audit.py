"""Validate synthetic utility bills and reconcile accepted rows with SQLite."""
import argparse
import csv
from datetime import date
import json
from pathlib import Path
import re
import sqlite3

COLUMNS = ("bill_id", "service_area", "bill_date", "amount_kes")
SUMMARY_SQL = """
SELECT service_area, COUNT(*) AS bills, SUM(amount_cents) AS total_cents
FROM bills
GROUP BY service_area
ORDER BY service_area
"""


def parse_row(fields):
    if len(fields) != len(COLUMNS):
        raise ValueError("wrong column count")
    bill_id, area, day, amount = (field.strip() for field in fields)
    if not bill_id or not area:
        raise ValueError("missing bill ID or service area")
    if not re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", day):
        raise ValueError("bill date must be YYYY-MM-DD")
    try:
        date.fromisoformat(day)
    except ValueError as error:
        raise ValueError("invalid calendar date") from error
    if not re.fullmatch(r"[0-9]{1,10}(?:\.[0-9]{1,2})?", amount):
        raise ValueError("amount must be a nonnegative decimal with up to two places")
    shillings, _, fraction = amount.partition(".")
    cents = int(shillings) * 100 + int(fraction.ljust(2, "0"))
    return bill_id.upper(), area.casefold(), day, cents


def audit(source):
    reader = csv.reader(source, strict=True)
    if tuple(next(reader, [])) != COLUMNS:
        raise ValueError("expected CSV header: " + ",".join(COLUMNS))
    rejected = []
    accepted = 0
    seen = 0
    db = sqlite3.connect(":memory:")
    try:
        with db:
            db.execute("CREATE TABLE bills (bill_id TEXT PRIMARY KEY, "
                       "service_area TEXT NOT NULL, bill_date TEXT NOT NULL, "
                       "amount_cents INTEGER NOT NULL)")
            for row_number, fields in enumerate(reader, start=2):
                seen += 1
                try:
                    record = parse_row(fields)
                except ValueError as error:
                    rejected.append({"row": row_number, "reason": str(error)})
                    continue
                inserted = db.execute(
                    "INSERT INTO bills VALUES (?, ?, ?, ?) ON CONFLICT(bill_id) DO NOTHING",
                    record,
                )
                if inserted.rowcount == 0:
                    rejected.append({"row": row_number, "reason": "duplicate bill ID"})
                    continue
                accepted += 1
            summary = [
                {"service_area": area, "bills": count, "total_cents": total}
                for area, count, total in db.execute(SUMMARY_SQL)
            ]
    finally:
        db.close()
    return {
        "input_rows": seen,
        "accepted_rows": accepted,
        "rejected_rows": len(rejected),
        "total_cents": sum(area["total_cents"] for area in summary),
        "by_service_area": summary,
        "rejections": rejected,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv_file", type=Path)
    args = parser.parse_args()
    try:
        with args.csv_file.open(encoding="utf-8-sig", newline="") as source:
            report = audit(source)
    except (OSError, UnicodeError, csv.Error, ValueError, sqlite3.Error) as error:
        parser.exit(2, f"audit: {error}\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
