import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

function valuesFrom(req: Request, bodyText: string) {
  const p = new URL(req.url).searchParams;
  if (bodyText) {
    try {
      const body = JSON.parse(bodyText);
      for (const [key, value] of Object.entries(body)) if (typeof value === "string" || typeof value === "number") p.set(key, String(value));
    } catch {
      for (const [key, value] of new URLSearchParams(bodyText)) p.set(key, value);
    }
  }
  const lower = new Map([...p.entries()].map(([k, v]) => [k.toLowerCase(), v]));
  return {
    trackingId: lower.get("ordertrackingid") ?? lower.get("tracking_id") ?? "",
    merchantReference: lower.get("ordermerchantreference") ?? lower.get("merchant_reference") ?? "",
    notificationType: lower.get("ordernotificationtype") ?? lower.get("notification_type") ?? "",
  };
}

Deno.serve(async (req) => {
  if (req.method !== "GET" && req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const textBody = req.method === "POST" ? await req.text() : "";
  const values = valuesFrom(req, textBody);
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const consumerKey = Deno.env.get("PESAPAL_CONSUMER_KEY");
  const consumerSecret = Deno.env.get("PESAPAL_CONSUMER_SECRET");
  const baseUrl = (Deno.env.get("PESAPAL_BASE_URL") ?? "https://cybqa.pesapal.com/pesapalv3").replace(/\/$/, "");
  const callback = new URL(req.url).searchParams.get("flow") === "return";
  if (!supabaseUrl || !serviceKey || !consumerKey || !consumerSecret) return json({ error: "Server configuration missing" }, 503);

  let verified = false;
  if (values.trackingId && values.merchantReference) {
    try {
      const admin = createClient(supabaseUrl, serviceKey);
      const { data: attempt } = await admin.from("pesapal_payment_attempts")
        .select("order_id,tracking_id,merchant_reference,amount_tzs,status")
        .eq("merchant_reference", values.merchantReference).maybeSingle();
      if (attempt && (!attempt.tracking_id || attempt.tracking_id === values.trackingId)) {
        const auth = await fetch(`${baseUrl}/api/Auth/RequestToken`, {
          method: "POST", headers: { "content-type": "application/json", Accept: "application/json" },
          body: JSON.stringify({ consumer_key: consumerKey, consumer_secret: consumerSecret }),
        });
        if (!auth.ok) throw new Error("Pesapal authentication failed");
        const { token } = await auth.json();
        const statusResponse = await fetch(`${baseUrl}/api/Transactions/GetTransactionStatus?orderTrackingId=${encodeURIComponent(values.trackingId)}`, {
          headers: { Accept: "application/json", Authorization: `Bearer ${token}` },
        });
        if (!statusResponse.ok) throw new Error("Pesapal status lookup failed");
        const status = await statusResponse.json();
        const paid = Number(status.status_code) === 1
          && String(status.currency ?? "").toUpperCase() === "TZS"
          && Math.round(Number(status.amount) * 100) === Math.round(Number(attempt.amount_tzs) * 100);
        const failed = Number(status.status_code) === 2 || Number(status.status_code) === 3;
        if (paid || failed) {
          const newStatus = paid ? "paid" : "failed";
          await admin.from("pesapal_payment_attempts").update({
            tracking_id: values.trackingId, status: newStatus, verified_at: new Date().toISOString(),
          }).eq("merchant_reference", values.merchantReference);
          const { error } = await admin.from("orders").update({ payment_status: newStatus })
            .eq("id", attempt.order_id).eq("payment_method", "pesapal");
          if (error) throw error;
          verified = true;
        } else {
          await admin.from("pesapal_payment_attempts").update({ tracking_id: values.trackingId, status: "pending" })
            .eq("merchant_reference", values.merchantReference);
        }
      }
    } catch (error) {
      console.error("Pesapal notification verification failed:", error);
    }
  }

  if (callback) {
    const link = new URL("sokolink://payment-return/");
    if (values.merchantReference) link.searchParams.set("reference", values.merchantReference);
    link.searchParams.set("verified", String(verified));
    return new Response(null, { status: 302, headers: { location: link.toString(), "cache-control": "no-store" } });
  }

  return json({
    orderNotificationType: values.notificationType,
    orderTrackingId: values.trackingId,
    orderMerchantReference: values.merchantReference,
    status: verified ? 200 : 200,
  });
});
