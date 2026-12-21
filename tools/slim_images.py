#!/usr/bin/env python3
"""Shrink a Supabase Storage export so it fits the Free-plan 1 GB file quota.

Input: the folder you get after unzipping `<project-ref>.storage.zip`
(it contains one directory per bucket: product-images/, avatars/, ...).
Output: an identical folder tree with the *same file names*, only smaller.

Two rules, both chosen so no database row has to change:

  JPEG  -> resized to --max-px on the long edge, re-encoded at --jpeg-quality
           (progressive, optimised). 500 KB q100 photos land near 90-140 KB.
  PNG   -> alpha-safe palette quantisation to --png-colors, optimised.
           UI cut-outs stay transparent but lose ~60-80 % of their bytes.

Anything else (webp, gif, pdf, docx, ...) is copied untouched.

Usage
-----
  pip install pillow
  python tools/slim_images.py --src storage_raw --dst storage_slim
  python tools/slim_images.py --src storage_raw --dst storage_slim --dry-run

Then check the printed totals, and only after that re-upload:

  # per bucket, mirroring the same object names
  supabase storage cp -r storage_slim/product-images ss:///product-images

Re-uploading over the same object name is fine for a *new* project. On the
existing project the old URLs are already cached for a year, so overwrite there
only via the new-name route described in docs/STORAGE_SLIMMING.md.
"""

from __future__ import annotations

import argparse
import shutil
import sys
from pathlib import Path

try:
    from PIL import Image
except ImportError:  # pragma: no cover
    sys.exit("Pillow is required:  pip install pillow")

IMAGE_SUFFIXES = {".jpg", ".jpeg", ".png"}
LOSSLESS_PASSTHROUGH = {".webp", ".gif", ".svg", ".pdf", ".doc", ".docx", ".zip"}


def _human(num: int) -> str:
    value = float(num)
    for unit in ("B", "KB", "MB", "GB"):
        if value < 1024 or unit == "GB":
            return f"{value:.1f} {unit}" if unit != "B" else f"{int(value)} B"
        value /= 1024
    return f"{value:.1f} GB"


def _slim_jpeg(src: Path, dst: Path, max_px: int, quality: int) -> None:
    with Image.open(src) as img:
        img = img.convert("RGB")
        if max(img.size) > max_px:
            img.thumbnail((max_px, max_px), Image.LANCZOS)
        dst.parent.mkdir(parents=True, exist_ok=True)
        img.save(dst, "JPEG", quality=quality, optimize=True, progressive=True)


def _slim_png(src: Path, dst: Path, max_px: int, colors: int) -> None:
    with Image.open(src) as img:
        has_alpha = img.mode in ("RGBA", "LA") or (
            img.mode == "P" and "transparency" in img.info
        )
        if max(img.size) > max_px:
            img.thumbnail((max_px, max_px), Image.LANCZOS)
        dst.parent.mkdir(parents=True, exist_ok=True)
        if has_alpha:
            quantised = img.convert("RGBA").quantize(
                colors=colors, method=Image.FASTOCTREE
            )
        else:
            quantised = img.convert("RGB").quantize(colors=colors, method=Image.MEDIANCUT)
        quantised.save(dst, "PNG", optimize=True)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--src", required=True, type=Path, help="unzipped storage export")
    parser.add_argument("--dst", required=True, type=Path, help="output folder")
    parser.add_argument("--max-px", type=int, default=1200, help="long-edge pixels (default 1200)")
    parser.add_argument("--jpeg-quality", type=int, default=76, help="JPEG quality (default 76)")
    parser.add_argument("--png-colors", type=int, default=256, help="PNG palette size (default 256)")
    parser.add_argument("--dry-run", action="store_true", help="measure only, write nothing")
    parser.add_argument(
        "--keep-larger",
        action="store_true",
        help="copy the original when re-encoding made the file bigger",
    )
    args = parser.parse_args(argv)

    if not args.src.is_dir():
        return f"--src {args.src} is not a directory"  # type: ignore[return-value]

    before = after = 0
    files = 0
    skipped = 0
    biggest: list[tuple[int, int, Path]] = []

    for src in sorted(args.src.rglob("*")):
        if not src.is_file():
            continue
        rel = src.relative_to(args.src)
        dst = args.dst / rel
        size = src.stat().st_size
        before += size
        suffix = src.suffix.lower()

        if suffix in LOSSLESS_PASSTHROUGH or suffix not in IMAGE_SUFFIXES:
            if not args.dry_run:
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(src, dst)
            after += size
            skipped += 1
            continue

        tmp = dst.with_name(dst.name + ".tmp")
        try:
            if suffix == ".png":
                _slim_png(src, tmp, args.max_px, args.png_colors)
            else:
                _slim_jpeg(src, tmp, args.max_px, args.jpeg_quality)
            new_size = tmp.stat().st_size
        except Exception as exc:  # noqa: BLE001 - a broken file must not stop the batch
            print(f"  ! {rel}: {exc} (copied unchanged)")
            tmp.unlink(missing_ok=True)
            if not args.dry_run:
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(src, dst)
            after += size
            skipped += 1
            continue

        if args.keep_larger and new_size >= size:
            tmp.unlink(missing_ok=True)
            if not args.dry_run:
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(src, dst)
            after += size
            skipped += 1
            continue

        if args.dry_run:
            tmp.unlink(missing_ok=True)
        else:
            tmp.replace(dst)
        after += new_size
        files += 1
        biggest.append((size - new_size, size, rel))

    biggest.sort(reverse=True)
    print(f"\nre-encoded {files} images, passed through {skipped} files")
    if biggest:
        print("biggest savings:")
        for saved, was, rel in biggest[:15]:
            print(f"  -{_human(saved):>9}  ({_human(was)} -> {_human(was - saved)})  {rel}")
    print(f"\nbefore : {_human(before)}")
    print(f"after  : {_human(after)}")
    if before:
        print(f"saved  : {_human(before - after)} ({(before - after) / before:.0%})")
    if args.dry_run:
        print("\n(dry run: nothing written)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
