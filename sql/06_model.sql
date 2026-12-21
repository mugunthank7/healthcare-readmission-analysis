CREATE TABLE IF NOT EXISTS ML.MODEL_RUNS (
    run_id VARCHAR,
    trained_at TIMESTAMP_LTZ,
    metrics VARIANT
);

CREATE OR REPLACE PROCEDURE ML.TRAIN_READMISSION()
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
ARTIFACT_REPOSITORY = snowflake.snowpark.pypi_shared_repository
PACKAGES = ('snowflake-snowpark-python', 'pandas<3', 'pyarrow', 'scikit-learn==${SKLEARN_VERSION}')
HANDLER = 'run'
AS
$$
{{model/readmission.py}}
$$;
