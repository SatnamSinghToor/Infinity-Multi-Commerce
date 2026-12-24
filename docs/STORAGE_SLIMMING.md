# Storage & egress slimming (Free-plan quota)

Target: get total Storage **from 1.23 GB down to ≤ 700 MB** (ideally ~500 MB)
and keep monthly egress inside 5 GB, so the organization never trips the
Free-plan restriction again. 1 GB is the hard ceiling.

## Measured numbers (2026-12-21, from the dashboard export)

| Item | Size | Limit | Verdict |
| --- | --- | --- | --- |
| Storage (`<ref>.storage.zip`) | **1.23 GB** | 1 GB | **over by ~23 %** — this is the restriction |
| Database (`db_cluster-*.gz`) | 2.51 MB | 500 MB | irrelevant, nowhere near a limit |

Consequence: **waiting for the billing cycle to reset does not lift this
restriction.** Usage-based quotas (egress) refill on reset; storage size is an
*average over the cycle*, so it stays ~1.23 GB and every metric must be under
its limit before the organization is unblocked. The footprint has to come down
first, either on a Pro plan (which lifts the restriction immediately) or in a
fresh Free organization restored from the export.

## Why this file exists

On 2026-12-21 the Supabase organization was restricted
(`organization has used up its quota`). `rest` and `auth` returned 402, so the
app could not load the catalogue or sign anyone in — with every release,
including v1.0.2. The project was then paused and is currently `INACTIVE`.

The catalogue is image-heavy: **6,982 storage objects** for ~950 products
(roughly 7 images per product). Storage size is the metric that does **not**
reset with the billing cycle — it is an average over the cycle — so an
organization that stays above 1 GB keeps the restriction even after the cycle
rolls over. Reducing storage is therefore the only free way out.

**Nothing in this document can run while the project is paused.** The audit SQL
needs the database; deletes need the Storage API. All of it executes the moment
the project is active again.

## What was already changed in the app

Committed on `arena/b664fd3a-infinity-multi-commerce`:

| Change | Files | Effect |
| --- | --- | --- |
| `imageQuality: 100 → 85` on seller uploads | `add_product_screen.dart`, `seller_products_screen.dart` | New product photos ~60–70 % smaller at the same 1600 px |
| `cacheControl: '31536000'` (1 year) on public image uploads | `add_product_screen`, `seller_products_screen`, `store_profile_screen`, `admin_banners_screen`, `edit_tools` | Repeat loads are served from the CDN/device cache instead of re-billed egress |
| Left alone deliberately | `admin_bg_removal_screen` (upserts a fixed path — long cache would serve stale cut-outs), `auth_provider` avatar, KYC / delivery documents | Staleness or privacy beats the few bytes saved |

`cached_network_image` was already in `pubspec.yaml`, so on-device caching for
repeat views already works.

## Budget math (why this matters)

Free plan: **1 GB storage, 5 GB uncached egress, 1 GB cached egress**.

- Today: ~900 MB for 6,982 objects ≈ **130 KB average per image**.
- A `q100`/1600 px JPEG is ~400–700 KB; a transparent 1600 px PNG cut-out is
  1–2 MB. Those two settings account for most of the footprint.
- Egress: at 130 KB per image, 5 GB is ~38,000 image loads per month. At 40 KB
  (1200 px WebP) it is ~125,000. Same app, triple the headroom.

## Step 1 — Audit (5 min, after the project is active)

```bash
psql "$DB_URL" -f supabase/tools/storage_audit.sql
```

`supabase/tools/storage_audit.sql` prints:

1. bytes per bucket,
2. bytes per mime type (PNG cut-outs vs JPEG photos),
3. the 50 heaviest objects,
4. objects that no product / category / banner references,
5. total bytes the orphan sweep would reclaim.

Jot sections 1 and 5 down before deleting anything.

## Step 2 — Prune orphans (usually the cheapest win)

Section 4 lists objects the catalogue no longer references. Delete them through
the Storage API (the dashboard or `supabase storage rm --experimental`), not
with raw `DELETE FROM storage.objects` — the metadata row and the S3 object
must go together, otherwise Storage size is not actually reduced.

```bash
# dry-run first: writes the list to a file, deletes nothing
psql "$DB_URL" -At -c "<query 4>" > /tmp/orphans.txt
wc -l /tmp/orphans.txt
```

## Step 3 — Re-encode what is left

`tools/slim_images.py` does this offline on the downloaded export, so it works
even while the project is paused:

```bash
pip install pillow
# measure first — writes nothing, prints exact before/after sizes
python tools/slim_images.py --src storage_raw --dst storage_slim --dry-run
# then actually produce the slim tree
python tools/slim_images.py --src storage_raw --dst storage_slim
```

Rules it applies (object names and bucket layout are preserved, so no database
URL has to change beyond the project ref):

- JPEG → long edge 1200 px, quality 76, progressive + optimised.
- PNG → alpha-safe palette quantisation (transparency kept).
- Everything else (`webp`, `gif`, `svg`, `pdf`, documents) is copied untouched.

Expected outcome: 1.23 GB → roughly 450–600 MB. Aim for ≤ 700 MB so a month of
new uploads fits under 1 GB.

The manual equivalent, if you prefer to do it by hand:

For every referenced image: decode → resize to a **1200 px** long edge → encode
**WebP quality 78** (keep alpha for cut-outs) → upload as a **new** object name
(`...-v2.webp`) → update the referencing row → delete the old object.

Reasons for new names instead of `upsert` at the old path: the old URLs are
already cached at the CDN for up to a year after Step "What was already
changed", so overwriting in place would keep serving the old bytes.

Rules:

- One canonical size per product image. Generating extra `-thumb` files doubles
  storage for a Free-plan account; the app already scales in the widget tree.
- Never rely on Storage image transformations here — officially they are
  **Pro-plan and above** ("Image Resizing is currently enabled for Pro Plan and
  above"), and they bill per *origin image* ($5 per 1,000 above 100). On a free
  plan that is an unpredictable bill or a sudden block.
- Verify on one seller before the batch: image looks the same in
  `product_detail_screen` (zoom) and in the grid.

## Step 4 — Guardrail so it does not happen again

- Alert at 700 MB, act at 800 MB. Store size on the **organization usage page**
  (Settings → Usage), not the project page.
- Monthly: re-run section 1 of the audit and compare.
- Egress spikes usually come from one surface — check the Observability page for
  the most-requested storage paths before blaming the catalogue.

## Do not do

- No `render/image` transform URLs on the Free plan (see Step 3).
- No `upsert` in place on a path that already has a 1-year cache.
- Do not delete storage objects while the org is restricted: downloads, uploads
  and service requests answer 402, and the plan cannot be downgraded back until
  usage is under the Free tier limits for a full cycle.
