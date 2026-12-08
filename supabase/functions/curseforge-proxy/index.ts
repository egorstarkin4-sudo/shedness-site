// Shedness Launcher — Secure CurseForge Core API v1 Proxy (Supabase Edge Function)
// Deploy:
//   supabase secrets set CURSEFORGE_API_KEY="YOUR_KEY"
//   supabase functions deploy curseforge-proxy --no-verify-jwt

const CF_BASE = "https://api.curseforge.com/v1";

// Strict whitelist of read-only CurseForge GET paths used by Shedness Launcher
const ALLOWED_PATH_RE =
  /^\/(mods\/search|mods\/[0-9]+\/files|mods\/[0-9]+\/files\/[0-9]+\/download-url)$/;

// Lightweight per-IP sliding-window rate limiter (60 req / 60s)
const RATE_LIMIT_MAX = 60;
const RATE_LIMIT_WINDOW_MS = 60_000;
const rateBuckets = new Map<string, number[]>();

function isRateLimited(ip: string): boolean {
  const now = Date.now();
  const prev = rateBuckets.get(ip) ?? [];
  const recent = prev.filter((t) => now - t < RATE_LIMIT_WINDOW_MS);
  if (recent.length >= RATE_LIMIT_MAX) {
    rateBuckets.set(ip, recent);
    return true;
  }
  recent.push(now);
  rateBuckets.set(ip, recent);
  if (rateBuckets.size > 2000) {
    for (const [k, v] of rateBuckets) {
      if (v.length === 0 || now - v[v.length - 1] >= RATE_LIMIT_WINDOW_MS) {
        rateBuckets.delete(k);
      }
    }
  }
  return false;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "GET") {
    return new Response(JSON.stringify({ error: "METHOD_NOT_ALLOWED" }), {
      status: 405,
      headers: { "Content-Type": "application/json" },
    });
  }

  const cfKey = Deno.env.get("CURSEFORGE_API_KEY")?.trim() ?? "";
  if (!cfKey) {
    return new Response(JSON.stringify({ error: "PROXY_NOT_CONFIGURED" }), {
      status: 503,
      headers: { "Content-Type": "application/json" },
    });
  }

  const clientIp =
    req.headers.get("cf-connecting-ip") ??
    req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ??
    "unknown";

  if (isRateLimited(clientIp)) {
    return new Response(JSON.stringify({ error: "RATE_LIMITED" }), {
      status: 429,
      headers: { "Content-Type": "application/json", "Retry-After": "60" },
    });
  }

  const url = new URL(req.url);
  // Strip "/functions/v1/curseforge-proxy" or "/curseforge-proxy" prefix
  let subPath = url.pathname;
  const marker = "/curseforge-proxy";
  const idx = subPath.indexOf(marker);
  if (idx >= 0) {
    subPath = subPath.slice(idx + marker.length);
  }
  if (!ALLOWED_PATH_RE.test(subPath)) {
    return new Response(JSON.stringify({ error: "FORBIDDEN_PATH" }), {
      status: 403,
      headers: { "Content-Type": "application/json" },
    });
  }

  const upstreamUrl = `${CF_BASE}${subPath}${url.search}`;
  try {
    const upstream = await fetch(upstreamUrl, {
      method: "GET",
      headers: {
        "x-api-key": cfKey,
        Accept: "application/json",
      },
    });
    const body = await upstream.text();
    return new Response(body, {
      status: upstream.status,
      headers: {
        "Content-Type": "application/json",
        "Cache-Control": upstream.ok ? "public, max-age=60" : "no-store",
      },
    });
  } catch {
    return new Response(JSON.stringify({ error: "UPSTREAM_ERROR" }), {
      status: 502,
      headers: { "Content-Type": "application/json" },
    });
  }
});
