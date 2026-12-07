# Billing Data Audit

A Python and SQLite utility for checking and reconciling a utility billing export. It uses entirely synthetic data.

## Try it

From this directory, with Python 3.11 or later:

```sh
python audit.py sample.csv
python -m unittest -v
```

The sample accepts **3 of 6** rows and reconciles **KES 2,150.00**. The rejected rows include a duplicate ID, an impossible calendar date, and a negative amount.

## Data rules

- The input columns are `bill_id,service_area,bill_date,amount_kes`. Dates use ISO format.
- IDs are trimmed and uppercased. The first valid row with a given ID is kept. Service areas are trimmed and case-folded before grouping.
- Amounts are stored as integer cents and grouped using SQL. A decimal like `850.25` becomes `85025`.
- The JSON report includes aggregate totals and the reasons for rejected logical CSV rows. Bad headers or unreadable CSV produce an error and a nonzero exit code.
