# STUMP Analytics

This Dart package extracts the analytics layer from STUMP, my offline-first Android finance tracker. It contains code for daily spending and income, category breakdowns, month recaps, calendar markers, and a least-squares estimate based on recent monthly totals.

The analytics functions accept transaction records directly. This sample uses fabricated transaction fixtures and runs separately from the app's Android, SQLite, and SMS integration.

## Run the tests

With Dart 3.12.2 or later in the Dart 3 series, run these commands from this directory.

```sh
dart pub get
dart test
```
