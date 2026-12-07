# Annotation QA

A local QA utility for comparing two passes over a set of items with one categorical label per item. The demo uses fictional support ticket IDs and fabricated labels.

## Try it

From this directory, with Python 3.11 or later:

```sh
python agreement.py labels-a.jsonl labels-b.jsonl
python -m unittest -v
```

The example reports **60% raw agreement** across 5 shared items, flags 2 items for review, and reports 1 unmatched item on each side. Cohen’s kappa is **0.375** for this fixture. Agreement here measures consistency between the two label sets without establishing which label is correct.

## Input and output

Each JSON Lines record contains an `item_id` and a `label`, both strings. IDs are unique within a file. The tool validates inputs and pairs records by ID independently of row order. It reports a label-pair count, disagreements, and unmatched IDs separately. Kappa is `null` when no pairs exist or when chance agreement is 100%.
