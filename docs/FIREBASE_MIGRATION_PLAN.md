<!-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-21T07:10:00Z | Description: Phase-wise plan for moving the backend from Supabase (Postgres) to Firebase. -->

# Supabase → Firebase: migration plan

> **Status: plan only.** Nothing in this document has been executed. Today's
> outage was a project-level REST/Auth problem, not a Supabase platform outage
> (`status.supabase.com` was green the whole time), so restarting the project is
> still the cheap fix and the plan below is a decision, not a rescue.

---

## 1. What is actually in the system today

Measured against the live project (`rtceqrzicxrxaajfrerl`) and this repo:

| Backend thing | Count | Where it hurts on Firebase |
|---|---|---|
| Postgres tables | **80** | each table becomes 1+ collections + denormalised copies |
| SQL functions / RPCs | **251** | Cloud Functions (callable v2) + Firestore transactions |
| RLS policies | **168** | Security Rules rewrite (rules are per-collection, not per-row policy) |
| Triggers | **70** | Firestore triggers / callable functions, and they are not atomic with the write |
| Foreign keys (joins) | **124** | no joins in Firestore → duplicated fields + fan-out writes |
| Storage objects | **6,982** | Storage buckets + path/signed-URL rewrite |
| Products / Orders | 952 / 71 | small today, but the *shape* of the queries is what matters |

App side (what must be re-pointed):

| App thing | Count |
|---|---|
| Screens | 38 |
| Files importing `SupabaseService` | 72 |
| Tables read/written directly from Dart | 42 |
| Realtime `.stream()` subscriptions | 12 |
| RPC calls (`browse_products`, `search_products`, `payout_balance`, `seller_growth_analytics`, `delete_my_account`) | 5 |

The catalogue is the hard part: `browse_products` does **filtering + sorting +
sub-category recursion + brand facets + pagination + total count** in one SQL
call. In Firestore that is not one call — it is composite indexes, cursor
pagination, `count()` aggregation and a separate search engine.

---

## 2. Target architecture on Firebase

| Need | Firebase piece | Replaces |
|---|---|---|
| Identity, Google sign-in | **Firebase Auth** + custom claims (`role`, `sellerId`, `storeId`) | Supabase Auth + `profiles.role` |
| Catalogue, orders, sellers, delivery | **Firestore** (Native mode) | Postgres `public` schema |
| Business logic, transactions, aggregates | **Cloud Functions v2** (callable + Firestore triggers + scheduled) | 251 SQL functions + 70 triggers |
| Images, documents, proofs | **Cloud Storage** | `storage.buckets` (product-images, avatars, …) |
| Push | **FCM** | `device_tokens` + push service |
| Search and facets | **Typesense / Algolia** (Algolia extension or self-hosted Typesense) | `search_products`, `search_tsv` |
| Reporting, payouts, growth | **BigQuery** (Firestore→BigQuery export) + scheduled Functions | `seller_growth_analytics`, `payout_balance` |
| Crash/analytics | **Crashlytics + Analytics** | `app_errors`, `app_events` tables |
| Config/flags | **Remote Config** | `platform_config` table |

---

## 3. Data model mapping (the decision-heavy part)

Firestore has no joins, so every "read a product with its category and store"
becomes a **denormalised document**. Writes that change a category name must
fan out to every product in it — do that in a Function, not in the app.

### 3.1 Reads (denormalised copies, written by Functions)

```text
products/{productId}
  name, brand, unit, price, mrp, discountPercent, rating, ratingCount,
  stock, inStock, isVeg, imageUrl, imageUrls[], aboutHighlights[],
  categoryId, categoryName, storeId, storeName, sellerId,
  brands[]            // for array-contains facets
  search: { nameLower, tokens[] }   // mirrors only; real search lives in Typesense
  isActive, createdAt, updatedAt, popularity

categories/{categoryId}
  name, slug, parentId, sortOrder, isActive, imageUrl, iconUrl, childIds[]

stores/{storeId}        name, logo, banner, city, pincode, isOpen, rating, ownerId
banners/{bannerId}      sortOrder, imageUrl, linkType, linkId, isActive, colors
```

### 3.2 Per-user subcollections (cheap rules, cheap reads)

```text
users/{uid}                                  profile mirror, role, walletBalance
users/{uid}/addresses/{addressId}
users/{uid}/wishlist/{productId}
users/{uid}/cart/{productId}                 qty, variantId, priceAtAdd
users/{uid}/notifications/{id}
users/{uid}/payment_methods/{id}
```

### 3.3 Orders (top-level, with items as a subcollection)

```text
orders/{orderId}      customerId, sellerId, storeId, status, totals, couponCode,
                      paymentMode, addressSnapshot{}, createdAt, deliveredAt,
                      itemCount, ratingGiven
orders/{orderId}/items/{itemId}   productId, name, unit, qty, price, mrp, imageUrl
orders/{orderId}/events/{eventId} status, at, by, note      (order_status_events)
```

Keep **address and product snapshots inside the order** — an order must never
change because a seller edited a product later. Postgres got that from FKs +
`order_items` copies; here it must be explicit.

### 3.4 Reviews and ratings

```text
products/{productId}/reviews/{uid}_{orderId}   rating, comment, imageUrl, at
```
A Function on create/update/delete recomputes `products/{id}.rating` and
`ratingCount` inside a transaction. This is the Firebase version of the
`trg_sync_product_rating` trigger we added today.

### 3.5 Delivery, payouts, admin

```text
delivery_runs/{runId}            partnerId, status, startedAt, stopsCount
delivery_runs/{runId}/stops/{id} orderId, sequence, status, proofUrl, at
sellers/{sellerId}               kyc, approved, payoutBalance, settledUpTo
payout_requests/{id}             sellerId, amount, status, decidedBy, at
wallet_ledger/{entryId}          uid, delta, reason, orderId, at   (append-only)
```

`payout_balance`, `seller_growth_analytics` and every "sum over orders" report
move to **BigQuery** (or a nightly aggregation Function writing a
`seller_stats/{sellerId}` doc). Do not `sum()` over collections on demand.

---

## 4. The five genuinely hard problems

1. **Catalogue browse.** One SQL call becomes: composite index per
   (category, sort) pair, `startAfter` cursor pagination, `count()` for the
   total, `array-contains` for at most **one** facet array per query. Brand
   facets must be either pre-computed counts or a separate query per brand.
   *Mitigation:* define a fixed, small set of sort orders (relevance, price low,
   price high, rating, discount) and create an index per (categoryId, sortKey).
2. **Full-text search.** Firestore has no substring search. *Mitigation:*
   Typesense/Algolia synced by a Function (or the official Algolia extension).
   The app's search screen calls a callable Function, not Firestore.
3. **Place order (money + stock + coupon).** Must be one Firestore transaction
   inside a callable Function: read stock, decrement, validate coupon usage,
   write order + items + ledger. Firestore transactions have a **10s / 500-doc**
   budget and hot-document contention on popular products. *Mitigation:*
   idempotency key per attempt, stock kept in a separate `stock/{productId}`
   doc, and a queue (Tasks) for anything slow (invoices, notifications).
4. **Rules vs RLS.** 168 policies become per-collection rules; role checks move
   to custom claims because rules cannot join to `profiles`. Admin-only and
   seller-owned reads need `claims.role == 'seller' && resource.data.sellerId ==
   claims.sellerId`. *Mitigation:* write rules from a single helper module and
   unit-test them with the emulator — this is where silent data leaks happen.
5. **Realtime.** 12 `.stream()` calls → `snapshots()` listeners. Cost is per
   document read on every change, and listeners re-bill on reconnect.
   *Mitigation:* listen to narrow queries (one order, one user), never to the
   whole `products` collection except on the home screen with a limit.

---

## 5. Phases, effort and exit criteria

| Phase | Work | Effort | Exit criteria |
|---|---|---|---|
| **0** | Restart/repair Supabase, confirm the outage is project-level | hours | app loads products again; no code change |
| **1** | Firebase project, Auth (email + Google), custom-claims Function, App Check, emulator suite | 3–4 days | a test user signs in and gets `role` claim |
| **2** | Data layer abstraction in the app (`ProductRepository`, etc.) with `SupabaseSource` behind it | 3–4 days | app still 100% Supabase, but no screen touches the client directly |
| **3** | Catalogue: Firestore model + sync Function + composite indexes; `FirebaseSource` read path behind Remote Config flag | 6–8 days | product grid, category screen, search-by-facet work on Firebase for one flagged cohort |
| **4** | User state: cart, wishlist, addresses, notifications (read + write) | 4–5 days | cart round-trips on Firebase with rules tests |
| **5** | Orders: place order transaction, status events, reviews → rating aggregate, delivery runs | 8–10 days | one real order placed, delivered, rated on Firebase; totals match Supabase |
| **6** | Seller / delivery / admin surfaces + BigQuery reporting + payouts | 6–8 days | seller dashboard and payout balance match SQL numbers to the rupee |
| **7** | Storage migration (6,982 objects) + signed URLs + FCM tokens | 2–3 days | every image in the app resolves from the new bucket |
| **8** | Cutover: freeze writes, final sync, flip flag, 2-week read-only rollback window | 3–5 days | zero data loss in the reconciliation report |

**Total: ~6–8 weeks of focused work** (one full-time developer), of which the
risky half is phases 3 and 5. The app is 38 screens and 72 files deep in
Supabase, so phase 2 is not optional — without it every later phase touches
screens.

---

## 6. Cost shape (verify against current pricing before deciding)

Firestore bills per operation, Postgres bills per hour. Rough shape:

- Firestore (us-central1 list): ~$0.06 / 100k doc reads, ~$0.18 / 100k writes,
  ~$0.18/GiB/month stored. Verify — prices and regions differ.
- A customer who opens home and scrolls two shelves reads ~60–100 product docs,
  plus category/banner docs. 10k daily users ≈ 1M reads/day ≈ **$0.60/day** in
  reads alone, before search, listeners and functions.
- Supabase today: one flat project price regardless of how much the catalogue is
  browsed.
- Functions invocations, Storage egress and Typesense/Algolia are extra line
  items that Postgres did for free (`search_products`, `payout_balance`).

Firebase is cheaper when reads are few and per-user (chat, feeds of one user).
It is *more* expensive for exactly this app's pattern: a shared, sorted,
filtered catalogue read by everyone.

---

## 7. Risks and how this plan handles them

| Risk | Mitigation |
|---|---|
| Rules leak data | rules unit tests in the emulator, deny-by-default, audit before launch |
| Stock oversell under contention | stock doc + transaction + idempotency key + reconciliation job |
| Search regressions | Typesense from day one, golden-query test list replayed before cutover |
| Cost surprise | budget alerts, per-screen read budgeting, `count()` instead of fetching docs |
| Vendor lock-in the other way | phase 2's repository layer keeps the option to swap again cheaply |
| Long migration freezes the product | dual-run behind a Remote Config flag, cohort-first rollout, 2-week rollback window |

---

## 8. Alternatives, cheapest first

1. **Restart Supabase** (minutes) — fixes today's problem.
2. **Swap the Postgres provider, keep the schema** (Neon / RDS / self-hosted /
   Supabase self-hosted): SQL, 251 functions, 168 policies, 70 triggers, 124 FKs
   stay. Only connection string, auth and storage adapters change. **1–2 days.**
3. **Thin API in front of Postgres** (Cloud Run / Functions → pooler): removes
   the dependency on PostgREST specifically, keeps SQL. **3–5 days.**
4. **Full Firebase migration** — this document. **6–8 weeks**, and it moves the
   catalogue's cheapest query onto the most expensive storage model for it.

---

## 9. Decision checklist

Migrate to Firebase only if **all** of these are true:

- [ ] Supabase's project-level unreliability repeats after a restart and support
      cannot explain it.
- [ ] You want Firebase's other products (Crashlytics, Analytics, Remote Config,
      A/B) badly enough to pay for the move.
- [ ] You accept re-implementing search with Typesense/Algolia.
- [ ] You accept per-read billing for a catalogue that everyone browses.
- [ ] 6–8 weeks of feature freeze is acceptable.

If any box is unchecked, option 2 or 3 above gets 90% of the benefit for days of
work instead of weeks.

---

## 10. If we go ahead: first ten tasks

1. `flutterfire configure` + `google-services.json` / `GoogleService-Info.plist`
   (needs your Firebase project — I cannot create one for you).
2. Firebase Auth: email + Google, custom claims Function, `AuthProvider` rewrite.
3. Repository interfaces under `lib/data/` (`ProductRepository`,
   `OrderRepository`, `UserRepository`) with the Supabase implementations moved
   behind them unchanged.
4. Firestore model + converters for product/category/store/banner.
5. Sync Function: Postgres → Firestore (poll or Supabase webhook → Pub/Sub).
6. Composite indexes for the five sort orders; cursor pagination in
   `ProductRepository`.
7. Typesense collection + indexing Function + search callable.
8. Rules module + emulator tests for products/orders/user state.
9. Place-order callable Function with transaction + idempotency, shadow-run
   against Supabase for a week.
10. Cutover script + reconciliation report (row count, order totals, stock).
