"""Compare two synthetic labeling exports and identify items needing review."""
from collections import Counter
import argparse
import json
from pathlib import Path


def read_labels(path):
    labels = {}
    with path.open(encoding="utf-8-sig") as source:
        for number, line in enumerate(source, start=1):
            if not line.strip():
                continue
            location = f"{path.name}:{number}"
            try:
                row = json.loads(line)
            except json.JSONDecodeError as error:
                raise ValueError(f"{location}: invalid JSON") from error
            if not isinstance(row, dict):
                raise ValueError(f"{location}: expected an object")
            item = row.get("item_id")
            label = row.get("label")
            if not all(isinstance(value, str) and value.strip() for value in (item, label)):
                raise ValueError(f"{location}: item_id and label must be nonempty strings")
            item, label = item.strip(), label.strip()
            if item in labels:
                raise ValueError(f"{location}: duplicate item_id {item!r}")
            labels[item] = label
    return labels


def compare(left, right):
    paired = sorted(left.keys() & right.keys())
    count = len(paired)
    pairs = Counter((left[item], right[item]) for item in paired)
    left_counts = Counter(left[item] for item in paired)
    right_counts = Counter(right[item] for item in paired)
    agreements = sum(amount for (a, b), amount in pairs.items() if a == b)
    expected_numerator = sum(
        amount * right_counts[label] for label, amount in left_counts.items()
    )
    denominator = count * count - expected_numerator
    return {
        "paired_items": count,
        "agreements": agreements,
        "raw_agreement": agreements / count if count else None,
        "cohens_kappa": (
            (agreements * count - expected_numerator) / denominator if denominator else None
        ),
        "label_pairs": [
            {"left": a, "right": b, "count": amount}
            for (a, b), amount in sorted(pairs.items())
        ],
        "disagreements": [
            {"item_id": item, "left": left[item], "right": right[item]}
            for item in paired if left[item] != right[item]
        ],
        "only_in_left": sorted(left.keys() - right.keys()),
        "only_in_right": sorted(right.keys() - left.keys()),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("left", type=Path)
    parser.add_argument("right", type=Path)
    args = parser.parse_args()
    try:
        report = compare(read_labels(args.left), read_labels(args.right))
    except (OSError, UnicodeError, ValueError) as error:
        parser.exit(2, f"agreement: {error}\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
