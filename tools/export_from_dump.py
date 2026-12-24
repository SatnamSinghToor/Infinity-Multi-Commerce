#!/usr/bin/env python3
"""One command: pg_dump archive -> CSV -> Firestore JSONL. No server, no Docker.

Needs only the PostgreSQL **client** binary `pg_restore` (the ~30 MB
"binaries only" zip, see firebase/README.md) and Python. Nothing is restored
into a database and nothing is installed as a service.

    python tools/export_from_dump.py ^
        --dump "db_cluster-21-12-2026@01-18-03.backup.gz" ^
        --pg-restore "C:\pgsql\bin\pg_restore.exe" ^
        --out firestore_import

What it does, in order:

1. gunzip the archive (in a temp folder, deleted unless --keep-dump);
2. `pg_restore --data-only -t <table>` for each catalogue table, capturing the
   COPY text on stdout;
3. `tools/copy_to_csv.py` turns that text into CSV under --csv-dir;
4. `tools/pg_to_firestore.py` denormalises the CSVs into JSONL under --out.

Then the only step left is the import itself:

    node firebase/import.js firestore_import --dry-run
    node firebase/import.js firestore_import
"""

from __future__ import annotations

import argparse
import gzip
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import copy_to_csv  # noqa: E402  (same folder)
import pg_to_firestore  # noqa: E402

DEFAULT_TABLES = (
    "categories",
    "stores",
    "banners",
    "profiles",
    "products",
    "orders",
    "order_items",
)


def gunzip_to(dump: Path, target: Path) -> Path:
    """Unpack the archive, or copy it when it was already unpacked."""
    with dump.open("rb") as handle:
        is_gzip = handle.read(2) == b"\x1f\x8b"
    if not is_gzip:
        shutil.copy2(dump, target)
        return target
    with gzip.open(dump, "rb") as source, target.open("wb") as sink:
        shutil.copyfileobj(source, sink)
    return target


def run_pg_restore(pg_restore: str, dump: Path, table: str) -> tuple[str, str]:
    result = subprocess.run(
        [pg_restore, "--data-only", "-t", table, str(dump)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=False,
    )
    return result.stdout, result.stderr


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dump", required=True, type=Path, help="*.backup.gz from the dashboard")
    parser.add_argument(
        "--pg-restore",
        default="pg_restore",
        help="path to pg_restore.exe if it is not on PATH",
    )
    parser.add_argument("--out", required=True, type=Path, help="folder for the JSONL files")
    parser.add_argument("--csv-dir", type=Path, help="folder for the CSV files (default: <out>/csv)")
    parser.add_argument(
        "--tables",
        default=",".join(DEFAULT_TABLES),
        help="comma separated table names to read",
    )
    parser.add_argument("--keep-dump", action="store_true", help="keep the uncompressed .backup")
    args = parser.parse_args(argv)

    if not args.dump.is_file():
        print(f"--dump {args.dump} not found", file=sys.stderr)
        return 2

    try:
        version = subprocess.run(
            [args.pg_restore, "--version"],
            capture_output=True,
            text=True,
            check=False,
        )
    except FileNotFoundError:
        print(
            f"pg_restore not found at {args.pg_restore!r}.\n"
            "Download the PostgreSQL 'binaries only' zip, extract it, and pass "
            r'--pg-restore C:\path\to\pgsql\bin\pg_restore.exe',
            file=sys.stderr,
        )
        return 2
    print(f"using {(version.stdout or version.stderr).strip()}")

    csv_dir = args.csv_dir or (args.out / "csv")
    workdir = Path(tempfile.mkdtemp(prefix="infinity-dump-"))
    try:
        backup = gunzip_to(args.dump, workdir / "db.backup")
        print(f"unpacked {args.dump.name} -> {backup} ({backup.stat().st_size/1e6:.1f} MB)")

        tables = [t.strip() for t in args.tables.split(",") if t.strip()]
        found: dict[str, tuple[list[str], list[list[str | None]]]] = {}
        for table in tables:
            stdout, stderr = run_pg_restore(args.pg_restore, backup, table)
            parsed = copy_to_csv.parse(stdout)
            if table not in parsed:
                note = stderr.strip().splitlines()[-1] if stderr.strip() else "no COPY block"
                print(f"  {table:14} skipped ({note})")
                continue
            found[table] = parsed[table]
            print(f"  {table:14} {len(parsed[table][1]):6} rows")

        if not found:
            print("nothing was read from the dump", file=sys.stderr)
            return 1

        csv_dir.mkdir(parents=True, exist_ok=True)
        for table, (columns, rows) in found.items():
            copy_to_csv.write_csv(csv_dir / f"{table}.csv", columns, rows)
        print(f"CSV written to {csv_dir}")

        code = pg_to_firestore.main(["--csv-dir", str(csv_dir), "--out", str(args.out)])
        if code != 0:
            return code
    finally:
        if args.keep_dump:
            kept = args.dump.with_suffix("")
            if (workdir / "db.backup").exists() and not kept.exists():
                shutil.copy2(workdir / "db.backup", kept)
                print(f"kept the unpacked dump at {kept}")
        shutil.rmtree(workdir, ignore_errors=True)

    print(
        "\nNext:\n"
        "  node firebase/import.js "
        f"{args.out} --dry-run\n"
        "  node firebase/import.js "
        f"{args.out}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
