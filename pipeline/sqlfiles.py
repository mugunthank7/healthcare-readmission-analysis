"""Render SQL files.

``${NAME}`` is replaced by a setting. ``{{transforms/x.sql}}`` is replaced by that file, so the
Snowflake tasks and the local tests run exactly the same transformation SQL.
"""

import re
from io import StringIO

from snowflake.connector.util_text import split_statements

from pipeline.config import ROOT, SQL_DIR


def _include(match: re.Match) -> str:
    base = ROOT if match[1].endswith(".py") else SQL_DIR
    return (base / match[1]).read_text().strip().rstrip(";")


def render(name: str, variables: dict[str, str] | None = None) -> str:
    text = re.sub(r"\{\{([\w/.]+)\}\}", _include, (SQL_DIR / name).read_text())

    def value(match: re.Match) -> str:
        setting = (variables or {})[match[1]]
        if not re.fullmatch(r"[\w.@+-]+", setting):
            raise ValueError(f"Unsafe characters in {match[1]}")
        return setting

    return re.sub(r"\$\{(\w+)\}", value, text)


def statements(name: str, variables: dict[str, str] | None = None) -> list[str]:
    parts = split_statements(StringIO(render(name, variables)), remove_comments=False)
    kept = []
    for sql, _ in parts:
        body = "\n".join(line for line in sql.splitlines() if not line.strip().startswith("--"))
        if body.strip(" \n;"):
            kept.append(sql.strip().rstrip(";"))
    return kept
