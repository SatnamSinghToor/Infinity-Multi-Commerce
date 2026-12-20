// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for index.

import "jsr:@supabase/functions-js/edge-runtime.d.ts";

























const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;


const PHONE_LIMIT = 8;
const IP_LIMIT = 40;
const WINDOW_SECONDS = 15 * 60;

function json(body: unknown, status: number, extra: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", ...extra },
  });
}

async function sha256Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return Array.from(new Uint8Array(digest)).map((b) => b.toString(16).padStart(2, "0")).join("");
}


async function overLimit(key: string, limit: number): Promise<boolean> {
  try {
    const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/login_rate_hit`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        apikey: SERVICE_ROLE_KEY,
        Authorization: `Bearer ${SERVICE_ROLE_KEY}`,
      },
      body: JSON.stringify({ p_key: key, p_limit: limit, p_window_seconds: WINDOW_SECONDS }),
    });
    if (!res.ok) return false;
    return (await res.json()) === true;
  } catch {
    return false;
  }
}

function clientIp(req: Request): string {
  const forwarded = req.headers.get("x-forwarded-for") ?? "";
  return forwarded.split(",")[0].trim() || req.headers.get("cf-connecting-ip") || "unknown";
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }

  let phone = "";
  let password = "";
  try {
    const body = await req.json();
    phone = String(body?.phone ?? "");
    password = String(body?.password ?? "");
  } catch {
    return json({ error: "invalid_request" }, 400);
  }

  if (!phone || !password) {
    return json({ error: "invalid_request" }, 400);
  }

  const digits = phone.replace(/\D/g, "").slice(-10);
  const ip = clientIp(req);
  const [phoneBlocked, ipBlocked] = await Promise.all([
    overLimit(`phone:${await sha256Hex(digits)}`, PHONE_LIMIT),
    overLimit(`ip:${await sha256Hex(ip)}`, IP_LIMIT),
  ]);
  if (phoneBlocked || ipBlocked) {
    return json({ error: "too_many_attempts" }, 429, { "Retry-After": String(WINDOW_SECONDS) });
  }

  const lookup = await fetch(`${SUPABASE_URL}/rest/v1/rpc/auth_email_for_phone`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      apikey: SERVICE_ROLE_KEY,
      Authorization: `Bearer ${SERVICE_ROLE_KEY}`,
    },
    body: JSON.stringify({ p_phone: phone }),
  });

  if (!lookup.ok) {
    return json({ error: "lookup_failed" }, 500);
  }

  const rows = await lookup.json();
  const row = Array.isArray(rows) ? rows[0] : null;
  const matchCount = Number(row?.match_count ?? 0);



  if (matchCount > 1) {
    return json({ error: "multiple_accounts" }, 409);
  }




  const known = matchCount === 1 && Boolean(row?.email);
  const email = known ? String(row.email) : `no-account-${crypto.randomUUID()}@invalid.local`;

  const signIn = await fetch(`${SUPABASE_URL}/auth/v1/token?grant_type=password`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      apikey: ANON_KEY,
      Authorization: `Bearer ${ANON_KEY}`,

      "X-Forwarded-For": ip,
    },
    body: JSON.stringify({ email, password }),
  });

  const session = await signIn.text();
  if (!known || !signIn.ok) {
    return json({ error: "invalid_credentials" }, 400);
  }



  return new Response(session, {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
});
