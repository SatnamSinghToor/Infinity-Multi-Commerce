// Infinity Store — Firebase Cloud Functions (v2, region asia-south1).
//
// A single callable router (`api`) replaces the Supabase RPCs and edge
// functions:
//   { kind: 'rpc',    name: 'place_order', params: {...} }
//   { kind: 'invoke', name: 'create-razorpay-order', body: {...} }
// Plus two HTTPS/Firestore triggers: `razorpayWebhook` and `onNotificationCreated`.

import { onCall, onRequest, HttpsError } from "firebase-functions/v2/https";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { setGlobalOptions } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import { createHmac, timingSafeEqual } from "node:crypto";

admin.initializeApp();
const db = admin.firestore();

const REGION = "asia-south1";
setGlobalOptions({ region: REGION, maxInstances: 20 });

const RAZORPAY_KEY_ID = process.env.RAZORPAY_KEY_ID ?? "";
const RAZORPAY_KEY_SECRET = process.env.RAZORPAY_KEY_SECRET ?? "";
const RAZORPAY_WEBHOOK_SECRET = process.env.RAZORPAY_WEBHOOK_SECRET ?? "";
const FIREBASE_API_KEY =
  process.env.FIREBASE_API_KEY ?? "AIzaSyA23xU9qTg8Ln1_BOWiKFlbJvs-7TX99Xo";

const FREE_DELIVERY_THRESHOLD = 299;
const BASE_DELIVERY_FEE = 29;
const MAX_TIP = 500;
const ACTIVE_ORDER_STATUSES = [
  "pending",
  "confirmed",
  "accepted",
  "preparing",
  "ready",
  "out_for_delivery",
  "picked_up",
];

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

const ts = () => new Date().toISOString();
const num = (v: unknown, fallback = 0): number => {
  const n = Number(v);
  return Number.isFinite(n) ? n : fallback;
};
const round2 = (n: number) => Math.round(n * 100) / 100;
const uuidRe =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function fail(code: any, message: string): never {
  throw new HttpsError(code, message, { message });
}

function failInvoke(code: any, error: string, message?: string): never {
  throw new HttpsError(code, message ?? error, { error });
}

function docRow(snap: admin.firestore.DocumentSnapshot): any {
  return { id: snap.id, ...(snap.data() ?? {}) };
}

async function byId(col: string, id: string): Promise<any | null> {
  if (!id) return null;
  const snap = await db.collection(col).doc(id).get();
  return snap.exists ? docRow(snap) : null;
}

async function where(col: string, field: string, value: any): Promise<any[]> {
  const snap = await db.collection(col).where(field, "==", value).get();
  return snap.docs.map(docRow);
}

async function addRow(col: string, data: Record<string, any>): Promise<string> {
  const ref = db.collection(col).doc();
  await ref.set({ id: ref.id, created_at: ts(), ...data });
  return ref.id;
}

async function loadTable(col: string): Promise<any[]> {
  const snap = await db.collection(col).get();
  return snap.docs.map(docRow);
}

function normDate(value: any): number {
  if (!value) return 0;
  if (value instanceof admin.firestore.Timestamp) return value.toMillis();
  const t = new Date(value).getTime();
  return Number.isFinite(t) ? t : 0;
}

async function walletBalance(uid: string): Promise<number> {
  const txns = await where("wallet_transactions", "user_id", uid);
  return round2(
    txns.reduce((sum, t) => sum + (t.type === "CREDIT" ? num(t.amount) : -num(t.amount)), 0),
  );
}

function razorpayAuth(): string {
  return Buffer.from(`${RAZORPAY_KEY_ID}:${RAZORPAY_KEY_SECRET}`).toString("base64");
}

function hmcEqual(expected: string, received: string): boolean {
  const a = Buffer.from(expected);
  const b = Buffer.from(received);
  if (a.length !== b.length) return false;
  return timingSafeEqual(a, b);
}

const PRODUCT_KEYS = [
  "id",
  "name",
  "description",
  "original_price",
  "price",
  "image_url",
  "image_urls",
  "unit",
  "rating",
  "is_veg",
  "stock",
  "seller_id",
  "brand",
  "about_highlights",
];

type Catalog = {
  products: any[];
  categories: Map<string, any>;
  sellers: Map<string, any>;
};

async function loadCatalog(): Promise<Catalog> {
  const [products, categories, profiles, stores] = await Promise.all([
    loadTable("products"),
    loadTable("categories"),
    loadTable("profiles"),
    loadTable("stores").catch(() => [] as any[]),
  ]);
  const catMap = new Map(categories.map((c) => [String(c.id), c]));
  const sellerMap = new Map<string, any>();
  for (const p of profiles) sellerMap.set(String(p.id), p);
  for (const s of stores) sellerMap.set(String(s.seller_id ?? s.id), { ...sellerMap.get(String(s.seller_id ?? s.id)), ...s });
  return { products, categories: catMap, sellers: sellerMap };
}

function categoryTree(catMap: Map<string, any>, rootId: string): Set<string> {
  const out = new Set<string>([rootId]);
  let changed = true;
  while (changed) {
    changed = false;
    for (const [id, cat] of catMap) {
      if (!out.has(id) && cat.parent_id && out.has(String(cat.parent_id))) {
        out.add(id);
        changed = true;
      }
    }
  }
  return out;
}

function productRow(p: any, catMap: Map<string, any>, sellers: Map<string, any>): any {
  const base = num(p.price);
  const discounted = p.discount_price != null && num(p.discount_price) > 0 ? num(p.discount_price) : base;
  const cat = catMap.get(String(p.category_id));
  const seller = sellers.get(String(p.seller_id));
  const row: any = {};
  for (const key of PRODUCT_KEYS) row[key] = p[key] ?? null;
  row.original_price = base;
  row.price = discounted;
  row.rating = num(p.rating);
  row.category_name = cat?.name ?? "";
  row.store_name = seller?.store_name ?? seller?.business_name ?? seller?.full_name ?? "";
  row.total_count = 0;
  return row;
}

function applyCatalogFilters(
  cat: Catalog,
  opts: {
    categoryIds?: Set<string> | null;
    brands?: string[] | null;
    sellerId?: string | null;
    offersOnly?: boolean;
    inStockOnly?: boolean;
    minPrice?: number | null;
    maxPrice?: number | null;
    minRating?: number | null;
    tokens?: string[];
  },
): any[] {
  const out: any[] = [];
  for (const p of cat.products) {
    if (p.is_active === false) continue;
    if (opts.sellerId && String(p.seller_id) !== String(opts.sellerId)) continue;
    if (opts.categoryIds && !opts.categoryIds.has(String(p.category_id))) continue;
    if (opts.brands && opts.brands.length > 0 && !opts.brands.includes(String(p.brand ?? ""))) continue;
    const base = num(p.price);
    const price = p.discount_price != null && num(p.discount_price) > 0 ? num(p.discount_price) : base;
    if (opts.offersOnly && !(price < base)) continue;
    if (opts.inStockOnly && p.stock != null && num(p.stock) <= 0) continue;
    if (opts.minPrice != null && price < opts.minPrice) continue;
    if (opts.maxPrice != null && price > opts.maxPrice) continue;
    if (opts.minRating != null && num(p.rating) < opts.minRating) continue;
    const row = productRow(p, cat.categories, cat.sellers);
    if (opts.tokens && opts.tokens.length > 0) {
      const hay = `${p.name ?? ""} ${p.brand ?? ""} ${p.unit ?? ""} ${p.description ?? ""} ${row.category_name} ${row.store_name}`.toLowerCase();
      if (!opts.tokens.every((t) => hay.includes(t))) continue;
    }
    out.push(row);
  }
  return out;
}

function sortCatalog(rows: any[], sort: string, tokens?: string[]) {
  const rating = (r: any) => num(r.rating);
  const price = (r: any) => num(r.price);
  const isOffer = (r: any) => price(r) < num(r.original_price);
  if (sort === "price_low" || sort === "price_asc") rows.sort((a, b) => price(a) - price(b));
  else if (sort === "price_high" || sort === "price_desc") rows.sort((a, b) => price(b) - price(a));
  else if (sort === "rating") rows.sort((a, b) => rating(b) - rating(a));
  else if (sort === "newest") rows.sort((a, b) => normDate(b.created_at) - normDate(a.created_at));
  else if (sort === "name") rows.sort((a, b) => String(a.name ?? "").localeCompare(String(b.name ?? "")));
  else if (tokens && tokens.length > 0) {
    const score = (r: any) => {
      const name = String(r.name ?? "").toLowerCase();
      let s = 0;
      for (const t of tokens) {
        if (name === t) s += 100;
        else if (name.startsWith(t)) s += 50;
        else if (name.includes(t)) s += 20;
        if (String(r.brand ?? "").toLowerCase().includes(t)) s += 10;
      }
      return s;
    };
    rows.sort((a, b) => score(b) - score(a) || rating(b) - rating(a));
  } else {
    rows.sort(
      (a, b) =>
        Number(isOffer(b)) - Number(isOffer(a)) ||
        rating(b) - rating(a) ||
        String(a.name ?? "").localeCompare(String(b.name ?? "")),
    );
  }
}

function paged(rows: any[], page: number, pageSize: number) {
  const size = Math.max(1, Math.min(100, pageSize || 24));
  const current = Math.max(1, page || 1);
  const total = rows.length;
  const start = (current - 1) * size;
  return rows.slice(start, start + size).map((r) => ({ ...r, total_count: total }));
}

// ---------------------------------------------------------------------------
// RPC handlers
// ---------------------------------------------------------------------------

async function rpcBrowseProducts(p: any) {
  const cat = await loadCatalog();
  let categoryIds: Set<string> | null = null;
  if (p.p_category_id) {
    categoryIds = p.p_include_subcategories
      ? categoryTree(cat.categories, String(p.p_category_id))
      : new Set([String(p.p_category_id)]);
  }
  const rows = applyCatalogFilters(cat, {
    categoryIds,
    brands: Array.isArray(p.p_brands) ? p.p_brands.map(String) : null,
    sellerId: p.p_seller_id ?? null,
    offersOnly: Boolean(p.p_offers_only),
    inStockOnly: Boolean(p.p_in_stock_only),
    minPrice: p.p_min_price != null ? num(p.p_min_price) : null,
    maxPrice: p.p_max_price != null ? num(p.p_max_price) : null,
    minRating: p.p_min_rating != null ? num(p.p_min_rating) : null,
  });
  sortCatalog(rows, String(p.p_sort ?? "relevance"));
  return paged(rows, num(p.p_page, 1), num(p.p_page_size, 24));
}

async function rpcSearchProducts(p: any) {
  const cat = await loadCatalog();
  const tokens = String(p.p_query ?? "").toLowerCase().split(/\s+/).filter(Boolean);
  let categoryIds: Set<string> | null = null;
  if (p.p_category_id) {
    categoryIds = p.p_include_subcategories
      ? categoryTree(cat.categories, String(p.p_category_id))
      : new Set([String(p.p_category_id)]);
  }
  const rows = applyCatalogFilters(cat, {
    categoryIds,
    brands: Array.isArray(p.p_brands) ? p.p_brands.map(String) : null,
    sellerId: p.p_seller_id ?? null,
    offersOnly: Boolean(p.p_offers_only),
    inStockOnly: Boolean(p.p_in_stock_only),
    minPrice: p.p_min_price != null ? num(p.p_min_price) : null,
    maxPrice: p.p_max_price != null ? num(p.p_max_price) : null,
    minRating: p.p_min_rating != null ? num(p.p_min_rating) : null,
    tokens,
  });
  sortCatalog(rows, String(p.p_sort ?? "relevance"), tokens);
  return paged(rows, num(p.p_page, 1), num(p.p_page_size, 24));
}

async function rpcWalletDebit(p: any, uid: string | null) {
  if (!uid) fail("unauthenticated", "Sign in required");
  if (p.p_user_id && String(p.p_user_id) !== uid) fail("permission-denied", "Not allowed");
  const amount = num(p.p_amount);
  if (!(amount > 0)) fail("invalid-argument", "Bad amount");
  const balance = await walletBalance(uid!);
  if (balance < amount) fail("failed-precondition", "Insufficient wallet balance");
  await addRow("wallet_transactions", {
    user_id: uid,
    title: String(p.p_title ?? "Wallet payment"),
    amount,
    type: "DEBIT",
  });
  return round2(balance - amount);
}

async function rpcRedeemLoyaltyPoints(p: any, uid: string | null) {
  if (!uid) fail("unauthenticated", "Authentication required");
  const points = Math.trunc(num(p.p_points));
  if (points < 100 || points % 100 !== 0) {
    fail("invalid-argument", "Redeem at least 100 points in 100-point steps");
  }
  const walletRef = db.collection("loyalty_wallets").doc(uid!);
  const credit = Math.trunc(points / 10);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(walletRef);
    const balance = snap.exists ? num(snap.data()?.points) : 0;
    if (balance < points) fail("failed-precondition", "Not enough points");
    tx.set(
      walletRef,
      { points: balance - points, updated_at: ts(), user_id: uid },
      { merge: true },
    );
    const ledger = db.collection("loyalty_ledger").doc();
    tx.set(ledger, {
      id: ledger.id,
      user_id: uid,
      points: -points,
      reason: "Redeemed to wallet",
      created_at: ts(),
    });
    const wtx = db.collection("wallet_transactions").doc();
    tx.set(wtx, {
      id: wtx.id,
      user_id: uid,
      title: "Infinity Rewards redemption",
      amount: credit,
      type: "CREDIT",
      reason: "loyalty_points",
      created_at: ts(),
    });
  });
  return credit;
}

async function rpcApplyReferral(p: any, uid: string | null) {
  const newUserId = String(p.p_new_user_id ?? "");
  if (!uid || uid !== newUserId) fail("permission-denied", "Not allowed");
  const code = String(p.p_referral_code ?? "").trim().toUpperCase();
  if (!code) return null;
  const profiles = await loadTable("profiles");
  const referrer = profiles.find(
    (x) => String(x.referral_code ?? "").trim().toUpperCase() === code,
  );
  if (!referrer || String(referrer.id) === newUserId) return null;
  const me = profiles.find((x) => String(x.id) === newUserId);
  if (me?.referred_by) return null;
  await db.collection("profiles").doc(newUserId).set({ referred_by: referrer.id }, { merge: true });
  await addRow("wallet_transactions", {
    user_id: referrer.id,
    title: "Referral bonus",
    amount: 50,
    type: "CREDIT",
  });
  await addRow("wallet_transactions", {
    user_id: newUserId,
    title: "Welcome referral bonus",
    amount: 50,
    type: "CREDIT",
  });
  return null;
}

async function rpcUseCoupon(p: any, uid: string | null) {
  const userId = String(p.p_user_id ?? "");
  if (!uid || uid !== userId) fail("permission-denied", "Not allowed");
  const code = String(p.p_coupon_code ?? "").trim().toUpperCase();
  const subtotal = num(p.p_subtotal);
  const coupons = await loadTable("coupons");
  const coupon = coupons.find((c) => c.is_active === true && String(c.code ?? "").trim().toUpperCase() === code);
  if (!coupon) fail("failed-precondition", "INVALID_COUPON");
  if (subtotal < num(coupon.min_order_value)) fail("failed-precondition", `MIN_ORDER:${num(coupon.min_order_value)}`);
  const usageId = `${coupon.id}_${userId}`;
  const usage = await byId("coupon_usages", usageId);
  if (usage) fail("failed-precondition", "ALREADY_USED");
  await db.collection("coupon_usages").doc(usageId).set({
    id: usageId,
    coupon_id: coupon.id,
    user_id: userId,
    created_at: ts(),
  });
  return [
    {
      coupon_id: coupon.id,
      discount_percent: num(coupon.discount_percent),
      max_discount: num(coupon.max_discount),
    },
  ];
}

async function rpcClaimDeviceToken(p: any, uid: string | null) {
  const token = String(p.p_token ?? "").trim();
  if (!uid || !token) return null;
  await db.collection("device_tokens").doc(token).set(
    { token, user_id: uid, platform: p.p_platform ?? null, updated_at: ts() },
    { merge: true },
  );
  return null;
}

async function rpcReleaseDeviceToken(p: any) {
  const token = String(p.p_token ?? "").trim();
  if (!token) return null;
  await db.collection("device_tokens").doc(token).delete().catch(() => {});
  return null;
}

async function rpcCustomerDeliveryCode(p: any, uid: string | null) {
  if (!uid) fail("unauthenticated", "Sign in required");
  const order = await byId("orders", String(p.p_order_id ?? ""));
  if (!order) fail("not-found", "Order not found");
  if (String(order.customer_id) !== uid) fail("permission-denied", "Not allowed");
  if (order.delivery_code) return String(order.delivery_code);
  const code = String(Math.floor(1000 + Math.random() * 9000));
  await db.collection("orders").doc(String(order.id)).set({ delivery_code: code }, { merge: true });
  return code;
}

async function rpcCompleteDeliveryWithProof(p: any, uid: string | null) {
  if (!uid) fail("unauthenticated", "Sign in required");
  const orderId = String(p.p_order_id ?? "");
  const code = String(p.p_code ?? "").trim();
  const photoPath = String(p.p_photo_path ?? "").trim();
  const order = await byId("orders", orderId);
  if (!order) fail("not-found", "Order not found");
  if (order.delivery_partner_id && String(order.delivery_partner_id) !== uid) {
    fail("permission-denied", "This order is assigned to another rider");
  }
  if (order.delivery_code && String(order.delivery_code) !== code) {
    fail("failed-precondition", "That delivery code is not correct");
  }
  if (!photoPath) fail("invalid-argument", "A delivery photo is required");
  await db.collection("orders").doc(orderId).set(
    { status: "delivered", delivered_at: ts(), delivery_proof_path: photoPath },
    { merge: true },
  );
  await addRow("delivery_proofs", {
    order_id: orderId,
    partner_id: uid,
    photo_path: photoPath,
  });
  return true;
}

async function payoutFigures(uid: string) {
  const profile = await byId("profiles", uid);
  const role = profile?.role ?? null;
  if (!role) return null;
  let earned = 0;
  if (role === "seller") {
    const orders = await where("orders", "seller_id", uid);
    earned = orders.filter((o) => o.status === "delivered").reduce((s, o) => s + num(o.seller_payout), 0);
  } else if (role === "delivery") {
    const rows = await where("delivery_earnings", "partner_id", uid);
    earned = rows.reduce((s, r) => s + num(r.amount), 0);
  } else {
    return null;
  }
  const requests = await where("payout_requests", "user_id", uid);
  const outstanding = requests
    .filter((r) => ["pending", "approved", "paid"].includes(String(r.status)))
    .reduce((s, r) => s + num(r.amount), 0);
  const e = round2(earned);
  const o = round2(outstanding);
  return { role, earned: e, outstanding: o, available: round2(e - o) };
}

async function rpcPayoutBalance(uid: string | null) {
  if (!uid) return [];
  const figures = await payoutFigures(uid);
  return figures ? [figures] : [];
}

async function rpcRequestPayout(p: any, uid: string | null) {
  if (!uid) fail("permission-denied", "NOT_SIGNED_IN");
  const figures = await payoutFigures(uid);
  if (!figures || !["seller", "delivery"].includes(figures.role)) {
    fail("permission-denied", "NOT_A_PAYOUT_ROLE");
  }
  const amount = round2(num(p.p_amount));
  if (!(amount > 0)) fail("failed-precondition", "BAD_AMOUNT");
  if (amount > figures!.available) {
    fail("failed-precondition", `OVER_BALANCE:${figures!.available}`);
  }
  return addRow("payout_requests", {
    user_id: uid,
    role: figures!.role,
    amount,
    method: String(p.p_method ?? "").trim() || null,
    note: String(p.p_note ?? "").trim() || null,
    status: "pending",
  });
}

async function rpcDeleteMyAccount(uid: string | null) {
  if (!uid) fail("unauthenticated", "Sign in required");
  const orders = await where("orders", "customer_id", uid);
  const active = orders.filter((o) => ACTIVE_ORDER_STATUSES.includes(String(o.status)));
  if (active.length > 0) {
    fail("failed-precondition", "You still have active_orders. Wait for them to finish before deleting your account.");
  }
  const cartItems = await where("cart_items", "customer_id", uid);
  const batch = db.batch();
  batch.delete(db.collection("profiles").doc(uid!));
  batch.delete(db.collection("carts").doc(uid!));
  for (const item of cartItems) batch.delete(db.collection("cart_items").doc(String(item.id)));
  await batch.commit();
  try {
    await admin.auth().deleteUser(uid!);
  } catch (e: any) {
    if (e?.code !== "auth/user-not-found") {
      fail("internal", "Could not delete the sign-in account");
    }
  }
  return null;
}

async function rpcPlaceOrder(p: any, uid: string | null) {
  if (!uid) fail("unauthenticated", "Sign in to place an order");

  let address = String(p.p_address ?? "").trim();
  let lat: number | null = null;
  let lng: number | null = null;
  const addressId = p.p_address_id ?? null;
  if (addressId) {
    const saved = await byId("addresses", String(addressId));
    if (!saved || String(saved.user_id) !== uid) fail("failed-precondition", "That delivery address was not found");
    address = String(p.p_address ?? "").trim() || String(saved.full_address ?? "").trim();
    lat = saved.lat ?? saved.latitude ?? null;
    lng = saved.lng ?? saved.longitude ?? null;
  }
  if (!address) fail("invalid-argument", "A delivery address is required");

  const cartItems = await where("cart_items", "customer_id", uid);
  if (cartItems.length === 0) fail("failed-precondition", "Your cart is empty");

  const productIds = [...new Set(cartItems.map((c) => String(c.product_id)))];
  const variantIds = [...new Set(cartItems.map((c) => c.variant_id).filter(Boolean).map(String))];
  const [productSnaps, variantSnaps] = await Promise.all([
    db.getAll(...productIds.map((id) => db.collection("products").doc(id))),
    variantIds.length
      ? db.getAll(...variantIds.map((id) => db.collection("product_variants").doc(id)))
      : Promise.resolve([] as admin.firestore.DocumentSnapshot[]),
  ]);
  const products = new Map(productSnaps.map((s) => [s.id, s.exists ? docRow(s) : null]));
  const variants = new Map(variantSnaps.map((s) => [s.id, s.exists ? docRow(s) : null]));

  type Line = {
    product_id: string;
    quantity: number;
    seller_id: string;
    product_name: string;
    variant_id: string | null;
    variant_name: string;
    stock: number | null;
    unit_price: number;
  };
  const lines: Line[] = [];
  let subtotal = 0;
  for (const c of cartItems) {
    const product = products.get(String(c.product_id));
    if (!product) continue;
    const variant = c.variant_id ? variants.get(String(c.variant_id)) : null;
    const usableVariant = variant && String(variant.product_id) === String(product.id) && variant.is_active !== false ? variant : null;
    const qty = Math.trunc(num(c.quantity, 0));
    if (!product.is_active || !product.seller_id) fail("failed-precondition", `${product.name} is no longer available`);
    if (c.variant_id && !usableVariant) fail("failed-precondition", `The chosen option of ${product.name} is no longer available`);
    if (product.stock != null && num(product.stock) < qty) fail("failed-precondition", `Not enough stock left of ${product.name}`);
    const unitPrice = usableVariant?.price != null
      ? num(usableVariant.price)
      : product.discount_price != null && num(product.discount_price) > 0
        ? num(product.discount_price)
        : num(product.price);
    if (!(unitPrice > 0)) fail("failed-precondition", `${product.name} has no price`);
    subtotal += unitPrice * qty;
    lines.push({
      product_id: String(product.id),
      quantity: qty,
      seller_id: String(product.seller_id),
      product_name: String(product.name ?? ""),
      variant_id: usableVariant ? String(usableVariant.id) : null,
      variant_name: String(usableVariant?.name ?? ""),
      stock: product.stock == null ? null : num(product.stock),
      unit_price: unitPrice,
    });
  }
  if (lines.length === 0) fail("failed-precondition", "Your cart is empty");

  const bySeller = new Map<string, { sub: number; lines: Line[] }>();
  for (const line of lines) {
    const entry = bySeller.get(line.seller_id) ?? { sub: 0, lines: [] };
    entry.sub += line.unit_price * line.quantity;
    entry.lines.push(line);
    bySeller.set(line.seller_id, entry);
  }

  let fees = 0;
  for (const entry of bySeller.values()) {
    if (entry.sub > 0 && entry.sub < FREE_DELIVERY_THRESHOLD) fees += BASE_DELIVERY_FEE;
  }

  let discount = 0;
  let couponId: string | null = null;
  const couponCode = String(p.p_coupon_code ?? "").trim();
  if (couponCode) {
    const coupons = await loadTable("coupons");
    const coupon = coupons.find(
      (c) => c.is_active === true && String(c.code ?? "").trim().toUpperCase() === couponCode.toUpperCase(),
    );
    if (coupon && subtotal >= num(coupon.min_order_value)) {
      discount = Math.min((subtotal * num(coupon.discount_percent)) / 100, num(coupon.max_discount));
      couponId = String(coupon.id);
    }
  }

  const total = Math.max(0, subtotal + fees - discount);
  const requestedWallet = Math.max(0, Math.trunc(num(p.p_wallet_amount)));
  let walletUsed = 0;
  if (requestedWallet > 0) {
    const balance = await walletBalance(uid);
    walletUsed = Math.min(requestedWallet, Math.max(0, Math.floor(balance)), Math.trunc(total));
  }
  const payable = Math.max(0, total - walletUsed);

  const method = (String(p.p_payment_method ?? "").trim() || "cod").toLowerCase();
  const paymentId = String(p.p_payment_id ?? "").trim();
  let paid = false;
  if (paymentId) {
    const verified = await byId("verified_payments", paymentId);
    if (!verified || String(verified.user_id) !== uid || verified.consumed_at) {
      fail("failed-precondition", "That payment could not be confirmed");
    }
    if (num(verified.amount_paise) < Math.round(payable * 100) - 1) {
      fail("failed-precondition", "The payment does not cover this order");
    }
    paid = true;
  } else if (method !== "cod" && payable > 0) {
    fail("failed-precondition", "Payment is required for this payment method");
  }

  const sellers = [...bySeller.keys()].sort();
  let discLeft = discount;
  let walLeft = walletUsed;
  const now = ts();
  const results: Array<{ placed_order_id: string; placed_total: number }> = [];
  const writes: Array<(batch: admin.firestore.WriteBatch) => void> = [];

  sellers.forEach((sellerId, index) => {
    const entry = bySeller.get(sellerId)!;
    const fee = entry.sub > 0 && entry.sub < FREE_DELIVERY_THRESHOLD ? BASE_DELIVERY_FEE : 0;
    let sellerDisc: number;
    let sellerWal: number;
    if (index === sellers.length - 1) {
      sellerDisc = discLeft;
      sellerWal = walLeft;
    } else {
      sellerDisc = round2((discount * entry.sub) / subtotal);
      sellerWal = Math.round((walletUsed * entry.sub) / subtotal);
    }
    discLeft -= sellerDisc;
    walLeft -= sellerWal;
    const orderTotal = Math.max(0, entry.sub + fee - sellerDisc - sellerWal);
    const orderRef = db.collection("orders").doc();
    writes.push((batch) => {
      batch.set(orderRef, {
        id: orderRef.id,
        customer_id: uid,
        seller_id: sellerId,
        status: "pending",
        total_amount: orderTotal,
        subtotal: entry.sub,
        discount: sellerDisc,
        wallet_used: sellerWal,
        delivery_fee: fee,
        delivery_address: address,
        delivery_latitude: lat,
        delivery_longitude: lng,
        payment_method: method,
        payment_id: paid ? paymentId : null,
        payment_status: paid ? "paid" : "pending",
        delivery_note: String(p.p_delivery_note ?? ""),
        address_id: addressId,
        created_at: now,
      });
      for (const line of entry.lines) {
        const itemRef = db.collection("order_items").doc();
        batch.set(itemRef, {
          id: itemRef.id,
          order_id: orderRef.id,
          product_id: line.product_id,
          quantity: line.quantity,
          price_at_purchase: line.unit_price,
          price: line.unit_price,
          variant: line.variant_name,
          variant_id: line.variant_id,
          variant_name: line.variant_name,
          product_name: line.product_name,
          seller_id: sellerId,
          created_at: now,
        });
      }
    });
    results.push({ placed_order_id: orderRef.id, placed_total: orderTotal });
  });

  // Stock, wallet, coupon, payment and cart cleanup in one batch.
  const qtyByProduct = new Map<string, number>();
  for (const line of lines) {
    qtyByProduct.set(line.product_id, (qtyByProduct.get(line.product_id) ?? 0) + line.quantity);
  }
  writes.push((batch) => {
    for (const [productId, qty] of qtyByProduct) {
      const product = products.get(productId);
      if (product && product.stock != null) {
        batch.update(db.collection("products").doc(productId), {
          stock: Math.max(0, num(product.stock) - qty),
        });
      }
    }
    if (walletUsed > 0) {
      const tx = db.collection("wallet_transactions").doc();
      batch.set(tx, {
        id: tx.id,
        user_id: uid,
        title: "Order payment",
        amount: walletUsed,
        type: "DEBIT",
        created_at: now,
      });
    }
    if (couponId) {
      batch.set(
        db.collection("coupon_usages").doc(`${couponId}_${uid}`),
        { id: `${couponId}_${uid}`, coupon_id: couponId, user_id: uid, created_at: now },
        { merge: true },
      );
    }
    if (paid) {
      batch.update(db.collection("verified_payments").doc(paymentId), { consumed_at: now });
    }
    for (const item of cartItems) {
      batch.delete(db.collection("cart_items").doc(String(item.id)));
    }
  });

  const batch = db.batch();
  for (const apply of writes) apply(batch);
  await batch.commit();

  return results;
}

const RPC: Record<string, (p: any, uid: string | null) => Promise<any>> = {
  place_order: rpcPlaceOrder,
  browse_products: rpcBrowseProducts,
  search_products: rpcSearchProducts,
  wallet_debit: rpcWalletDebit,
  redeem_loyalty_points: rpcRedeemLoyaltyPoints,
  apply_referral: rpcApplyReferral,
  use_coupon: rpcUseCoupon,
  claim_device_token: rpcClaimDeviceToken,
  release_device_token: rpcReleaseDeviceToken,
  customer_delivery_code: rpcCustomerDeliveryCode,
  complete_delivery_with_proof: rpcCompleteDeliveryWithProof,
  payout_balance: rpcPayoutBalance,
  request_payout: rpcRequestPayout,
  delete_my_account: rpcDeleteMyAccount,
  decrement_stock: async () => null,
};

// ---------------------------------------------------------------------------
// Edge function handlers (invoked through the router)
// ---------------------------------------------------------------------------

async function invokePhoneLogin(body: any) {
  const phone = String(body?.phone ?? "").trim();
  const password = String(body?.password ?? "");
  if (!phone || !password) failInvoke("invalid-argument", "invalid_request", "Phone and password are required");

  const digits = phone.replace(/\D/g, "").slice(-10);
  const profiles = await loadTable("profiles");
  const matches = profiles.filter((p) => {
    const stored = String(p.phone ?? "").replace(/\D/g, "").slice(-10);
    return stored && stored === digits;
  });
  if (matches.length > 1) {
    failInvoke("already-exists", "multiple_accounts", "More than one account uses this phone number");
  }
  const profile = matches[0];
  let email = String(profile?.email ?? "").trim();
  let uid = profile?.id ? String(profile.id) : "";
  if (!uid) {
    try {
      const user = await admin.auth().getUserByPhoneNumber(phone);
      uid = user.uid;
      email = email || (user.email ?? "");
    } catch {
      // no account with this phone
    }
  }
  if (!uid || !email) {
    failInvoke("invalid-argument", "invalid_credentials", "Invalid phone number or password");
  }

  const verify = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${encodeURIComponent(FIREBASE_API_KEY)}`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email, password, returnSecureToken: true }),
    },
  );
  if (!verify.ok) {
    failInvoke("invalid-argument", "invalid_credentials", "Invalid phone number or password");
  }
  const customToken = await admin.auth().createCustomToken(uid);
  return { custom_token: customToken, user: { id: uid, email } };
}

async function callerIsAdmin(uid: string | null): Promise<boolean> {
  if (!uid) return false;
  const profile = await byId("profiles", uid);
  return profile?.role === "admin";
}

async function invokeAdminDeleteUser(body: any, uid: string | null) {
  if (!uid) failInvoke("unauthenticated", "unauthenticated", "Sign in required");
  if (!(await callerIsAdmin(uid))) failInvoke("permission-denied", "not_admin", "Admins only");
  const targetId = String(body?.user_id ?? "");
  if (!targetId) failInvoke("invalid-argument", "invalid_request", "user_id is required");
  if (targetId === uid) failInvoke("invalid-argument", "cannot_delete_self", "You cannot delete your own account");

  const referrels = await where("profiles", "referred_by", targetId);
  if (referrels.filter((p) => !p.deleted_at).length > 0) {
    failInvoke("already-exists", "referred_by_others", "Other accounts were referred by this user");
  }
  try {
    await admin.auth().deleteUser(targetId);
  } catch (e: any) {
    if (e?.code === "auth/user-not-found") {
      return { deleted: targetId };
    }
    failInvoke("internal", "delete_failed", "Could not delete the account");
  }
  return { deleted: targetId };
}

async function deliveryPricing() {
  const rows = await loadTable("platform_config");
  const pricing = { freeThreshold: FREE_DELIVERY_THRESHOLD, baseFee: BASE_DELIVERY_FEE, perStore: true };
  const now = Date.now();
  const keys = new Set(["delivery.free_threshold", "delivery.base_fee", "delivery.charge_per_store"]);
  for (const row of rows) {
    if (!keys.has(String(row.key))) continue;
    if (row.store_id != null) continue;
    if (row.effective_to && normDate(row.effective_to) <= now) continue;
    const n = row.numeric_value != null ? num(row.numeric_value) : num(row.value, NaN);
    if (row.key === "delivery.free_threshold" && Number.isFinite(n) && n >= 0) pricing.freeThreshold = n;
    if (row.key === "delivery.base_fee" && Number.isFinite(n) && n >= 0) pricing.baseFee = n;
    if (row.key === "delivery.charge_per_store" && (row.value === "true" || row.value === "false" || row.value === true || row.value === false)) {
      pricing.perStore = String(row.value) === "true";
    }
  }
  return pricing;
}

async function invokeCreateRazorpayOrder(body: any, uid: string | null) {
  if (!RAZORPAY_KEY_ID || !RAZORPAY_KEY_SECRET) {
    failInvoke("unavailable", "online_payment_not_configured", "Online payment is not configured yet");
  }
  if (!uid) failInvoke("unauthenticated", "sign_in_required", "Sign in to pay online");

  const receipt = String(body?.receipt ?? "").slice(0, 40);
  const requestedWalletAmount = Math.max(0, Math.trunc(num(body?.wallet_amount)));
  const couponCode = String(body?.coupon_code ?? "").trim();
  const tip = Math.trunc(num(body?.tip));
  if (tip < 0 || tip > MAX_TIP) failInvoke("invalid-argument", "bad_tip", `A tip must be between 0 and ${MAX_TIP}`);

  const cartItems = await where("cart_items", "customer_id", uid);
  if (cartItems.length === 0) failInvoke("failed-precondition", "cart_empty", "Your cart is empty");

  const productIds = [...new Set(cartItems.map((c) => String(c.product_id)))];
  const variantIds = [...new Set(cartItems.map((c) => c.variant_id).filter(Boolean).map(String))];
  const [productSnaps, variantSnaps] = await Promise.all([
    db.getAll(...productIds.map((id) => db.collection("products").doc(id))),
    variantIds.length
      ? db.getAll(...variantIds.map((id) => db.collection("product_variants").doc(id)))
      : Promise.resolve([] as admin.firestore.DocumentSnapshot[]),
  ]);
  const products = new Map(productSnaps.map((s) => [s.id, s.exists ? docRow(s) : null]));
  const variants = new Map(variantSnaps.map((s) => [s.id, s.exists ? docRow(s) : null]));

  const rows: Array<{ seller_id: string; qty: number; unit: number }> = [];
  for (const c of cartItems) {
    const product = products.get(String(c.product_id));
    if (!product) continue;
    const variant = c.variant_id ? variants.get(String(c.variant_id)) : null;
    const usableVariant = variant && String(variant.product_id) === String(product.id) && variant.is_active !== false ? variant : null;
    const unit =
      usableVariant?.price != null
        ? num(usableVariant.price)
        : product.discount_price != null && num(product.discount_price) > 0
          ? num(product.discount_price)
          : num(product.price);
    rows.push({ seller_id: String(product.seller_id ?? ""), qty: num(c.quantity), unit });
  }
  const subtotal = rows.reduce((s, r) => s + r.unit * r.qty, 0);
  if (!(subtotal > 0)) failInvoke("failed-precondition", "cart_empty", "Your cart is empty");

  const bySeller = new Map<string, number>();
  for (const r of rows) bySeller.set(r.seller_id, (bySeller.get(r.seller_id) ?? 0) + r.unit * r.qty);
  const pricing = await deliveryPricing();
  const feeFor = (amount: number) => (amount > 0 && amount < pricing.freeThreshold ? pricing.baseFee : 0);
  let deliveryFee = 0;
  if (pricing.perStore) {
    for (const sellerSubtotal of bySeller.values()) deliveryFee += feeFor(sellerSubtotal);
  } else {
    deliveryFee = feeFor(subtotal);
  }

  let couponDiscount = 0;
  if (couponCode) {
    const coupons = await loadTable("coupons");
    const coupon = coupons.find(
      (c) => c.is_active === true && String(c.code ?? "").trim().toLowerCase() === couponCode.toLowerCase(),
    );
    if (coupon && subtotal >= num(coupon.min_order_value)) {
      couponDiscount = Math.min((subtotal * num(coupon.discount_percent)) / 100, num(coupon.max_discount));
    }
  }

  const total = Math.max(0, subtotal + deliveryFee - couponDiscount);
  let walletUsed = 0;
  if (requestedWalletAmount > 0) {
    const balance = await walletBalance(uid!);
    walletUsed = Math.min(requestedWalletAmount, Math.max(0, balance), Math.trunc(total));
  }
  const payable = Math.max(0, total - walletUsed) + tip;
  const amountPaise = Math.round(payable * 100);
  if (amountPaise < 100) failInvoke("failed-precondition", "nothing_to_pay", "Nothing left to pay online for this order");
  if (amountPaise > 50_000_000) failInvoke("invalid-argument", "amount_too_large", "That amount cannot be charged");

  const response = await fetch("https://api.razorpay.com/v1/orders", {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: `Basic ${razorpayAuth()}` },
    body: JSON.stringify({
      amount: amountPaise,
      currency: "INR",
      receipt,
      payment_capture: 1,
      notes: { user_id: uid },
    }),
  });
  const order: any = await response.json().catch(() => null);
  if (!response.ok || !order?.id) {
    console.error("razorpay order failed", response.status, order);
    failInvoke("unavailable", order?.error?.description ?? "Could not start the payment", "Could not start the payment");
  }
  return { order_id: order.id, amount: order.amount, key_id: RAZORPAY_KEY_ID };
}

async function recordVerifiedPayment(paymentId: string, orderId: string, userId: string, amountPaise: number) {
  const ref = db.collection("verified_payments").doc(paymentId);
  const existing = await ref.get();
  if (existing.exists) return;
  await ref.set({
    id: paymentId,
    payment_id: paymentId,
    razorpay_order_id: orderId,
    user_id: userId,
    amount_paise: Math.round(amountPaise),
    created_at: ts(),
  });
}

async function invokeVerifyRazorpayPayment(body: any, uid: string | null) {
  if (!RAZORPAY_KEY_SECRET) failInvoke("unavailable", "config_missing", "Online payment is not configured yet");
  if (!uid) failInvoke("unauthenticated", "sign_in_required", "Sign in to pay online");
  const orderId = String(body?.order_id ?? "");
  const paymentId = String(body?.payment_id ?? "");
  const signature = String(body?.signature ?? "");
  if (!orderId || !paymentId || !signature) failInvoke("invalid-argument", "bad_request", "Bad request");

  const expected = createHmac("sha256", RAZORPAY_KEY_SECRET).update(`${orderId}|${paymentId}`).digest("hex");
  if (!hmcEqual(expected, signature.toLowerCase())) {
    console.error("razorpay signature mismatch for order", orderId);
    return { valid: false };
  }
  const rz = await fetch(`https://api.razorpay.com/v1/orders/${encodeURIComponent(orderId)}`, {
    headers: { Authorization: `Basic ${razorpayAuth()}` },
  });
  const rzOrder: any = await rz.json().catch(() => null);
  const amountPaise = Number(rzOrder?.amount);
  if (!rz.ok || !Number.isFinite(amountPaise) || amountPaise <= 0) {
    failInvoke("unavailable", "amount_unconfirmed", "Could not confirm the payment amount");
  }
  await recordVerifiedPayment(paymentId, orderId, uid!, amountPaise);
  return { valid: true };
}

async function invokeClaimRazorpayPayment(body: any, uid: string | null) {
  if (!RAZORPAY_KEY_ID || !RAZORPAY_KEY_SECRET) {
    failInvoke("unavailable", "online_payment_not_configured", "Online payment is not configured yet");
  }
  if (!uid) failInvoke("unauthenticated", "sign_in_required", "Sign in to pay online");
  const orderId = String(body?.order_id ?? "").trim();
  if (!/^order_[A-Za-z0-9]{8,}$/.test(orderId)) failInvoke("invalid-argument", "bad_request", "Bad request");

  const orderRes = await fetch(`https://api.razorpay.com/v1/orders/${encodeURIComponent(orderId)}`, {
    headers: { Authorization: `Basic ${razorpayAuth()}` },
  });
  const order: any = await orderRes.json().catch(() => null);
  if (!orderRes.ok || !order?.id) failInvoke("unavailable", "razorpay_unreachable", "Razorpay is not answering");
  const boundUser = String(order.notes?.user_id ?? "");
  if (boundUser && boundUser !== uid) {
    failInvoke("permission-denied", "other_account", "This payment belongs to a different account");
  }
  const amountPaise = Number(order.amount);
  if (!Number.isFinite(amountPaise) || amountPaise <= 0) {
    failInvoke("unavailable", "amount_unconfirmed", "Could not confirm the payment amount");
  }
  const payRes = await fetch(`https://api.razorpay.com/v1/orders/${encodeURIComponent(orderId)}/payments`, {
    headers: { Authorization: `Basic ${razorpayAuth()}` },
  });
  const payData: any = await payRes.json().catch(() => null);
  if (!payRes.ok) failInvoke("unavailable", "razorpay_unreachable", "Razorpay is not answering");
  const captures = ((payData?.payments ?? []) as any[]).filter(
    (p) => (p.status === "captured" || p.captured === true) && p.id,
  );
  if (captures.length === 0) return { paid: false };
  const paymentId = String(captures[0].id);
  await recordVerifiedPayment(paymentId, orderId, uid!, amountPaise);
  return { paid: true, payment_id: paymentId };
}

// ---------------------------------------------------------------------------
// Callable router
// ---------------------------------------------------------------------------

export const api = onCall({ region: REGION, cors: true }, async (req) => {
  const data = (req.data ?? {}) as any;
  const kind = String(data.kind ?? "");
  const name = String(data.name ?? "");
  const uid = req.auth?.uid ?? null;

  if (kind === "rpc") {
    const handler = RPC[name];
    if (!handler) {
      throw new HttpsError("unimplemented", `${name} is not available on Firebase yet`);
    }
    return await handler(data.params ?? {}, uid);
  }

  if (kind === "invoke") {
    const body = data.body ?? {};
    switch (name) {
      case "phone-login":
        return invokePhoneLogin(body);
      case "admin-delete-user":
        return invokeAdminDeleteUser(body, uid);
      case "create-razorpay-order":
        return invokeCreateRazorpayOrder(body, uid);
      case "verify-razorpay-payment":
        return invokeVerifyRazorpayPayment(body, uid);
      case "claim-razorpay-payment":
        return invokeClaimRazorpayPayment(body, uid);
      case "generate-product-description":
        throw new HttpsError("unimplemented", "generate-product-description is not available on Firebase yet", {
          error: "not_configured",
          code: "not_configured",
        });
      default:
        throw new HttpsError("not-found", `Unknown function: ${name}`, { error: "unknown_function" });
    }
  }

  throw new HttpsError("invalid-argument", "Unknown request");
});

// ---------------------------------------------------------------------------
// Razorpay webhook (HTTPS, raw body signature check)
// ---------------------------------------------------------------------------

export const razorpayWebhook = onRequest({ region: REGION, cors: false }, async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).json({ error: "POST only" });
    return;
  }
  if (!RAZORPAY_WEBHOOK_SECRET) {
    res.status(503).json({ error: "Webhook is not configured yet" });
    return;
  }
  const raw = (req as any).rawBody ? (req as any).rawBody.toString("utf8") : JSON.stringify(req.body ?? {});
  const header = String(req.headers["x-razorpay-signature"] ?? "").trim();
  const expected = createHmac("sha256", RAZORPAY_WEBHOOK_SECRET).update(raw).digest("hex");
  if (!header || !hmcEqual(expected, header)) {
    res.status(400).json({ error: "Bad signature" });
    return;
  }

  let event: any;
  try {
    event = JSON.parse(raw);
  } catch {
    res.status(400).json({ error: "Bad request" });
    return;
  }
  if (event?.event !== "payment.captured") {
    res.status(200).json({ ok: true });
    return;
  }
  const payment = event?.payload?.payment?.entity;
  const paymentId = String(payment?.id ?? "");
  const orderId = String(payment?.order_id ?? "");
  const amountPaise = Number(payment?.amount);
  const captured = payment?.status === "captured" || payment?.captured === true;
  if (!paymentId || !orderId || !Number.isFinite(amountPaise) || amountPaise <= 0 || !captured) {
    res.status(200).json({ ok: true });
    return;
  }
  const userId = String(payment?.notes?.user_id ?? "").trim();
  if (!uuidRe.test(userId)) {
    res.status(200).json({ ok: true, unowned: true });
    return;
  }
  try {
    await recordVerifiedPayment(paymentId, orderId, userId, amountPaise);
    res.status(200).json({ ok: true, payment_id: paymentId });
  } catch (e) {
    console.error("webhook insert failed", e);
    res.status(500).json({ ok: false });
  }
});

// ---------------------------------------------------------------------------
// Push notifications: a new `notifications` document -> FCM to the user's
// registered device tokens.
// ---------------------------------------------------------------------------

export const onNotificationCreated = onDocumentCreated(
  { document: "notifications/{id}", region: REGION },
  async (event) => {
    const n = event.data?.data();
    if (!n) return;
    const userId = String(n.user_id ?? "");
    if (!userId) return;
    const tokens = (await where("device_tokens", "user_id", userId))
      .map((t) => String(t.token ?? ""))
      .filter(Boolean);
    if (tokens.length === 0) return;

    const title = String(n.title ?? "Infinity Store");
    const body = String(n.body ?? n.message ?? "");
    const data: Record<string, string> = {};
    for (const [k, v] of Object.entries(n.data ?? {})) {
      if (v != null) data[k] = typeof v === "string" ? v : JSON.stringify(v);
    }
    if (n.type) data.type = String(n.type);
    if (n.order_id) data.order_id = String(n.order_id);
    if (n.link) data.link = String(n.link);

    const result = await admin.messaging().sendEachForMulticast({
      tokens,
      notification: { title, body },
      data,
      android: { priority: "high", notification: { channelId: String(n.channel ?? "infinity_default") } },
    });
    const removals: Promise<any>[] = [];
    result.responses.forEach((r, i) => {
      const code = r.error?.code;
      if (code === "messaging/registration-token-not-registered" || code === "messaging/invalid-registration-token" || code === "messaging/invalid-argument") {
        removals.push(db.collection("device_tokens").doc(tokens[i]).delete().catch(() => {}));
      }
    });
    await Promise.all(removals);
  },
);
