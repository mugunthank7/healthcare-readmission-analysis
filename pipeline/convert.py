"""Split the source CSV into Parquet batches.

Every value stays text, exactly as in the source. Types and missing-value rules belong to silver.
"""

from pathlib import Path

import pandas as pd


def read_source(csv_path: Path) -> pd.DataFrame:
    # keep_default_na=False: the text "None" means "not tested" here, not a missing value.
    frame = pd.read_csv(csv_path, dtype=str, keep_default_na=False)
    frame.columns = [name.lower().replace("-", "_") for name in frame.columns]
    return frame


def write_batches(frame: pd.DataFrame, out_dir: Path, count: int) -> list[Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    paths = []
    for number in range(count):
        start = len(frame) * number // count
        stop = len(frame) * (number + 1) // count
        path = out_dir / f"encounters_{number + 1:02d}.parquet"
        frame.iloc[start:stop].to_parquet(path, index=False)
        paths.append(path)
    return paths
