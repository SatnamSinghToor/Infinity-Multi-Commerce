// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for index.

import "jsr:@supabase/functions-js/edge-runtime.d.ts";































const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const WEBHOOK_SECRET = Deno.env.get("RAZORPAY_WEBHOOK_SECRET") ?? "";

function json(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}


function signaturesMatch(expected: string, received: string): boolean {
  if (received.length !== expected.length) return false;
  let diff = 0;
  for (let i = 0; i < expected.length; i++) {
    diff |= expected.charCodeAt(i) ^ received.charCodeAt(i);
  }
  return diff === 0;
}

async function verifySignature(raw: string, header: string | null): Promise<boolean> {
  if (!WEBHOOK_SECRET || !header) return false;
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(WEBHOOK_SECRET),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const mac = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(raw));
  const expected = Array.from(new Uint8Array(mac))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
  return signaturesMatch(expected, header.trim());
}

type WebhookPayment = {
  id?: string;
  order_id?: string;
  amount?: number;
  status?: string;
  captured?: boolean;
  notes?: Record<string, unknown>;
};

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "POST only" }, 405);
  if (!SERVICE_KEY) return json({ error: "Payments cannot be recorded yet" }, 503);
  if (!WEBHOOK_SECRET) return json({ error: "Webhook is not configured yet" }, 503);

  const raw = await req.text();
  const ok = await verifySignature(raw, req.headers.get("X-Razorpay-Signature"));
  if (!ok) return json({ error: "Bad signature" }, 400);

  let event: {
    event?: string;
    payload?: { payment?: { entity?: WebhookPayment } };
  };
  try {
    event = JSON.parse(raw);
  } catch {
    return json({ error: "Bad request" }, 400);
  }



  if (event.event !== "payment.captured") return json({ ok: true }, 200);

  const payment = event.payload?.payment?.entity;
  const paymentId = String(payment?.id ?? "");
  const orderId = String(payment?.order_id ?? "");
  const amountPaise = Number(payment?.amount);
  const captured = payment?.status === "captured" || payment?.captured === true;
  if (!paymentId || !orderId || !Number.isFinite(amountPaise) || amountPaise <= 0 || !captured) {
    return json({ ok: true }, 200);
  }

  const userId = String((payment?.notes?.user_id as string | undefined) ?? "").trim();
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(userId)) {
    console.warn("webhook: payment without a user note, left for claim", paymentId, orderId);
    return json({ ok: true, unowned: true }, 200);
  }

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

    console.error("webhook insert failed", saved.status, await saved.text().catch(() => ""));
    return json({ ok: false }, 500);
  }

  return json({ ok: true, payment_id: paymentId }, 200);
});
