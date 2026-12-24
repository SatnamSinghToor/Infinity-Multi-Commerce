<!-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Project documentation for readme. -->

![Infinity logo](docs/readme-logo.png)

# Infinity — Multi-Vendor Marketplace

**A hyperlocal multi-vendor marketplace in one Flutter + Supabase codebase.**
Customer storefront, seller dashboard, delivery partner app and admin control room — the role of the signed-in account decides which experience opens.

[![Flutter CI/CD](https://github.com/SatnamSinghToor/Infinity-Multi-Vendor-All-In-One-Marketplace/actions/workflows/flutter-ci.yml/badge.svg?branch=main)](https://github.com/SatnamSinghToor/Infinity-Multi-Vendor-All-In-One-Marketplace/actions/workflows/flutter-ci.yml)
[![Latest release](https://img.shields.io/github/v/release/SatnamSinghToor/Infinity-Multi-Vendor-All-In-One-Marketplace?label=release)](https://github.com/SatnamSinghToor/Infinity-Multi-Vendor-All-In-One-Marketplace/releases/latest)
![Flutter 3.47+](https://img.shields.io/badge/Flutter-3.47%2B-02569B?logo=flutter&logoColor=white)
![Backend: Supabase](https://img.shields.io/badge/Backend-Supabase-3FCF8E?logo=supabase&logoColor=white)
![PRs welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

## Screenshots

![Customer home — latest catalog and brand storefront](docs/screenshots/customer-home-latest.jpg)

### Delivery partner

| | |
| --- | --- |
| ![Delivery partner dashboard](docs/screenshots/rider-dashboard.jpg) | ![Delivery partner earnings](docs/screenshots/rider-earnings.jpg) |
| **Rider dashboard** | **Earnings and performance** |
| ![My deliveries](docs/screenshots/rider-deliveries.jpg) | ![Available orders](docs/screenshots/rider-active-orders.jpg) |
| **Active deliveries** | **Available orders** |
| ![Rider profile](docs/screenshots/rider-profile.jpg) | ![Rider help and policies](docs/screenshots/rider-policies.jpg) |
| **Profile and support** | **Help and policies** |
| ![Edit rider profile](docs/screenshots/rider-edit-profile.jpg) | |
| **Edit profile** | |
| ![Rider delivery list](docs/screenshots/rider-delivery-list.jpg) | ![Rider delivery detail](docs/screenshots/rider-delivery-detail.jpg) |
| **Filtered delivery list** | **Delivery order details** |
| ![Rider earnings detail](docs/screenshots/rider-earnings-detail.jpg) | ![Rider vehicle documents](docs/screenshots/rider-vehicle-documents.jpg) |
| **Earnings summary** | **Vehicle and licence setup** |
| ![Rider KYC documents](docs/screenshots/rider-kyc.jpg) | ![Rider settings](docs/screenshots/rider-settings.jpg) |
| **KYC documents** | **Account settings** |
| ![Rider support chat](docs/screenshots/rider-support-chat.jpg) | ![Rider payouts](docs/screenshots/rider-payouts.jpg) |
| **Support chat** | **Payout requests** |

> **Project status:** `v1.0.1` · actively developed. This README describes the code in this repository. Every account starts as a customer and can apply to become a seller or delivery partner; external services (Supabase project, payment keys, push credentials) need their own configuration per environment.

## Why Infinity

- **Four roles, one app.** `RootRouter` picks the login, guest/customer, seller, delivery or admin experience from the signed-in profile — no separate apps to keep in sync.
- **Server-authoritative commerce.** Checkout calls the `place_order` PostgreSQL function after syncing the cart; the server derives final order amounts from backend data. RLS policies, `protect_order_money` and `guard_order_status_transitions` triggers guard the rest.
- **Real-time by default.** The catalogue listens to Supabase Realtime product changes, cart controls check live stock, and order/notification updates stream while the screen is open.
- **India-ready payments and operations.** Razorpay online payments, Cash on Delivery, wallet and loyalty, UPI app choices at checkout, COD collection tracking, seller KYC (PAN, GSTIN, FSSAI) and store address with map pin and delivery radius.
- **Growth and ops tooling.** Seller analytics, promotions, restock outlook, payout requests, delivery proof, risk alerts, support triage and a 30-day reliability view for admins.

## Features by role

| Experience | Highlights |
| --- | --- |
| **Guest & account** | Browse without signing in; email/mobile + password or Google sign-in; password reset; referral code at sign-up; role switch from profile |
| **Customer** | Home banners, categories, brands and deals; text/voice/photo search; cart, coupons and wishlist; Razorpay/COD/wallet checkout; live order tracking, returns, reviews and invoices; wallet, loyalty, notifications and support chat |
| **Seller** | KYC onboarding; store profile and delivery radius; catalogue with photos, variants, AI descriptions and background removal; order flow and cancellations; sales, commission and payouts; analytics, stock alerts, promotions and Seller Copilot |
| **Delivery partner** | Online/offline toggle; available and assigned deliveries; a run screen with pickup/drop stops, items, bill and cash to collect; in-app maps and Google Maps navigation; multi-stop route planning and live location sharing; slide-to-pick-up and a customer-code + photo handover that ends in an earnings receipt; per-run timeline; earnings, COD cash and payout requests |
| **Administrator** | Dashboard with today's sales and pending-work queue; banners and categories; user management; returns, issues, payouts, boosts and support chats; 30-day reliability metrics and risk alerts |

### Customer details

- **Discovery:** home banners; categories, brands, stores and deals; search by text, voice or product photo, with recent searches and spelling suggestions; personalized and buy-again shelves.
- **Product page:** variants/options, photos, reviews, store details, returnable/cancellable flags, sharing, price-drop and back-in-stock alert opt-ins.
- **Cart and wishlist:** coupons, delivery-partner tip, delivery instructions, cart search, wishlist with add-all-to-cart, scheduled reorder reminders.
- **Checkout:** saved addresses (map, current location or typed), online payment through Razorpay, Cash on Delivery and wallet balance.
- **After ordering:** order history, live tracking with rider location and call button, delivery verification code, cancellation where allowed, reorder, invoice download, returns and problem reports, product reviews and delivery-partner rating.
- **Account:** photo, addresses, wallet and transaction history, loyalty points, saved payment method labels, notification inbox and archive, theme setting, support chat, policies, account deletion.

### Seller details

- **Onboarding:** business details (PAN, GSTIN, FSSAI, bank, UPI) and KYC document uploads with verification status.
- **Store:** name, description, banner, logo, address and map pin, delivery radius.
- **Catalogue:** add and edit products with multiple photos, background removal, variants, brand and category, AI-generated descriptions; update stock, hide/show, delete, share.
- **Orders:** confirm, prepare, mark ready for pickup or cancel; search and date filters.
- **Money:** total sales, commission, net payout by period, payout requests.
- **Growth:** dashboard with weekly sales and low/sold-out stock, per-product performance, product funnel, inventory alerts, seven-day restock outlook, promotions, sponsored boost requests, Seller Copilot tips.
- **Customer care:** view returns and reviews; contact support.

### Delivery partner details

- Go online or offline; accept available deliveries.
- View pickup and drop-off details, call the customer, navigate on the in-app map or open Google Maps.
- Plan a multi-stop route; share live location during active deliveries.
- Complete deliveries with the customer code and a photo proof.
- Track earnings, COD cash collected and payout requests.
- Manage profile, vehicle details, ID and driving licence photos, password and notification settings; contact support.

### Administrator details

- **Dashboard:** product, order, seller and rider counts, today's orders and revenue, seven-day order-value chart, pending-work alerts.
- **Storefront control:** banners (upload, reorder, link targets), categories and sub-categories, and an edit mode that shows pencil controls inside the customer app.
- **Users:** view and delete accounts.
- **Operations:** return requests, order issues with refund amounts, payout approve/reject/mark paid, sponsored slot approvals, support chats.
- **Oversight:** 30-day reliability metrics and risk alert review.

## Advanced marketplace flows

| Flow | What it does |
| --- | --- |
| **Personalized discovery** | On-device ranking uses recent purchases and wishlist categories, then favors in-stock, well-rated and discounted products. No separate recommendation profile is uploaded. |
| **Live inventory refresh** | The customer catalog listens for product changes through Supabase Realtime and debounces reloads. Cart quantity controls check available stock, and the server validates stock again during checkout. |
| **Smart fulfillment** | Cart shows a rough seller ETA from store coordinates and delivery radius. Database dispatch can assign a nearby approved, online rider with a location updated in the last three minutes and fewer than three active deliveries. |
| **Delivery route planning** | Riders sequence assigned pickup and drop-off stops with a nearest-next-stop heuristic, then request a road route and per-stop ETA from the OSRM public routing service. It needs location permission, usable coordinates and network access. |
| **Delivery proof** | An order moving to out-for-delivery receives a short customer verification code. The rider uploads a proof photo and submits the code; a database function records the proof and marks the order delivered in one guarded operation. Proof media lives in the private `delivery-proofs` bucket. |
| **Seller growth analytics** | Reports product views, cart additions, order count, units sold, revenue and view-to-order conversion for the last 30 days from allow-listed first-party events. |
| **Demand and inventory guidance** | Low-stock and near-expiry alerts plus a seven-day restock estimate from the last eight weeks of sales grouped by weekday — a simple historical average, not a seasonal forecast. |
| **Seller promotions** | Sellers create and manage product discounts; a database trigger checks product ownership and synchronizes the discount price, preserving the previous value when the promotion is turned off. |
| **Loyalty rewards** | Delivered orders earn one point per ₹100 of order value. Customers redeem in 100-point steps; 100 points converts to ₹10 of wallet credit, recorded in the wallet ledger. |
| **Seller Copilot** | Rules-based dashboard guidance that points sellers to sold-out or low-stock listings and highlights low review averages — not a generative AI service. |
| **Scheduled reorders** | Customers save the current cart as a weekly, fortnightly or monthly reminder; the reminder restores available products to the cart and the customer confirms every purchase. |
| **Store trust signals** | Product detail can show platform approval and the store rating when those public store fields are available. |
| **Support quick help & triage** | Common tracking, cancellation, return and payment questions get local guidance alongside human support chat. New order issues are categorized and assigned a priority with a 30-minute, four-hour or 24-hour target response window. |
| **Admin reliability & risk review** | A protected admin view summarizes the last 30 days of orders, delivery success and cancellation rates, median order-to-delivery time, open orders older than two hours and open issues. Database rules create review alerts for repeated return/issue claims and COD cancellation patterns — prompts for review, not automated findings of fraud. |

## Architecture

**Flutter UI → Provider state → app services → Supabase APIs → PostgreSQL**

```mermaid
flowchart LR
  UI["Flutter UI<br/>lib/screens · lib/widgets"] --> P["Provider state<br/>lib/providers"]
  P --> S["App services<br/>lib/services"]
  S --> SB["Supabase<br/>Auth · Data API · Realtime · Storage · Edge Functions"]
  SB --> PG[("PostgreSQL<br/>RLS · SQL functions · triggers")]
```

The UI and backend are separated by three client layers:

1. **Presentation:** screens and reusable widgets in `lib/screens/` and `lib/widgets/`. `RootRouter` selects the login, guest/customer, seller, delivery or admin root experience.
2. **Application state:** `ChangeNotifier` providers in `lib/providers/` load and update shared data — authentication/profile, products, cart, orders, wishlist, notifications, wallet and delivery ETA.
3. **Integration services:** `lib/services/` wraps Supabase access and integrations such as payments, push, location, geocoding, voice and visual search, analytics and invoices. Providers are registered in `lib/main.dart`.

The backend path:

- **Supabase Auth** supplies user identity and sessions.
- **PostgreSQL and the Supabase Data API** hold marketplace records (`profiles`, `products`, `stores`, `cart_items`, `orders`, `reorder_schedules`, `wishlist_items`, `notifications`, `wallet_transactions` and more).
- **RLS policies and SQL functions** provide database-side access rules and business operations. Checkout calls the `place_order` database function after syncing the cart; the server derives the final order amounts from backend data.
- **Realtime** is used for selected order and notification updates.
- **Storage** is used for account and marketplace media/documents where buckets and policies are configured.
- **Supabase Edge Functions** handle server-side or external-service work: Razorpay order creation/payment recovery, push delivery, phone login, admin user deletion and AI-assisted product descriptions.

### Checkout and payment sequence

1. The client syncs the signed-in user's cart to Supabase.
2. For Razorpay, the client requests an order from `create-razorpay-order`; the function derives the amount from backend cart data.
3. The app verifies the successful callback through `verify-razorpay-payment`, or asks `claim-razorpay-payment` to recover a captured payment after an error. The `razorpay-webhook` function records captured payments independently.
4. The client calls PostgreSQL's `place_order` function, which applies server-side order rules and returns the placed order records.

## Tech stack

| Layer | Tools |
| --- | --- |
| App | Flutter, Dart, Provider (`ChangeNotifier`) |
| Backend | Supabase — Auth, PostgreSQL with RLS, Realtime, Storage, Edge Functions (Deno) |
| Payments | Razorpay payment SDK and webhook/verification functions |
| Messaging | Firebase Cloud Messaging, `flutter_local_notifications` |
| Maps & routing | `flutter_map`, OpenStreetMap, `geolocator`, OSRM public routing |
| On-device ML | Google ML Kit (subject segmentation, image labeling, text recognition), speech recognition and TTS |

## Getting started

**Requirements:** Flutter 3.47+ with Dart 3.13+ (see `pubspec.yaml`), plus the platform toolchain for the device you want to run — Android, iOS, Web or Windows.

```bash
git clone https://github.com/SatnamSinghToor/Infinity-Multi-Vendor-All-In-One-Marketplace.git
cd Infinity-Multi-Vendor-All-In-One-Marketplace
flutter pub get
flutter run
```

The client reads its Supabase project values from `lib/services/supabase_service.dart`, or from dart-defines when given:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://your-project.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=your-anon-key \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=your-web-client-id
```

The anon key is public by design; row-level security protects the data. Point the app at your intended development project before running against another backend. Privileged credentials (Razorpay, Firebase service account, AI provider keys) belong in Supabase function secrets, never in the app.

## Backend and deployment

The versioned database chain under `supabase/migrations/` contains the historical migrations restored from the connected Supabase project's migration ledger, a baseline that fills in the tables that chain assumed, plus tracked migrations for phone login, scheduled reorders, marketplace operations, delivery proof, loyalty, promotions, support triage, reliability metrics, risk alerts, order-status guarding and login rate limiting.

- **Replay the chain locally** against a scratch Postgres 15+ (it wipes the `public` schema — never point it at a real project):

  ```bash
  DATABASE_URL=postgres://postgres:postgres@localhost:5432/postgres \
    supabase/tools/check_migrations.sh
  ```

- **Edge Functions** live in `supabase/functions/`: `create-razorpay-order`, `verify-razorpay-payment`, `claim-razorpay-payment`, `razorpay-webhook`, `phone-login`, `admin-delete-user`, `send-push` and `generate-product-description`.
- **Other setup** depends on project configuration: RLS policies, Realtime publication membership, Storage buckets, Firebase messaging and payment-provider keys. See [DEPLOYMENT.md](DEPLOYMENT.md) and [DATABASE.md](DATABASE.md) for details.

The standalone `supabase/*.sql` files remain available for specific manual or remediation workflows; use the versioned migration chain for normal fresh-database setup and deployment.

## Releases

[`.github/workflows/release.yml`](.github/workflows/release.yml) builds every target and publishes them as one GitHub Release: Android APK and App Bundle, an unsigned iOS IPA, a portable Windows x64 zip and the web bundle. Start it by pushing a tag or from **Actions → Release → Run workflow** with a version number; the tag is created for you in that case. Each file is named `infinity-<version>-<platform>.*` and stamped with the run number as its build number.

Signing notes: Android uses the release keystore when the `ANDROID_*` secrets are set, otherwise the build is debug-signed and the release notes say so. iOS is built with `--no-codesign` and must be re-signed with Xcode, AltStore or an MDM. Windows is not code-signed.

## Repository map

| Path | Responsibility |
| --- | --- |
| `lib/main.dart` | Flutter startup, global providers, theme and route registration |
| `lib/screens/` | Customer, seller, delivery, admin and authentication screens |
| `lib/providers/` | Shared state and Supabase synchronization |
| `lib/services/` | Backend and external/device integrations |
| `lib/models/` | Typed application models |
| `supabase/functions/` | Checked-in Deno Edge Function sources |
| `supabase/*.sql`, `supabase/migrations/` | Database setup/remediation scripts and tracked migrations |
| `test/`, `supabase/tests/` | Flutter unit and widget tests; SQL tests run against the replayed migration chain |
| `docs/` | Documentation site, screenshots and database notes |
| `android/`, `ios/`, `web/`, `windows/` | Platform runners and configuration |

## Documentation

- [Architecture deep dive](ARCHITECTURE.md)
- [Database reference](DATABASE.md)
- [API reference](API.md)
- [Deployment guide](DEPLOYMENT.md)
- [Contributing guide](CONTRIBUTING.md)
- [Security policy](SECURITY.md)
- [Changelog](CHANGELOG.md)

Some detailed reference and deployment documents may describe additional dashboard configuration or older function workflows. Check the checked-in client and function sources when they differ.

## Contributing

Contributions are welcome — bug reports, fixes, docs and feature ideas. Read [CONTRIBUTING.md](CONTRIBUTING.md) first, then open an issue or a pull request. For security issues, follow [SECURITY.md](SECURITY.md) instead of filing a public issue.

If Infinity is useful to you, a **star** helps other developers find it.
