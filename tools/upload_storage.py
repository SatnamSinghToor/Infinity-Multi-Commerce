#!/usr/bin/env python3
"""Upload a local folder tree to Supabase Storage without the (experimental) CLI.

Layout expected: <src>/<bucket>/<object path>, exactly what unzipping
`<project-ref>.storage.zip` gives you, and exactly what tools/slim_images.py
produces. Object names are preserved, so database URLs keep working after the
project-ref swap.

Auth: pass the target project's service_role key in the environment, never on
the command line (it would land in your shell history):

    export SUPABASE_SERVICE_ROLE_KEY='...'          # Settings -> API keys
    python tools/upload_storage.py --src storage_slim \
        --project-ref <new-ref> --dry-run

    # for real, one bucket at a time so failures stay small
    python tools/upload_storage.py --src storage_slim/product-images \
        --project-ref <new-ref> --bucket product-images --workers 8

Re-run the same command to fix failures: uploads are idempotent (x-upsert).
The buckets must already exist, with the same public/private flags as before.
"""

from __future__ import annotations

import argparse
import os
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

MIME = {
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".png": "image/png",
    ".webp": "image/webp",
    ".gif": "image/gif",
    ".svg": "image/svg+xml",
    ".pdf": "application/pdf",
}


def _human(num: float) -> str:
    for unit in ("B", "KB", "MB", "GB"):
        if num < 1024 or unit == "GB":
            return f"{num:.1f} {unit}"
        num /= 1024
    return f"{num:.1f} GB"


def _upload(url: str, key: str, path: Path, dry_run: bool) -> tuple[str, int]:
    if dry_run:
        return ("ok", path.stat().st_size)
    body = path.read_bytes()
    request = urllib.request.Request(url, data=body, method="POST")
    request.add_header("Authorization", f"Bearer {key}")
    request.add_header("Content-Type", MIME.get(path.suffix.lower(), "application/octet-stream"))
    request.add_header("cache-control", "max-age=31536000")
    request.add_header("x-upsert", "true")
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=120):
                return ("ok", len(body))
        except urllib.error.HTTPError as exc:
            detail = exc.read()[:200].decode("utf-8", "replace")
            if exc.code in (429, 500, 502, 503, 504) and attempt < 2:
                time.sleep(2 * (attempt + 1))
                continue
            return (f"HTTP {exc.code}: {detail}", 0)
        except Exception as exc:  # noqa: BLE001 - network flake, report and move on
            if attempt < 2:
                time.sleep(2 * (attempt + 1))
                continue
            return (f"{type(exc).__name__}: {exc}", 0)
    return ("gave up", 0)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--src", required=True, type=Path, help="folder to upload")
    parser.add_argument("--project-ref", required=True, help="target project ref")
    parser.add_argument("--bucket", help="bucket name (default: each top-level folder in --src)")
    parser.add_argument("--workers", type=int, default=8, help="parallel uploads (default 8)")
    parser.add_argument("--dry-run", action="store_true", help="list what would be uploaded")
    args = parser.parse_args(argv)

    if not args.src.is_dir():
        print(f"--src {args.src} is not a directory", file=sys.stderr)
        return 2

    key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "")
    if not args.dry_run and not key:
        print("SUPABASE_SERVICE_ROLE_KEY is not set", file=sys.stderr)
        return 2

    if args.bucket:
        groups = {args.bucket: args.src}
    else:
        groups = {
            child.name: child
            for child in sorted(args.src.iterdir())
            if child.is_dir()
        }
        if not groups:
            print("no bucket folders found under --src", file=sys.stderr)
            return 2

    total_files = total_bytes = 0
    jobs: list[tuple[str, Path, Path]] = []  # (bucket, file, relative path inside bucket)
    for bucket, root in groups.items():
        for path in sorted(root.rglob("*")):
            if path.is_file():
                jobs.append((bucket, path, path.relative_to(root)))
                total_files += 1
                total_bytes += path.stat().st_size
        print(f"{bucket:24} {sum(1 for b, _, _ in jobs if b == bucket):6} files")

    print(f"\n{total_files} files, {_human(total_bytes)}")
    if args.dry_run:
        print("(dry run: nothing uploaded)")
        return 0

    failures: list[tuple[str, str]] = []
    done = 0
    with ThreadPoolExecutor(max_workers=max(1, args.workers)) as pool:
        futures = {}
        for bucket, path, rel in jobs:
            object_name = str(rel).replace(os.sep, "/")
            url = (
                f"https://{args.project_ref}.supabase.co/storage/v1/object/"
                f"{bucket}/{urllib.request.quote(object_name)}"
            )
            futures[pool.submit(_upload, url, key, path, False)] = (bucket, object_name)
        for future in as_completed(futures):
            bucket, object_name = futures[future]
            status, _ = future.result()
            done += 1
            if status != "ok":
                failures.append((f"{bucket}/{object_name}", status))
            if done % 250 == 0 or done == len(futures):
                print(f"  {done}/{len(futures)} uploaded, {len(failures)} failed")

    if failures:
        print(f"\n{len(failures)} failures (re-run the same command to retry):")
        for name, status in failures[:40]:
            print(f"  {name}  ->  {status}")
        return 1

    print("\nall objects uploaded")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
