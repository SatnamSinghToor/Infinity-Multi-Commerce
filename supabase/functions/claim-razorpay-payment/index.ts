// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for index.

import "jsr:@supabase/functions-js/edge-runtime.d.ts";












































const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const KEY_ID = Deno.env.get("RAZORPAY_KEY_ID") ?? "";
const KEY_SECRET = Deno.env.get("RAZORPAY_KEY_SECRET") ?? "";

function json(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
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

type RazorpayPayment = { id?: string; amount?: number; status?: string; captured?: boolean };

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "POST only" }, 405);

  if (!KEY_ID || !KEY_SECRET) {
    return json({ paid: false, error: "Online payment is not configured yet" }, 503);
  }
  if (!SERVICE_KEY) {
    return json({ paid: false, error: "Payments cannot be confirmed yet" }, 503);
  }

  const authHeader = req.headers.get("Authorization");
  const userId = await currentUserId(authHeader);
  if (!userId || !authHeader) {
    return json({ paid: false, error: "Sign in to pay online" }, 401);
  }

  let orderId = "";
  try {
    const body = await req.json();
    orderId = String(body?.order_id ?? "").trim();
  } catch {
    return json({ paid: false, error: "Bad request" }, 400);
  }
  if (!/^order_[A-Za-z0-9]{8,}$/.test(orderId)) {
    return json({ paid: false, error: "Bad request" }, 400);
  }


  const orderResponse = await fetch(
    `https://api.razorpay.com/v1/orders/${encodeURIComponent(orderId)}`,
    { headers: { Authorization: `Basic ${btoa(`${KEY_ID}:${KEY_SECRET}`)}` } },
  );
  const order = await orderResponse.json().catch(() => null);
  if (!orderResponse.ok || !order?.id) {
    console.error("razorpay order lookup failed", orderId, orderResponse.status);
    return json({ paid: false, error: "Razorpay is not answering" }, 502);
  }




  const boundUser = String(order.notes?.user_id ?? "");
  if (boundUser && boundUser !== userId) {
    return json({ paid: false, error: "This payment belongs to a different account" }, 403);
  }

  const amountPaise = Number(order.amount);
  if (!Number.isFinite(amountPaise) || amountPaise <= 0) {
    return json({ paid: false, error: "Could not confirm the payment amount" }, 502);
  }



  const paymentsResponse = await fetch(
    `https://api.razorpay.com/v1/orders/${encodeURIComponent(orderId)}/payments`,
    { headers: { Authorization: `Basic ${btoa(`${KEY_ID}:${KEY_SECRET}`)}` } },
  );
  const paymentsData = await paymentsResponse.json().catch(() => null);
  if (!paymentsResponse.ok) {
    console.error("razorpay payments lookup failed", orderId, paymentsResponse.status);
    return json({ paid: false, error: "Razorpay is not answering" }, 502);
  }
  const captures = ((paymentsData?.payments ?? []) as RazorpayPayment[])
    .filter((p) => (p.status === "captured" || p.captured === true) && !!p.id);
  if (captures.length === 0) {

    return json({ paid: false }, 200);
  }
  const paymentId = captures[0].id!;



  const saved = await fetch(`${SUPABASE_URL}/rest/v1/verified_payments`, {
    method: "POST",
    headers: {
      apikey: SERVICE_KEY,
      Authorization: `Bearer ${SERVICE_KEY}`,
      "Content-Type": "application/json",

      Prefer: "resolution=ignore-duplicates,return=representation",
    },
    body: JSON.stringify({
      payment_id: paymentId,
      razorpay_order_id: orderId,
      user_id: userId,
      amount_paise: Math.round(amountPaise),
    }),
  });
  if (!saved.ok) {
    console.error("could not record the payment", saved.status, await saved.text().catch(() => ""));
    return json({ paid: false, error: "Could not record the payment" }, 500);
  }

  return json({ paid: true, payment_id: paymentId }, 200);
});
