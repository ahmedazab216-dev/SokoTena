const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
  "Access-Control-Allow-Headers": "content-type",
};

function escapeHtml(value: unknown): string {
  return String(value ?? "").replace(/[&<>"']/g, (char) => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
  })[char]!);
}

function respond(html: string, status = 200): Response {
  return new Response(html, {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "public, max-age=120, stale-while-revalidate=300",
      "X-Content-Type-Options": "nosniff",
      "Referrer-Policy": "strict-origin-when-cross-origin",
      "Content-Security-Policy": "default-src 'none'; img-src https: data:; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
    },
  });
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") {
    return new Response(null, { headers: corsHeaders });
  }
  if (request.method !== "GET") {
    return respond("<!doctype html><title>Method not allowed</title>", 405);
  }

  const id = new URL(request.url).searchParams.get("id")?.trim() ?? "";
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(id)) {
    return respond("<!doctype html><title>Invalid SokoLink listing</title><h1>Invalid listing link</h1>", 400);
  }

  const projectUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!projectUrl || !anonKey) {
    console.error("Share page configuration is incomplete.");
    return respond("<!doctype html><title>SokoLink unavailable</title><h1>Please try this listing again later.</h1>", 503);
  }

  try {
    const endpoint = new URL("/rest/v1/products", projectUrl);
    endpoint.searchParams.set("select", "id,name,description,price_tzs,location,image_url,image_urls,condition");
    endpoint.searchParams.set("id", `eq.${id}`);
    endpoint.searchParams.set("is_active", "eq.true");
    endpoint.searchParams.set("moderation_status", "eq.approved");
    endpoint.searchParams.set("country_code", "eq.TZ");
    endpoint.searchParams.set("limit", "1");
    const result = await fetch(endpoint, {
      headers: { apikey: anonKey, Authorization: `Bearer ${anonKey}` },
      signal: AbortSignal.timeout(8000),
    });
    if (!result.ok) {
      console.error("Share listing lookup failed", result.status);
      return respond("<!doctype html><title>SokoLink listing</title><h1>Listing temporarily unavailable</h1>", 503);
    }
    const rows = await result.json();
    const product = Array.isArray(rows) ? rows[0] : null;
    if (!product) {
      return respond("<!doctype html><title>SokoLink listing not found</title><h1>This listing is no longer available.</h1>", 404);
    }

    const name = escapeHtml(product.name);
    const description = escapeHtml(product.description || "View this listing on SokoLink.");
    const location = escapeHtml(product.location || "Tanzania");
    const price = escapeHtml(product.price_tzs);
    const image = String(product.image_url || product.image_urls?.[0] || "");
    const safeImage = /^https:\/\//i.test(image) ? escapeHtml(image) : "";
    const pageUrl = escapeHtml(request.url);
    const appLink = `sokolink://product/${id}`;
    const installUrl = "https://github.com/ahmedazab216-dev/SokoTena/releases/latest/download/app-release.apk";
    const html = `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${name} | SokoLink Tanzania</title>
<meta name="description" content="${description}">
<meta property="og:type" content="product"><meta property="og:title" content="${name} | SokoLink">
<meta property="og:description" content="TZS ${price} • ${location}">
<meta property="og:url" content="${pageUrl}">${safeImage ? `<meta property="og:image" content="${safeImage}"><meta name="twitter:card" content="summary_large_image">` : '<meta name="twitter:card" content="summary">' }
<style>body{font:16px/1.5 system-ui,Arial,sans-serif;margin:0;background:#f6f8f4;color:#17351f}main{max-width:640px;margin:24px auto;padding:20px;background:white;border-radius:16px}img{width:100%;height:auto;max-height:360px;object-fit:contain;background:#f3f3f3;border-radius:12px}h1{font-size:1.35rem}.price{font-size:1.25rem;font-weight:700;color:#0b5d1e}.actions a{display:block;margin:12px 0;padding:13px;text-align:center;border-radius:10px;background:#0b5d1e;color:white;text-decoration:none;font-weight:700}.actions a.secondary{background:#f4d21f;color:#17351f}.muted{color:#657268;font-size:.9rem}</style></head>
<body><main>${safeImage ? `<img src="${safeImage}" alt="" loading="lazy" decoding="async">` : ""}
<h1>${name}</h1><p class="price">TZS ${price}</p><p>${description}</p><p class="muted">${location} • Tanzania</p>
<div class="actions"><a href="${appLink}">Open in SokoLink app</a><a class="secondary" href="${installUrl}">Download SokoLink for Android</a></div>
<p class="muted">Shared from SokoLink, a Tanzania marketplace.</p></main></body></html>`;
    return respond(html);
  } catch (error) {
    console.error("Share listing page failed", error instanceof Error ? error.name : "unknown");
    return respond("<!doctype html><title>SokoLink listing</title><h1>Could not load this listing. Please try again.</h1>", 503);
  }
});
