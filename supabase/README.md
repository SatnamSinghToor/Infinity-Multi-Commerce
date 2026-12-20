<!-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Project documentation for readme. -->

# Database

## Layout

| Path | What it is |
|------|------------|
| `migrations/` | The versioned chain. Every file here is in the live project's `supabase_migrations.schema_migrations` ledger (or is new and will be applied by the next `supabase db push`). |
| `tools/check_migrations.sh` | Replays the whole chain on a throwaway Postgres and fails on the first broken file. Runs in CI. |
| `tools/supabase_stub.sql` | The slice of Supabase (auth, storage, vault, pg_net, the API roles) the chain needs so it can run on plain Postgres. |
| `tests/*.sql` | Behavioural tests applied after the chain (RLS/trigger checks). Each rolls itself back. |
| `*.sql` (this directory) | One-off scripts that were pasted into the SQL editor at some point. Kept for reference only — they are **not** part of fresh-database setup and some of them reference functions that only exist on the live project. |
| `functions/` | Edge Functions (Deno). |

## Running the chain locally

Any Postgres 15+ works (15 is needed for `UNIQUE NULLS NOT DISTINCT`).

```bash
DATABASE_URL=postgres://postgres:postgres@localhost:5432/postgres \
  supabase/tools/check_migrations.sh
```

The script drops and recreates `public`, `auth`, `storage`, `vault` and `net`
in that database, so point it at a scratch database, never at the project.

## Baseline

`20260914000000_baseline_live_schema.sql` creates the tables the original
dashboard-era migrations assumed were already there (`sellers`,
`delivery_partners`, `device_tokens`, `coupons`, …). It is a no-op on any
database that already has them, which includes the live project.

## What the live project has that this chain does not

The live `place_order` (9 parameters, with slot reservations, GST snapshots and
`platform_config`-driven fees) and about 150 other functions, plus tables such
as `delivery_slots`, `settlement_*`, `refunds`, `cod_collections` and
`platform_config`, were applied outside this chain. The chain's own
`place_order` (`20260920140153`) is the last version that was committed here;
the app calls the live signature. Until those are pulled in
(`supabase db pull` against the project, then review), a database built only
from this chain runs the catalogue, cart, auth and order-status flows but not
the full checkout. Do **not** add a `place_order` migration to this chain
without starting from the live definition — `db push` would replace the
production function with it.

`protect_order_money()` was one such live-only edit (tip locking and the
`duggu.server_side` bypass); `20261203100300_protect_order_money_tip.sql`
writes it down, and `tests/protect_order_money.sql` keeps it that way. When a
function in the chain is found to differ from the project, do the same: a new
migration with the live body, never an edit to the migration that first
created it.

## Tests

`tests/*.sql` are assert-style scripts run by `tools/check_migrations.sh`
after the chain, each inside a transaction it rolls back. They are written
against the scratch database only — never run them on the project.
