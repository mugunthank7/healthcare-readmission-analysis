"""30-day readmission model. This file is also the body of ML.TRAIN_READMISSION."""

import json
import uuid

import pandas as pd
from sklearn.compose import make_column_transformer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import average_precision_score, roc_auc_score
from sklearn.model_selection import GroupShuffleSplit
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler

TARGET = "is_readmitted_30d"
CATEGORICAL = [
    "age_band", "race", "gender", "admission_type", "discharge_group",
    "primary_diagnosis_group", "a1c_result", "max_glu_serum", "insulin", "metformin",
]
NUMERIC = [
    "medication_changed", "on_diabetes_medication", "length_of_stay_days",
    "num_lab_procedures", "num_procedures", "num_medications", "number_outpatient",
    "number_emergency", "number_inpatient", "number_diagnoses",
]


def split_by_patient(frame):
    """Keep all encounters of a patient on one side, so no patient is in both train and test."""
    frame = frame.sort_values("encounter_id").reset_index(drop=True)
    splitter = GroupShuffleSplit(n_splits=1, test_size=0.2, random_state=42)
    train, test = next(splitter.split(frame, groups=frame["patient_id"]))
    return frame.iloc[train], frame.iloc[test]


def build_model():
    return make_pipeline(
        make_column_transformer(
            (OneHotEncoder(handle_unknown="ignore"), CATEGORICAL),
            (StandardScaler(), NUMERIC),
        ),
        LogisticRegression(max_iter=1000),
    )


def train_and_evaluate(frame):
    frame = frame.rename(columns=str.lower)
    frame[NUMERIC] = frame[NUMERIC].astype(float)
    frame[TARGET] = frame[TARGET].astype(int)
    train, test = split_by_patient(frame)
    model = build_model().fit(train[CATEGORICAL + NUMERIC], train[TARGET])
    risk = pd.Series(model.predict_proba(test[CATEGORICAL + NUMERIC])[:, 1], index=test.index)
    top = test.loc[risk.nlargest(len(test) // 10).index, TARGET]
    metrics = {
        "roc_auc": round(float(roc_auc_score(test[TARGET], risk)), 4),
        "average_precision": round(float(average_precision_score(test[TARGET], risk)), 4),
        "test_readmission_rate": round(float(test[TARGET].mean()), 4),
        "top_10pct_readmission_rate": round(float(top.mean()), 4),
        "train_encounters": len(train),
        "test_encounters": len(test),
    }
    return model, metrics


def run(session):
    _, metrics = train_and_evaluate(session.table("ML.V_FEATURES").to_pandas())
    session.sql(
        "INSERT INTO ML.MODEL_RUNS SELECT ?, CURRENT_TIMESTAMP(), PARSE_JSON(?)",
        params=[str(uuid.uuid4()), json.dumps(metrics)],
    ).collect()
    return metrics
