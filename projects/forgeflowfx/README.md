# ForgeFlowFX

ForgeFlowFX is an offline research project for evaluating foreign-exchange strategies on historical tick data. The experiment design separates development windows from a final holdout and uses earlier events for warm-up.

## Engineering focus

- Replay: bound each research window and stream quote data into the replay pipeline.
- Comparison: use the same development windows and hypothetical transaction costs for each strategy.
- Evidence: record replay decisions in SQLite and verify journal checkpoints.

The project compares momentum and trend strategies with seeded-random and always-flat baselines. Measures include net results after hypothetical execution costs, maximum drawdown, trade frequency, and break-even costs. Broker orders are disabled in the research workflow. This page is a project summary.
