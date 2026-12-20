// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for index.

import "jsr:@supabase/functions-js/edge-runtime.d.ts";


































const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const KEY_ID = Deno.env.get("RAZORPAY_KEY_ID") ?? "";
const KEY_SECRET = Deno.env.get("RAZORPAY_KEY_SECRET") ?? "";






const DEFAULT_FREE_DELIVERY_THRESHOLD = 299;
const DEFAULT_BASE_DELIVERY_FEE = 29;
const MAX_TIP = 500;

type DeliveryPricing = { freeThreshold: number; baseFee: number; perStore: boolean };


async function deliveryPricing(authHeader: string): Promise<DeliveryPricing> {
  const pricing: DeliveryPricing = {
    freeThreshold: DEFAULT_FREE_DELIVERY_THRESHOLD,
    baseFee: DEFAULT_BASE_DELIVERY_FEE,
    perStore: true,
  };
  const rows = await restGet(
    "platform_config?select=key,numeric_value,value&store_id=is.null" +
      "&or=(effective_to.is.null,effective_to.gt.now())" +
      "&key=in.(delivery.free_threshold,delivery.base_fee,delivery.charge_per_store)",
    authHeader,
  ) as Array<{ key: string; numeric_value: number | null; value: string | null }> | null;
  for (const row of rows ?? []) {
    const n = row.numeric_value ?? Number(row.value);
    if (row.key === "delivery.free_threshold" && Number.isFinite(n) && n >= 0) pricing.freeThreshold = n;
    if (row.key === "delivery.base_fee" && Number.isFinite(n) && n >= 0) pricing.baseFee = n;
    if (row.key === "delivery.charge_per_store" && (row.value === "true" || row.value === "false")) {
      pricing.perStore = row.value === "true";
    }
  }
  return pricing;
}

function json(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}


async function restGet(path: string, authHeader: string): Promise<unknown[] | null> {
  const response = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    headers: { apikey: ANON_KEY, Authorization: authHeader },
  });
  if (!response.ok) return null;
  return await response.json().catch(() => null);
}

async function currentUserId(authHeader: string | null): Promise<string | null> {
  if (!authHeader) return null;
  const response = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: { apikey: ANON_KEY, Authorization: authHeader },
  });
  if (!response.ok) return null;
  const user = await response.json().catch(() => null);
  return user?.id ?? null;
}

type CartRow = {
  quantity: number;
  variant: { price: number } | null;
  product: { price: number; discount_price: number | null; seller_id: string } | null;
};


function unitPriceOf(row: CartRow): number {
  const product = row.product;
  if (!product) return 0;
  return row.variant?.price ?? product.discount_price ?? product.price;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "POST only" }, 405);

  if (!KEY_ID || !KEY_SECRET) {


    return json({ error: "Online payment is not configured yet" }, 503);
  }

  const authHeader = req.headers.get("Authorization");
  const userId = await currentUserId(authHeader);
  if (!userId || !authHeader) {
    return json({ error: "Sign in to pay online" }, 401);
  }

  let receipt = "";
  let requestedWalletAmount = 0;
  let couponCode = "";
  let tip = 0;
  try {
    const body = await req.json();
    receipt = String(body?.receipt ?? "").slice(0, 40);
    requestedWalletAmount = Math.max(0, Math.trunc(Number(body?.wallet_amount ?? 0)) || 0);
    couponCode = String(body?.coupon_code ?? "").trim();
    tip = Math.trunc(Number(body?.tip ?? 0)) || 0;
  } catch {
    return json({ error: "Bad request" }, 400);
  }
  if (tip < 0 || tip > MAX_TIP) {
    return json({ error: `A tip must be between 0 and ${MAX_TIP}` }, 400);
  }



  const cartRows = await restGet(
    "cart_items?select=quantity,variant:product_variants(price),product:products(price,discount_price,seller_id)",
    authHeader,
  ) as CartRow[] | null;
  if (!cartRows || cartRows.length === 0) {
    return json({ error: "Your cart is empty" }, 400);
  }

  const subtotal = cartRows.reduce((sum, row) => sum + unitPriceOf(row) * row.quantity, 0);
  if (subtotal <= 0) {
    return json({ error: "Your cart is empty" }, 400);
  }





  const subtotalBySeller = new Map<string, number>();
  for (const row of cartRows) {
    if (!row.product) continue;
    const key = row.product.seller_id || "";
    subtotalBySeller.set(key, (subtotalBySeller.get(key) ?? 0) + unitPriceOf(row) * row.quantity);
  }
  const pricing = await deliveryPricing(authHeader);
  const feeFor = (amount: number) => (amount > 0 && amount < pricing.freeThreshold ? pricing.baseFee : 0);
  let deliveryFee = 0;
  if (pricing.perStore) {
    for (const sellerSubtotal of subtotalBySeller.values()) deliveryFee += feeFor(sellerSubtotal);
  } else {
    deliveryFee = feeFor(subtotal);
  }





  let couponDiscount = 0;
  if (couponCode) {
    const coupons = await restGet(
      `coupons?select=discount_percent,max_discount,min_order_value&is_active=eq.true&code=ilike.${encodeURIComponent(couponCode)}`,
      authHeader,
    ) as Array<{ discount_percent: number; max_discount: number; min_order_value: number }> | null;
    const coupon = coupons?.[0];
    if (coupon && subtotal >= coupon.min_order_value) {
      couponDiscount = Math.min((subtotal * coupon.discount_percent) / 100, coupon.max_discount);
    }
  }


  const total = Math.max(0, subtotal + deliveryFee - couponDiscount);



  let walletBalance = 0;
  if (requestedWalletAmount > 0) {
    const txns = await restGet(
      `wallet_transactions?select=amount,type&user_id=eq.${userId}`,
      authHeader,
    ) as Array<{ amount: number; type: string }> | null;
    walletBalance = (txns ?? []).reduce(
      (sum, t) => sum + (t.type === "CREDIT" ? t.amount : -t.amount),
      0,
    );
  }
  const walletUsed = Math.min(requestedWalletAmount, Math.max(0, walletBalance), Math.trunc(total));

  const payable = Math.max(0, total - walletUsed) + tip;
  const amountPaise = Math.round(payable * 100);




  if (amountPaise < 100) {
    return json({ error: "Nothing left to pay online for this order" }, 400);
  }
  if (amountPaise > 50_000_000) {
    return json({ error: "That amount cannot be charged" }, 400);
  }

  const auth = btoa(`${KEY_ID}:${KEY_SECRET}`);
  const response = await fetch("https://api.razorpay.com/v1/orders", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Basic ${auth}`,
    },
    body: JSON.stringify({
      amount: amountPaise,
      currency: "INR",
      receipt,
      payment_capture: 1,




      notes: { user_id: userId },
    }),
  });

  const order = await response.json().catch(() => null);
  if (!response.ok || !order?.id) {
    console.error("razorpay order failed", response.status, order);
    return json({ error: order?.error?.description ?? "Could not start the payment" }, 502);
  }



  return json({ order_id: order.id, amount: order.amount, key_id: KEY_ID }, 200);
});
