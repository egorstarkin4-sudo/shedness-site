export async function verifyTurnstile(
  token: string | undefined,
  _remoteIp: string,
): Promise<{ ok: boolean; error?: string }> {
  const secret = (Deno.env.get("TURNSTILE_SECRET_KEY") ?? "")
    .trim()
    .replace(/^["']|["']$/g, "")
    .trim();

  if (!secret) {
    if (Deno.env.get("ALLOW_DEV_TURNSTILE_BYPASS") === "true") {
      return { ok: true };
    }
    return { ok: false, error: "Captcha verification is not configured" };
  }

  const cleanToken = (token ?? "").trim();
  if (!cleanToken || cleanToken.length < 10 || cleanToken.length > 2048) {
    return { ok: false, error: "Captcha token missing or invalid" };
  }

  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), 8000);

  try {
    const res = await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        secret,
        response: cleanToken,
      }),
      signal: controller.signal,
    });

    const rawText = await res.text();
    let result: { success?: boolean; "error-codes"?: string[] } | null = null;
    try {
      result = JSON.parse(rawText);
    } catch {
      result = null;
    }

    if (!res.ok || !result) {
      const codes = result?.["error-codes"]?.join(", ") || rawText.slice(0, 120);
      console.warn("Turnstile HTTP error:", res.status, codes);
      return {
        ok: false,
        error: `Captcha verify HTTP ${res.status}${codes ? `: ${codes}` : ""}`,
      };
    }

    if (!result.success) {
      const codes = result["error-codes"] ?? [];
      console.warn("Turnstile verify rejected:", codes);
      if (codes.includes("invalid-input-secret") || codes.includes("missing-input-secret")) {
        return { ok: false, error: "Turnstile secret key invalid on server" };
      }
      if (codes.includes("timeout-or-duplicate")) {
        return { ok: false, error: "Captcha expired, please retry" };
      }
      return { ok: false, error: `Captcha failed (${codes.join(", ") || "rejected"})` };
    }

    return { ok: true };
  } catch (err) {
    console.warn("Turnstile fetch error:", err instanceof Error ? err.message : String(err));
    return { ok: false, error: "Captcha verification timeout" };
  } finally {
    clearTimeout(timeoutId);
  }
}
