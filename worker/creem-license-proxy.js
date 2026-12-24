// Zero-dependency Cloudflare Worker proxy for Creem license activation.
// Keeps CREEM_API_KEY strictly server-side — never ship a merchant API key in the macOS binary.
//
// Deploy:
//   wrangler secret put CREEM_API_KEY
//   wrangler deploy worker/creem-license-proxy.js --name agentpulse-license --compatibility-date 2026-01-01

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: corsHeaders() });
    }
    if (url.pathname === "/health") {
      return json({ status: "ok", provider: "creem" }, 200);
    }
    if (request.method !== "POST" || url.pathname !== "/activate") {
      return json({ activated: false, message: "Use POST /activate" }, 404);
    }
    if (!env.CREEM_API_KEY) {
      return json({ activated: false, message: "CREEM_API_KEY not configured on proxy" }, 500);
    }

    let body;
    try {
      body = await request.json();
    } catch {
      return json({ activated: false, message: "Invalid JSON body" }, 400);
    }

    const key = String(body.key || "").trim();
    const instanceName = String(body.instance_name || "Mac").trim().slice(0, 64);
    if (!key) {
      return json({ activated: false, message: "Missing license key" }, 400);
    }

    const upstream = await fetch("https://api.creem.io/v1/licenses/activate", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
        "x-api-key": env.CREEM_API_KEY,
      },
      body: JSON.stringify({ key, instance_name: instanceName }),
    });

    const data = await upstream.json().catch(() => ({}));
    const active = Boolean(upstream.ok && (data.success || data.activated || data.license?.status === "active"));
    return json(
      {
        activated: active,
        instance_id: data.instance?.id || null,
        message: active
          ? "Pro unlocked. Thank you for supporting AgentPulse!"
          : (data.error || data.message || `Activation rejected (HTTP ${upstream.status}).`),
      },
      upstream.ok ? 200 : upstream.status
    );
  },
};

function corsHeaders() {
  return {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type",
  };
}

function json(obj, status) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { "Content-Type": "application/json", ...corsHeaders() },
  });
}
