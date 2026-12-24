#!/usr/bin/env python3
"""Turn Postgres CSV exports into Firestore-ready JSONL for the Infinity catalogue.

Input: a folder of CSV files dumped from the old database, one per table, with a
header row. Keys ending in `At` are written as ISO-8601 strings; the importer
converts them to Firestore Timestamps.

    psql "$OLD_DB" -c "\\copy (select * from products)   to 'products.csv'   csv header"
    psql "$OLD_DB" -c "\\copy (select * from categories) to 'categories.csv' csv header"
    psql "$OLD_DB" -c "\\copy (select * from stores)     to 'stores.csv'     csv header"
    psql "$OLD_DB" -c "\\copy (select * from banners)    to 'banners.csv'    csv header"
    psql "$OLD_DB" -c "\\copy (select * from profiles)   to 'profiles.csv'   csv header"

Output, one JSON object per line:

    {"id": "<docId>", "data": { ...fields following docs/FIREBASE_MIGRATION_PLAN.md } }

Collections produced: products, categories, stores, banners, users.
Denormalised fields (`categoryName`, `storeName`, `childIds`, `discountPercent`,
`tokens`) are computed here so the app needs no joins.

Nothing is written to Firebase by this script; it only prepares files. Run
`node firebase/import.js <out-dir>` (needs a service account) to push them.

Usage
-----
    python tools/pg_to_firestore.py --csv-dir data/csv --out firestore_import
    python tools/pg_to_firestore.py --csv-dir data/csv --out out --only products,categories
"""

from __future__ import annotations

import argparse
import csv
import json
import re
import sys
from pathlib import Path

STOPWORDS = {"", "the", "and", "for", "with", "of", "a", "an"}


# --- coercions -----------------------------------------------------------------
def num(value, default=None):
    try:
        text = (value or "").strip()
        if text == "":
            return default
        parsed = float(text)
        return int(parsed) if parsed.is_integer() else round(parsed, 2)
    except (TypeError, ValueError):
        return default


def boolean(value, default=False):
    text = (value or "").strip().lower()
    if text in ("t", "true", "1", "yes", "y"):
        return True
    if text in ("f", "false", "0", "no", "n"):
        return False
    return default


def text(value):
    text = (value or "").strip()
    return text or None


def json_list(value):
    """Postgres `text[]` dumps look like `{a,b}` or `["a","b"]`; jsonb looks like JSON."""
    raw = (value or "").strip()
    if not raw or raw in ("[]", "{}", "null"):
        return []
    if raw.startswith("["):
        try:
            parsed = json.loads(raw)
            return parsed if isinstance(parsed, list) else []
        except json.JSONDecodeError:
            pass
    if raw.startswith("{") and raw.endswith("}"):
        inner = raw[1:-1]
        return [item.strip().strip('"') for item in inner.split(",") if item.strip()]
    return [raw]


def tokens(*parts: str) -> list[str]:
    words: set[str] = set()
    for part in parts:
        for word in re.split(r"[^0-9a-zA-Z\u0900-\u097F]+", (part or "").lower()):
            if word and word not in STOPWORDS:
                words.add(word)
    return sorted(words)


def read_table(csv_dir: Path, name: str) -> list[dict[str, str]]:
    path = csv_dir / f"{name}.csv"
    if not path.is_file():
        return []
    with path.open(newline="", encoding="utf-8-sig") as handle:
        return list(csv.DictReader(handle))


# --- builders ------------------------------------------------------------------
def build_categories(rows) -> list[dict]:
    children: dict[str, list[str]] = {}
    for row in rows:
        parent = text(row.get("parent_id"))
        if parent:
            children.setdefault(parent, []).append(row["id"])
    docs = []
    for row in rows:
        docs.append(
            {
                "id": row["id"],
                "data": {
                    "name": text(row.get("name")),
                    "slug": text(row.get("slug")),
                    "parentId": text(row.get("parent_id")),
                    "childIds": children.get(row["id"], []),
                    "sortOrder": num(row.get("sort_order"), 0),
                    "isActive": boolean(row.get("is_active"), True),
                    "imageUrl": text(row.get("image_url")),
                    "iconUrl": text(row.get("icon_url")),
                    "colorHex": text(row.get("color_hex")),
                    "businessModule": text(row.get("business_module")),
                    "createdAt": text(row.get("created_at")),
                },
            }
        )
    return docs


def build_stores(rows) -> list[dict]:
    return [
        {
            "id": row["id"],
            "data": {
                "ownerId": text(row.get("owner_id")),
                "name": text(row.get("name")),
                "slug": text(row.get("slug")),
                "description": text(row.get("description")),
                "logoUrl": text(row.get("logo_url")),
                "bannerUrl": text(row.get("banner_url")),
                "address": text(row.get("address")),
                "city": text(row.get("city")),
                "pincode": text(row.get("pincode")),
                "lat": num(row.get("lat")),
                "lng": num(row.get("lng")),
                "deliveryRadiusKm": num(row.get("delivery_radius_km")),
                "isOpen": boolean(row.get("is_open")),
                "isApproved": boolean(row.get("is_approved")),
                "rating": num(row.get("rating")),
                "createdAt": text(row.get("created_at")),
            },
        }
        for row in rows
    ]


def build_products(rows, category_names, store_names) -> list[dict]:
    docs = []
    for row in rows:
        price = num(row.get("price"), 0)
        mrp = num(row.get("mrp")) or num(row.get("discount_price")) or price
        discount = 0
        if mrp and price and mrp > price:
            discount = round((mrp - price) / mrp * 100)
        images = json_list(row.get("image_urls"))
        image_url = text(row.get("image_url")) or (images[0] if images else None)
        if image_url and image_url not in images:
            images.insert(0, image_url)
        category_id = text(row.get("category_id"))
        store_id = text(row.get("store_id"))
        name = text(row.get("name"))
        docs.append(
            {
                "id": row["id"],
                "data": {
                    "name": name,
                    "nameLower": (name or "").lower(),
                    "tokens": tokens(name, text(row.get("brand")), text(row.get("description"))),
                    "description": text(row.get("description")),
                    "brand": text(row.get("brand")),
                    "unit": text(row.get("unit")),
                    "price": price,
                    "mrp": mrp,
                    "discountPercent": discount,
                    "stock": num(row.get("stock"), 0),
                    "inStock": (num(row.get("stock"), 0) or 0) > 0,
                    "isVeg": boolean(row.get("is_veg")),
                    "imageUrl": image_url,
                    "imageUrls": images,
                    "aboutHighlights": json_list(row.get("about_highlights")),
                    "rating": num(row.get("rating"), 0),
                    "tags": json_list(row.get("tags")),
                    "categoryId": category_id,
                    "categoryName": category_names.get(category_id),
                    "storeId": store_id,
                    "storeName": store_names.get(store_id),
                    "sellerId": text(row.get("seller_id")),
                    "isActive": boolean(row.get("is_active"), True),
                    "isApproved": boolean(row.get("is_approved"), True),
                    "createdAt": text(row.get("created_at")),
                },
            }
        )
    return docs


def build_banners(rows) -> list[dict]:
    return [
        {
            "id": row["id"],
            "data": {
                "title": text(row.get("title")),
                "subtitle": text(row.get("subtitle")),
                "ctaLabel": text(row.get("cta_label")),
                "imageUrl": text(row.get("image_url")),
                "productImageUrls": json_list(row.get("product_image_urls")),
                "linkType": text(row.get("link_type")),
                "linkId": text(row.get("link_id")),
                "sortOrder": num(row.get("sort_order"), 0),
                "isActive": boolean(row.get("is_active"), True),
                "colorFrom": text(row.get("color_from")),
                "colorTo": text(row.get("color_to")),
                "accentColor": text(row.get("accent_color")),
            },
        }
        for row in rows
    ]


def build_users(rows) -> list[dict]:
    return [
        {
            "id": row["id"],
            "data": {
                "fullName": text(row.get("full_name")),
                "phone": text(row.get("phone")),
                "role": text(row.get("role")) or "customer",
                "avatarUrl": text(row.get("avatar_url")),
                "isActive": boolean(row.get("is_active"), True),
                "isOnline": boolean(row.get("is_online")),
                "referralCode": text(row.get("referral_code")),
                "referredBy": text(row.get("referred_by")),
                "storeAddress": text(row.get("store_address")),
                "createdAt": text(row.get("created_at")),
            },
        }
        for row in rows
    ]


BUILDERS = ("products", "categories", "stores", "banners", "users")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--csv-dir", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--only", help="comma-separated subset of: " + ", ".join(BUILDERS))
    args = parser.parse_args(argv)

    if not args.csv_dir.is_dir():
        print(f"--csv-dir {args.csv_dir} is not a directory", file=sys.stderr)
        return 2

    wanted = {s.strip() for s in args.only.split(",")} if args.only else set(BUILDERS)

    categories = read_table(args.csv_dir, "categories")
    category_names = {row["id"]: text(row.get("name")) for row in categories}
    stores = read_table(args.csv_dir, "stores")
    store_names = {row["id"]: text(row.get("name")) for row in stores}

    collections: dict[str, list[dict]] = {}
    if "categories" in wanted and categories:
        collections["categories"] = build_categories(categories)
    if "stores" in wanted and stores:
        collections["stores"] = build_stores(stores)
    if "products" in wanted:
        collections["products"] = build_products(
            read_table(args.csv_dir, "products"), category_names, store_names
        )
    if "banners" in wanted:
        collections["banners"] = build_banners(read_table(args.csv_dir, "banners"))
    if "users" in wanted:
        collections["users"] = build_users(read_table(args.csv_dir, "profiles"))

    if not collections:
        print("nothing to do: no matching CSV files in --csv-dir", file=sys.stderr)
        return 1

    args.out.mkdir(parents=True, exist_ok=True)
    summary = {}
    for name, docs in collections.items():
        path = args.out / f"{name}.jsonl"
        with path.open("w", encoding="utf-8") as handle:
            for doc in docs:
                handle.write(json.dumps(doc, ensure_ascii=False) + "\n")
        summary[name] = len(docs)
        print(f"{name:12} {len(docs):6} docs -> {path}")

    (args.out / "_summary.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    missing = [row["id"] for row in (collections.get("products") or []) if not row["data"]["categoryName"]]
    if missing:
        print(f"warning: {len(missing)} products have no matching category row", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
