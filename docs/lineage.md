# Lineage

| Target | Built from | By | Rule |
|---|---|---|---|
| Parquet batches | `diabetic_data.csv` | `pipeline convert` | 10 files, all values kept as text |
| `BRONZE.ENCOUNTERS_RAW` | Parquet in ADLS | `ENCOUNTERS_PIPE` | Append-only |
| `SILVER.ENCOUNTERS` | `BRONZE.ENCOUNTERS_STREAM` | `LOAD_SILVER` | Latest row per `encounter_id`; updated only if its values changed |
| `GOLD.DIM_PATIENT` | `SILVER.ENCOUNTERS` | `LOAD_DIM_PATIENT` | Race and gender from the latest encounter |
| `GOLD.DIM_DIAGNOSIS` | `SILVER.ENCOUNTERS` | `LOAD_DIM_DIAGNOSIS` | Every code in `diag_1` to `diag_3`, plus its group |
| `GOLD.FACT_ENCOUNTER` | `SILVER.ENCOUNTERS_STREAM` | `LOAD_FACT` | One row per encounter |
| `GOLD.DQ_RESULTS` | All layers | `RUN_CHECKS` | Ten rows per run |
| `GOLD.V_KPI`, `GOLD.V_ENCOUNTER_REPORT` | Gold tables | Views | For Power BI |
| `ML.V_FEATURES` | Silver and gold | View | Eligible encounters only |
| `ML.MODEL_RUNS` | `ML.V_FEATURES` | `ML.TRAIN_READMISSION` | One row of metrics per training run |

Task order: `LOAD_SILVER`, then both dimensions, then `LOAD_FACT`, then `RUN_CHECKS`.

## Column rules in silver

| Silver column | Source | Rule |
|---|---|---|
| `patient_id` | `patient_nbr` | Number |
| `race` | `race` | `?` becomes `Unknown` |
| `gender` | `gender` | Anything but Female or Male becomes `Unknown` |
| `age_band` | `age` | `[70-80)` becomes `70-80` |
| `weight_band` | `weight` | `?` becomes null. 97% are missing, so it is not used further |
| `payer_code`, `medical_specialty` | same | `?` becomes null |
| `diag_1` to `diag_3` | same | `?` becomes `UNKNOWN` |
| `max_glu_serum`, `a1c_result` | `max_glu_serum`, `A1Cresult` | `None` becomes `Not tested` |
| `is_eligible` | `discharge_disposition_id` | False for death (11, 19, 20, 21) and hospice (13, 14) |
| `is_readmitted_30d` | `readmitted` | True for `<30` |

`DIM_DIAGNOSIS` has 916 rows: 915 ICD-9 codes and `UNKNOWN`.
