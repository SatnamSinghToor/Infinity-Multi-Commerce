# Firebase migration — Phase 0 / Phase 1 start

The Firebase project already exists in this repo, it is only being used for push
today:

| | |
| --- | --- |
| Project id | `infinity-store-org` |
| Project number | `245791582484` |
| Android package | `com.infinitystore.app` |
| Storage bucket | `infinity-store-org.firebasestorage.app` |
| Config file | `android/app/google-services.json` (committed) |
| SDK already in `pubspec.yaml` | `firebase_core`, `firebase_messaging` |

So there is nothing to create — **Firestore, Auth and Storage have to be enabled
on that project**, and the app has to start using them.

## What only you can do (console, ~15 minutes)

1. **Firestore** → Create database → **Native mode** → location
   **`asia-south1` (Mumbai)**. The location is permanent; do not pick the
   default `nam5`.
2. **Authentication** → Get started → enable **Email/Password** and **Google**
   (the Google sign-in already has a server client id in CI, so the same OAuth
   client can be reused).
3. **Storage** → Get started → keep the bucket
   `infinity-store-org.firebasestorage.app` (needed for the 1.23 GB of images).
4. **Billing**: decide **Spark (free) vs Blaze (pay as you go)**.
   Spark allows 50,000 document reads/day. A single home-screen load reads the
   product page, so ~2,500 home loads per day exhaust it. **Blaze with a budget
   alert is the realistic setting for a live marketplace**; the migration works
   on Spark for testing only.
5. **Project settings → Service accounts** → generate a JSON key (for the
   importer below). Keep it off the repo.

## What is already in this folder

| File | Purpose |
| --- | --- |
| `firestore.rules` | First draft: catalogue, users, orders, sellers, payouts. Replaces the 168 RLS policies collection by collection. Roles come from Auth **custom claims**, not from a writable field. |
| `firestore.indexes.json` | Composite indexes for the five catalogue sort orders + order lists. Firestore needs one index per filter/order pair, which is why the sort list stays short. |
| `import.js` | `firebase-admin` bulk writer for the JSONL produced by the export script. |

Deploy the rules and indexes:

```bash
firebase deploy --only firestore:rules,firestore:indexes --project infinity-store-org
```

## Data export — the dump is enough, no database server needed

The Supabase project is paused, so the database cannot be queried. The 2.5 MB
`db_cluster-….backup.gz` is a `pg_dump` archive, and it can be read **without**
restoring it anywhere: `pg_restore --data-only` prints each table as a text
block, and `tools/copy_to_csv.py` turns those blocks into CSV.

Only the PostgreSQL **client tools** (`pg_restore`) are needed — no Docker, no
running server, nothing gets installed as a service.

```bash
gunzip -c db_cluster-21-12-2026@01-18-03.backup.gz > db.backup
mkdir -p copy_dump
for t in products categories stores banners profiles orders order_items; do
  pg_restore --data-only -t "$t" db.backup > "copy_dump/$t.copy.txt"
done

python tools/copy_to_csv.py --src copy_dump --out data/csv
python tools/pg_to_firestore.py --csv-dir data/csv --out firestore_import

export GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json
npm i firebase-admin
node firebase/import.js firestore_import --dry-run
node firebase/import.js firestore_import
```

`COPY` escapes (`\N`, `\t`, `\n`) are decoded, so NULLs come back as empty
cells and multi-line product descriptions survive.

One command does steps 1-3 (`gunzip` → `pg_restore --data-only` → CSV → JSONL):

```powershell
python tools/export_from_dump.py `
  --dump "db_cluster-21-12-2026@01-18-03.backup.gz" `
  --pg-restore "C:\pgsql\bin\pg_restore.exe" `
  --out firestore_import
```

### Getting pg_restore without installing a server (~30 MB)

1. <https://www.postgresql.org/download/windows/> → **Binaries from
   EnterpriseDB** → the *binaries only* zip for PostgreSQL **17** (not the
   installer). It is a plain zip, no account needed.
2. Extract it anywhere, e.g. `C:\pgsql`. Only `bin\pg_restore.exe` (and the
   DLLs next to it) is used.
3. Pass that path to `--pg-restore`, or add `C:\pgsql\bin` to `PATH`.

Nothing here touches a database: `pg_restore --data-only` only *reads* the
archive and prints text.

Alternative, if you prefer a real database: install PostgreSQL 17 locally (or run
`docker run -d -e POSTGRES_PASSWORD=x -p 5432:5432 postgres:17`), then

```bash
pg_restore --no-owner --no-privileges --schema=public -d postgresql://postgres:x@localhost:5432/postgres db.backup
psql postgresql://postgres:x@localhost:5432/postgres -c "\copy (select * from products) to 'products.csv' csv header"
```

Both routes end at the same `data/csv` folder. Docker is a convenience, never a
requirement, and it holds nothing but a throwaway copy of the dump.

`tools/pg_to_firestore.py` denormalises in the export so the app never joins:
`categoryName`, `storeName`, `childIds`, `discountPercent`, `inStock` and a
`tokens[]` array for keyword search all come out pre-computed.

## Phase 1 — catalogue read path (code is in this branch)

The switch is a build flag, not a code edit:

```bash
flutter run --dart-define=BACKEND=firebase          # Firestore catalogue
flutter build apk --dart-define=BACKEND=firebase    # release build
```

Default is still `supabase`, so nothing that has not been ported changes
behaviour and CI keeps testing the old path.

A release build takes the same value from a **repository variable**, so the
switch does not need a code change:

> Settings → Secrets and variables → Actions → Variables → `BACKEND=firebase`

Then the next Release run builds the APK/AAB with `--dart-define=BACKEND=firebase`
(`.github/workflows/release.yml`). Leave the variable unset and every build stays
on Supabase.

What the Firestore path does (`lib/services/backend/firestore_catalogue.dart`):

| Concern | Supabase today | Firestore now |
| --- | --- | --- |
| Category shelf | `select … from categories order by name` | one `where(isActive)` query, id tree resolved in the provider |
| Browse | `rpc('browse_products')` with recursive sub-category CTE | `whereIn(categoryId, ids)` + `orderBy` + `limit`, one index per sort |
| Total count | `count(*) over()` in the same query | `query.count()` aggregation, falls back to page length |
| Paging | `LIMIT/OFFSET` | read `limit(page * pageSize)`, drop the first `(page-1) * pageSize` |
| Offers / in-stock filters | SQL `where` | applied in Dart to the page (avoids an index per combination) |
| Search | `rpc('search_products')` with `tsv` + fuzzy | `nameLower` prefix range, then a `tokens` `array-contains` fallback |
| Home sample | one query per top-level category (~100 reads) | one 60-doc page, grouped on the client (60 reads) |
| Inventory realtime | Postgres channel | not yet — no listener in phase 1 |

**Spark budget with this implementation:** a home load is ~60 product reads plus
~58 category reads (the whole category collection is small). That is ~120 reads,
so **~400 home loads/day** on the 50,000 free reads. Any real traffic needs
Blaze; caching the category list would cut it to ~60.

Known gaps, in the order they should be closed:

1. Search only matches a prefix or a single token. Typesense replaces it in
   phase 5; until then a mid-word search ("pple" for "apple") finds nothing.
2. Offers/in-stock filters shrink a page after it was read, so a filtered page
   can be short.
3. `getProductById` still reads from the already-loaded lists, so deep links to a
   product outside the current page open empty. A `doc(id).get()` is needed.
4. Reviews, cart, orders, wishlist, wallet, seller and delivery screens are still
   on Supabase.

## Order of work

1. **Phase 0** (you, console): the five items above.
2. **Phase 1** (code): add `firebase_auth` + `cloud_firestore`, introduce
   `lib/services/backend/` with the same method names the screens already call,
   implement the catalogue read path (home, category listing, product detail)
   on Firestore. Nothing else changes yet.
3. **Phase 2**: auth (email + Google) and `users/{uid}` profiles; custom claims
   set by a Function.
4. **Phase 3**: cart → order transaction in a callable Function; orders move from
   `public.orders` to `orders/{id}`.
5. **Phase 4**: seller/delivery/admin screens, reviews + rating aggregation,
   payouts, reports.
6. **Phase 5**: images to Storage, search to Typesense, cut the Supabase
   dependency out of `pubspec.yaml`.

Search is deliberately last: Firestore cannot do substring search, so
`lib/providers/product_provider.dart`'s `search_products` path needs Typesense
(or Algolia) behind a callable Function.
