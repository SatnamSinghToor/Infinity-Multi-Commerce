#!/usr/bin/env python3
"""Turn a pg_dump data block into CSV — no database, no Docker, no server.

`pg_restore --data-only` prints each table as a `COPY ... FROM stdin;` block of
tab separated rows. This script reads that text and writes one CSV per table,
which is exactly what tools/pg_to_firestore.py eats.

On Windows with PostgreSQL client tools installed:

    pg_restore --data-only -t products  db.backup > products.copy.txt
    pg_restore --data-only -t categories db.backup > categories.copy.txt
    ...

    python tools/copy_to_csv.py --src copy_dump --out data/csv

or point it at a single file:

    python tools/copy_to_csv.py products.copy.txt --out data/csv

The dump is only read; nothing is restored or deleted.
"""

from __future__ import annotations

import argparse
import csv
import re
import sys
from pathlib import Path

COPY_HEADER = re.compile(
    r"^COPY\s+(?:\w+\.)?(?P<table>\w+)\s*\((?P<columns>[^)]*)\)\s+FROM\s+stdin;$"
)
END_OF_DATA = "\\."


def unescape(value: str) -> str | None:
    """COPY text format -> the original string. `\\N` is NULL."""
    if value == "\\N":
        return None
    out = []
    index = 0
    while index < len(value):
        char = value[index]
        if char != "\\" or index + 1 >= len(value):
            out.append(char)
            index += 1
            continue
        nxt = value[index + 1]
        out.append({"t": "\t", "n": "\n", "r": "\r", "\\": "\\"}.get(nxt, nxt))
        index += 2
    return "".join(out)


def parse(text: str) -> dict[str, tuple[list[str], list[list[str | None]]]]:
    tables: dict[str, tuple[list[str], list[list[str | None]]]] = {}
    lines = text.splitlines()
    index = 0
    while index < len(lines):
        match = COPY_HEADER.match(lines[index].strip())
        if not match:
            index += 1
            continue
        table = match.group("table")
        columns = [c.strip().strip('"') for c in match.group("columns").split(",")]
        rows: list[list[str | None]] = []
        index += 1
        while index < len(lines) and lines[index] != END_OF_DATA:
            rows.append([unescape(field) for field in lines[index].split("\t")])
            index += 1
        tables[table] = (columns, rows)
        index += 1
    return tables


def write_csv(path: Path, columns: list[str], rows: list[list[str | None]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle)
        writer.writerow(columns)
        for row in rows:
            writer.writerow(["" if value is None else value for value in row])


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("src", nargs="?", type=Path, help="a .copy.txt file (default: --src dir)")
    parser.add_argument("--src", dest="src_dir", type=Path, help="folder of .copy.txt files")
    parser.add_argument("--out", required=True, type=Path, help="folder for the CSV files")
    args = parser.parse_args(argv)

    files: list[Path] = []
    if args.src:
        files = [args.src]
    elif args.src_dir:
        files = sorted(args.src_dir.glob("*.txt"))
    if not files:
        print("nothing to read: pass a file or --src <folder>", file=sys.stderr)
        return 2

    total = 0
    for file in files:
        tables = parse(file.read_text(encoding="utf-8", errors="replace"))
        if not tables:
            print(f"{file}: no COPY block found", file=sys.stderr)
            continue
        for table, (columns, rows) in tables.items():
            path = args.out / f"{table}.csv"
            write_csv(path, columns, rows)
            total += len(rows)
            print(f"{table:20} {len(rows):6} rows -> {path}")

    if total == 0:
        print("no rows found", file=sys.stderr)
        return 1
    print(f"\n{total} rows written")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
