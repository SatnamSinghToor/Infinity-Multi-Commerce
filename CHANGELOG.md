<!-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Project documentation for changelog. -->

# Changelog

All notable changes to Infinity.

---

## [Unreleased] - 2026-12-20

### Added
- Rider run flow as its own screens, matching the delivery journey: a run
  screen with pickup/drop stops, items, bill, cash to collect, customer call,
  navigation and a mini timeline; a full order timeline; and an earnings
  credited screen that shows the fee, the tip and the COD cash carried.
- `SlideToConfirm` control, used for "Slide to mark picked up" and "Slide to
  verify delivery" so a hand-off can't be closed by a stray tap.
- Delivery OTP screen: six segmented code boxes filled from the customer's
  order screen, a required handover photo, typed failures (wrong code, missing
  photo, run no longer active) and a retry path. It replaces the bare dialog and
  still closes the run through `complete_delivery_with_proof`.
- `public.order_status_events` with its trigger and RLS: every status an order
  moves through is stamped by the database, so both timelines show real times
  instead of a guess.
- First-run "Set your delivery location" screen for customers: detect the
  current position, drop a pin on the map, or skip and set it later.
- Full-screen address chooser with an "Address applied" confirmation, reached
  from the cart's Change action. Saved addresses, current location, map pin and
  manual form all live in one place now.

### Changed
- Delivery dashboard and My Deliveries open the shared run screen instead of
  carrying their own "start" / "delivered" buttons; closing a run now ends in
  the earnings receipt.
- Typography tightened to one scale. `w700`/`w800`/`bold` (58 places across 26
  files) became `w600`, the heaviest weight the design system defines, so
  emphasis now comes from size and colour instead of extra bold. Oversized text
  came down: hero figures cap at 28 (was 30–34), dashboard figures sit at 20,
  money totals at 22, and avatar initials now fit their circles (80 → 44,
  64 → 40, 38 → 30, 30 → 24). The scale is written down in `AppType`, with a
  `stat` style for the three-to-a-row figures.
- Orange is now a light surface everywhere, so everything written on it is
  white: `AppTokens.onPrimary` / `AppConstants.onPrimaryColor` hold that ink,
  the color scheme hands it to Material (buttons, FAB, pickers, chips) and the
  shared button style prints white on orange instead of the body colour. The
  one place that drew dark initials on an orange avatar, and the chat bubble
  label, follow the same rule.

## [1.0.1] - 2026-12-03

### Fixed
- Admin batch background remover failed on every product with
  `invalid input syntax for type uuid: "bg-removed"` (Storage 400). The
  bucket's "own folder" policies cast the first path folder to uuid before
  checking `is_admin()`, so any non-uuid folder aborted the upload. Cutouts
  are now written under the admin's own folder
  (`product-images/<admin-id>/bg-removed/<product-id>.png`), and a migration
  rewrites the 13 affected storage policies (avatars, product-images,
  seller-documents, delivery-documents) to compare the folder as text.

### Changed
- Admin home rebuilt as a marketplace control room: today's sales, orders,
  average basket and cancellation rate against yesterday; the live order
  pipeline with riders online; a "needs your action" queue (seller and rider
  applications, payouts, stuck orders, issues, returns, support, out-of-stock,
  boosts); seven-day sales against the week before; customers / sellers /
  riders / products; top sellers this week; recent orders; and a management
  grid that reaches every admin screen. All figures come from the database —
  no placeholder trends.
- CI runs each commit once (push runs only on main; PRs run their own);
  the release APK/AAB and iOS builds are opt-in from "Run workflow" or
  built by tags. A superseded run is cancelled.

### Added
- Approvals screen for seller and rider onboarding: pending / approved /
  rejected lists, application details, uploaded KYC documents (viewed through
  signed URLs), per-document verify / reject, and approve / reject / suspend /
  reopen with a recorded reason. Approving a seller also switches their store
  on for customers.

### Deployed
- The live Supabase project now runs the 1.0.0 database hardening
  (order-status transition guard, order money/tip lock, cart unique key,
  login rate-limit table) and the rate-limited `phone-login` edge function
  (8 attempts per number, 40 per IP, per 15 minutes).

## [1.0.0] - 2026-01-15

### Added
- Initial release of Infinity multi-role marketplace
- Customer app: Home, Categories, Cart, Profile, Orders, Wallet, Wishlist
- Seller dashboard: Products, Orders, Earnings, Store Profile, AI descriptions
- Delivery partner dashboard: Runs, Navigation, Earnings, Performance
- Admin dashboard: Platform stats, User management, Category editor, Store editor
- Supabase backend with RLS, Realtime, Edge Functions
- Razorpay integration for online payments
- Firebase FCM push notifications with loud channel
- AI product description generator (700-1500 words, structured)
- Voice search + Visual search (ML Kit)
- Multi-language support (English, gen-l10n)

### Security
- Server-side order pricing via `place_order()` RPC
- `protect_profile_role()` trigger prevents admin self-promotion
- `protect_order_money()` trigger prevents customer amount tampering
- Verified payments table for Razorpay signature validation
- Rate limiting on AI endpoint

### Fixed (review pass before tagging)
- The app compiles again: restored `add_product_screen.dart`, fixed the seller
  sign-up and admin-order call sites, Android `MainActivity`, duplicate Gradle
  config and the iOS `Info.plist`.
- 51 migrations that had literal `\n` sequences instead of newlines are plain
  SQL again; the chain now replays from an empty database.
- Razorpay: a payment result can no longer complete the checkout `Completer`
  twice; the timeout is 15 minutes; the webhook records the paying user.
- Cart upsert has the unique key it was relying on.
- `protect_order_money()` in the migration chain now matches the live
  project (tip is locked; server-side reversals bypass).

### Security (review pass before tagging)
- Order status transitions are enforced per role by a database trigger
  (`guard_order_status_transitions`); previously any party to an order could
  set any status.
- The signed-in session is stored in the platform keystore
  (`flutter_secure_storage`) instead of shared preferences.
- `phone-login` is rate limited per phone and per IP and takes the same time
  for unknown numbers as for wrong passwords.
- Push-notification permission is requested after sign-in, not at launch.

### Added (review pass before tagging)
- `Release` workflow: one GitHub Release with Android APK/AAB, unsigned iOS
  IPA, Windows x64 zip and the web bundle, from a `v*` tag or by hand.

### Changed (review pass before tagging)
- Delivery pricing is read from `platform_config` everywhere (database,
  `create-razorpay-order`, app) instead of three hard-coded copies.
- The product catalogue loads in pages with an upper bound and the realtime
  channel only reacts to changes, instead of reloading everything.
- Supabase URL/anon key and the Google server client id can be given as
  `--dart-define`s; `SupabaseService.client` is injectable in tests.
- Dropped unused `cupertino_icons`, `firebase_auth`, `cloud_firestore`;
  `flutter_lints` 5 with `unawaited_futures` on.
- CI replays the migration chain (`database` job) and stamps release builds
  with the run number.

---

## Planned
- Dark mode rollout (complete token migration)
- Hindi & regional language support
- PWA web build with service worker
- Meilisearch for product search
- Seller analytics dashboard
- Delivery partner route optimization
- Automated testing pipeline

---

## Versioning

- `pubspec.yaml`: `version: 1.0.1+2` (build number increments per release)
- Git tags: `v1.0.0`, `v1.0.1`, etc.
- Supabase migrations: additive only, versioned by timestamp
- Edge functions: deployed independently, backward compatible
