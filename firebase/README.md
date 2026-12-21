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

## Data export (needs the old database, i.e. after a Supabase restore)

```bash
# dump the catalogue tables to CSV (any Postgres client, old project)
psql "$OLD_DB" -c "\copy (select * from products)   to 'data/csv/products.csv'   csv header"
psql "$OLD_DB" -c "\copy (select * from categories) to 'data/csv/categories.csv' csv header"
psql "$OLD_DB" -c "\copy (select * from stores)     to 'data/csv/stores.csv'     csv header"
psql "$OLD_DB" -c "\copy (select * from banners)    to 'data/csv/banners.csv'    csv header"
psql "$OLD_DB" -c "\copy (select * from profiles)   to 'data/csv/profiles.csv'   csv header"

python tools/pg_to_firestore.py --csv-dir data/csv --out firestore_import

export GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json
npm i firebase-admin
node firebase/import.js firestore_import --dry-run
node firebase/import.js firestore_import
```

`tools/pg_to_firestore.py` denormalises in the export so the app never joins:
`categoryName`, `storeName`, `childIds`, `discountPercent`, `inStock` and a
`tokens[]` array for keyword search all come out pre-computed.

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
