# Accru AI evals

Specs fake the AI, so they can't tell whether it understands a sentence. Evals can: they send
test sentences to the real Accru AI and check which entries the user ends up with.

## Run

```sh
bin/rails evals:run                                # Claude, every case 3 times
bin/rails evals:run PROVIDER=gemini RUNS=1         # another provider, once
bin/rails evals:run CASE=delete-run                # one case
```

Each run makes real, paid AI calls, so evals aren't part of `bin/ci`. They need the provider's API
key in the Rails credentials and the built-in trackers (`bin/rails db:seed`). Every case runs as a
new made-up user inside a transaction that is rolled back, so nothing stays in the database.
Details, including each transcript, go to `tmp/evals/`.

## Cases

Cases are in [`evals/cases.yml`](../evals/cases.yml), which goes through ERB so dates stay relative
to today.

| Key | Meaning |
| --- | --- |
| `say` | The sentence sent to Accru AI |
| `before` | Entries that exist already |
| `after` | Every entry that should exist afterwards, including untouched ones |
| `asked` | `true` when it should ask a question |
| `ignore` | Fields that may hold anything, such as an expense's `item` |

A run passes when the entries match `after` exactly and it asked only if it should. An extra field,
note or entry fails it. API errors are counted separately, not as wrong answers.

This repo is public: write made-up sentences, never real entries.

## Reading the result

- Compare groups, not only the total: a prompt change can help one group and hurt another.
- An unsteady case passes on some runs and fails on others, often because the prompt is unclear.
- When a case fails, first check that its expected answer is right.

## Not covered yet

Answers to follow-up questions, and estimated protein and calories.

## Scores

23 December 2026, 12 cases, 3 runs each:

| Model | Passed | Cost | Average time |
| --- | --- | --- | --- |
| `claude-haiku-5-5` | 36 of 36 | $0.039 | 2.9s |
| `gemini-3.5-flash-lite` | 34 of 36 | $0.075 | 1.7s |

Gemini's two failures were both `read-and-lunch`: it added details the user never gave (the format
"Book", and "lunch" as a note).

## What the evals have fixed

**A question that couldn't be answered.** For "Did 2 hours of deep work and bought new shoes",
Gemini logged the deep work, then often asked for the price in its reply without calling
`ask_user`. The conversation closed, so the user's answer would have started a new one.

| `shoes-no-amount` on Gemini | Passed |
| --- | --- |
| Before | 3 of 10 |
| Stricter rule in the instructions (dropped) | 3 of 10 |
| Reminder in what `log_entry` returns (kept) | 10 of 10 |

Every failure came right after `log_entry` returned, so the reminder works best there: it's the last
thing the model reads before it decides what to do.
