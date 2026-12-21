# Healthcare Readmission Warehouse

An automated pipeline that loads 101,766 hospital encounters of diabetic patients into Snowflake,
checks them, and models which patients return within 30 days.

> **Status:** the SQL, data checks and model pass their tests locally on the full dataset. The
> Azure and Snowflake deployment has **not been run yet**.

```mermaid
flowchart LR
    CSV --> Parquet --> ADLS[Azure ADLS Gen2]
    ADLS -- Event Grid --> Q[Storage queue] --> Pipe[Snowpipe]
    Pipe --> Bronze -- Stream + Task --> Silver -- Stream + Tasks --> Gold
    Gold --> Checks[10 data checks]
    Gold --> BI[Power BI]
    Gold --> Model[Snowpark model]
```

## How it works

| Layer | What it holds |
|---|---|
| Bronze | Source rows as text, append-only, with file name, row number and load time |
| Silver | One typed, cleaned row per encounter |
| Gold | `FACT_ENCOUNTER`, `DIM_PATIENT`, `DIM_DIAGNOSIS` and reporting views |

- Loading the same data twice does not change silver or gold, even under a new file name.
- The task graph only uses a warehouse when new rows have arrived.
- Ten data checks run after every load, and any failure fails the task.
- Terraform creates the Azure resources. Storage account keys are turned off.

## 30-day readmission rate

The rate is **11.39%**: 11,314 of 99,343 eligible encounters. It leaves out 2,423 encounters that
ended in death or hospice, because those patients cannot be readmitted. Over all encounters it is
11.16%.

## Model

Logistic regression, split by patient so nobody appears in both training and test data. In a local
run on the full dataset the test ROC-AUC was **0.653**. The 10% of encounters with the highest
predicted risk had a 23.8% readmission rate, against 11.2% for the whole test set.

This is a portfolio project on historical, de-identified data. It is not for clinical use.

## Run the tests

```bash
python3.11 -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
pytest
```

The tests run the same SQL files as the Snowflake tasks, on [fakesnow](https://github.com/tekumara/fakesnow),
a local emulator. It has no Snowpipe, streams or tasks, so the tests imitate those parts.

## More

- [docs/SETUP.md](docs/SETUP.md): deploy it to Azure and Snowflake
- [docs/lineage.md](docs/lineage.md): where each table and column comes from
- [docs/statistical-analysis.md](docs/statistical-analysis.md): the original R analysis

Data: Strack et al. (2014), *Impact of HbA1c Measurement on Hospital Readmission Rates*, from the
UCI Machine Learning Repository.
