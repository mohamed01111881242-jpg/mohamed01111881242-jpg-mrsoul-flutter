import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
  "Cache-Control": "public, max-age=300",
};

Deno.serve((req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "GET") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405, headers: { ...cors, "Content-Type": "application/json" },
    });
  }

  // A VAPID public key is intentionally public. The matching private key is
  // never read or returned by this endpoint.
  const publicKey = (Deno.env.get("VAPID_PUBLIC_KEY") || "").trim();
  if (!/^[A-Za-z0-9_-]{80,120}$/.test(publicKey)) {
    return new Response(JSON.stringify({ error: "Web Push is not configured" }), {
      status: 503, headers: { ...cors, "Content-Type": "application/json" },
    });
  }

  return new Response(JSON.stringify({ publicKey }), {
    status: 200, headers: { ...cors, "Content-Type": "application/json" },
  });
});
