# Moving Infinity to a fresh Supabase project (free, no upgrade)

The current organization is restricted for **Storage 1.23 GB > 1 GB free quota**
and the project `rtceqrzicxrxaajfrerl` is paused. Storage size does not refill at
a billing-cycle reset, so the only free way back is: shrink the files, then put
them and the 2.5 MB database into a **new** project in a **new free
organization**.

Everything below is done by hand once. I cannot run any of it: the project is
paused (no SQL, no Storage API) and the 1.23 GB export is larger than what this
session can download.

Read the whole page before starting. Steps 3 and 5 are the ones that commonly go
wrong.

## 0. Prerequisites

- `psql` and `pg_restore` 17 (client), `python` + `pip install pillow`
- `supabase` CLI (`npm i -g supabase`), for `storage`/`link` commands
- the two files from the dashboard export:
  - `rtceqrzicxrxaajfrerl.storage.zip` (1.23 GB)
  - `db_cluster-21-12-2026@01-18-03.backup.gz` (2.5 MB)

## 1. Shrink Storage first, decide nothing before that

```bash
# unzip the storage export, then measure (writes nothing):
python tools/slim_images.py --src storage_raw --dst storage_slim --dry-run

# if the projected total is <= 700 MB, produce it for real:
python tools/slim_images.py --src storage_raw --dst storage_slim
```

If the projection is still above ~800 MB, the PNG cut-outs need the WebP route
from `docs/STORAGE_SLIMMING.md` (rename files + rewrite the URLs).

Stop here if you cannot get under 800 MB — a Pro upgrade is the cheaper path at
that point.

## 2. New organization and project

1. Supabase dashboard → organisation switcher → **New organization** (Free).
2. **New project**: name `Infinity`, region **ap-south-1** (same as before), save
   the database password somewhere safe.
3. Note the new **project ref** and the **anon key** (Settings → API keys).
4. Recreate the 5 buckets with the same names and public flags:
   `product-images` (public), `avatars` (public), `seller-documents` (private),
   `delivery-documents` (private), `delivery-proofs` (private). Get the flags
   from `select id, public from storage.buckets` on the old project later — do
   not guess, the RLS policies in the dump assume them.

## 3. Restore the database

The archive is a `pg_dump` custom-format dump of the whole cluster. Inspect it
before restoring; the schema list tells you what it contains.

```bash
gunzip -c "db_cluster-21-12-2026@01-18-03.backup.gz" > db.backup
pg_restore -l db.backup | head -40          # look at the entries
NEW_DB="postgresql://postgres:<password>@db.<new-ref>.supabase.co:5432/postgres"
```

Restore **only what the app owns**, with no ownership and no grants:

```bash
psql "$NEW_DB" -c "create extension if not exists pgcrypto; create extension if not exists pg_trgm; create extension if not exists unaccent;"   # whatever the old project had
pg_restore --no-owner --no-privileges --schema=public -d "$NEW_DB" db.backup
```

Things that will bite if skipped:

- **Extensions must exist first**, otherwise every function and index that uses
  `pg_trgm`/`unaccent`/`gen_random_uuid` fails to restore.
- **`auth` and `storage` schemas are owned by Supabase.** Do not restore them
  wholesale; the new project already has its own, with a different GoTrue
  version. Restoring `storage.objects` before the files exist also leaves rows
  pointing at nothing.
- **Verify the counts** against the old project (80 tables, 251 functions,
  168 policies, 70 triggers, 124 FKs). A short count means a silent failure:

  ```sql
  select count(*) from pg_tables where schemaname = 'public';
  select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public';
  select count(*) from pg_policies where schemaname = 'public';
  ```

### Users

`auth.users` holds password hashes and lives in the `auth` schema. Two options:

1. **Restore the rows** (`--data-only --table=auth.users --table=auth.identities`)
   so existing users keep their passwords. This is the only way to keep logins
   working, but columns can differ between GoTrue versions — if `pg_restore`
   complains about columns, do not force it.
2. **Fresh sign-ups.** Profiles stay in `public` (restored), users get a
   password reset. Slower for them, zero risk for you.

Pick one *before* telling users the app is back.

## 4. Upload the shrunk files

Bucket by bucket, keeping the object paths identical:

```bash
export SUPABASE_SERVICE_ROLE_KEY='...'    # new project, Settings -> API keys
python tools/upload_storage.py --src storage_slim --project-ref <new-ref> --dry-run
python tools/upload_storage.py --src storage_slim/product-images \
    --project-ref <new-ref> --bucket product-images --workers 8
```

`tools/upload_storage.py` talks to the Storage REST API directly (no
experimental CLI flag), uploads with `x-upsert` so a re-run only fixes what
failed, and sets a one-year `cache-control` on every object.

Run it twice: the first pass creates most objects, the second catches failures.
Compare `select count(*) from storage.objects` per bucket afterwards with the old
project's numbers (6,982 total).

## 5. Point the app at the new project

`lib/services/supabase_service.dart` has the URL and anon key as
`String.fromEnvironment` defaults, and the release workflow does not pass
`--dart-define` for them. So update the two defaults (or add the dart-defines to
`.github/workflows/release.yml`) and cut a new version:

- `supabaseUrl` → `https://<new-ref>.supabase.co`
- `supabaseAnonKey` → new anon key

Everything that stores a full URL in the database (`products.image_url`,
`products.image_urls`, `categories.image_url`, `banners.*`, `stores.*`,
`profiles.avatar_url`) still says `rtceqrzicxrxaajfrerl.supabase.co`. Swap the
host once:

```sql
-- review the affected row counts first
select count(*) from products where image_url like '%rtceqrzicxrxaajfrerl.supabase.co%';
```

then `replace(col, 'rtceqrzicxrxaajfrerl.supabase.co', '<new-ref>.supabase.co')`
across those columns, and the same for any `text[]`/`jsonb` columns holding URLs.

Also re-check: edge functions (`supabase/functions`), push notifications
(`supabase/notifications_push.sql` stores a webhook URL), and any cron jobs —
none of them travel with a `public`-schema dump.

## 6. Verify

- login with an existing account (or a fresh one, per Step 3 choice)
- home screen shows products with **working images** (this proves Steps 4 + 5)
- one full test order, seller accept, delivery accept
- `get_project_health` on the new project: `rest`, `auth`, `db`, `storage` all
  healthy

## 7. Rollback

The old project stays paused with its data until **25 Jan 2028**. Do not delete
it. If the new project misbehaves, old data is still downloadable.

## Why this is the second-best option

A Pro upgrade lifts the restriction in minutes and keeps every URL, user and
file where it is. This document exists because that costs $25/month; the price
here is one careful afternoon plus a new APK. If the app has real users waiting,
Pro for one month and a downgrade after the cleanup is the lower-risk call.
