import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) return json({ error: "Sign in required" }, 401);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const consumerKey = Deno.env.get("PESAPAL_CONSUMER_KEY");
  const consumerSecret = Deno.env.get("PESAPAL_CONSUMER_SECRET");
  const ipnId = Deno.env.get("PESAPAL_IPN_ID");
  const baseUrl = (Deno.env.get("PESAPAL_BASE_URL") ?? "https://cybqa.pesapal.com/pesapalv3").replace(/\/$/, "");
  if (!supabaseUrl || !anonKey || !serviceKey || !consumerKey || !consumerSecret || !ipnId) {
    return json({ error: "Pesapal is not configured on the server" }, 503);
  }

  const userClient = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: authorization } } });
  const { data: { user }, error: authError } = await userClient.auth.getUser();
  if (authError || !user) return json({ error: "Invalid session" }, 401);

  let body: { order_id?: string };
  try { body = await req.json(); } catch { return json({ error: "Invalid JSON" }, 400); }
  if (!body.order_id || !/^[0-9a-f-]{36}$/i.test(body.order_id)) return json({ error: "Invalid order_id" }, 400);

  const admin = createClient(supabaseUrl, serviceKey);
  const { data: order, error: orderError } = await userClient.from("orders")
    .select("id,customer_id,customer_name,customer_phone,total_tzs,payment_method,payment_status")
    .eq("id", body.order_id).eq("customer_id", user.id).maybeSingle();
  if (orderError || !order) return json({ error: "Order not found" }, 404);
  if (order.payment_method !== "pesapal" || !Number.isSafeInteger(Number(order.total_tzs)) || Number(order.total_tzs) <= 0) {
    return json({ error: "Order is not eligible for Pesapal payment" }, 400);
  }

  const merchantReference = `SL-${order.id.replaceAll("-", "").slice(0, 20)}`;
  const { data: existing } = await admin.from("pesapal_payment_attempts")
    .select("merchant_reference,tracking_id,status").eq("order_id", order.id).maybeSingle();
  if (existing?.tracking_id && existing.status !== "failed") {
    return json({ error: "A payment attempt already exists. Check your orders before retrying." }, 409);
  }
  const { error: attemptError } = await admin.from("pesapal_payment_attempts").upsert({
    order_id: order.id, customer_id: user.id, merchant_reference: merchantReference,
    amount_tzs: Number(order.total_tzs), status: "initiated", tracking_id: null, verified_at: null,
  }, { onConflict: "order_id" });
  // The table intentionally has no order_id uniqueness constraint, so create a new row instead.
  if (attemptError) {
    const { error: insertError } = await admin.from("pesapal_payment_attempts").insert({
      order_id: order.id, customer_id: user.id, merchant_reference: merchantReference,
      amount_tzs: Number(order.total_tzs), status: "initiated",
    });
    if (insertError) return json({ error: "Could not create payment record" }, 500);
  }

  const callbackUrl = `${supabaseUrl}/functions/v1/pesapal-notify?flow=return`;
  try {
    const tokenResponse = await fetch(`${baseUrl}/api/Auth/RequestToken`, {
      method: "POST", headers: { "content-type": "application/json", Accept: "application/json" },
      body: JSON.stringify({ consumer_key: consumerKey, consumer_secret: consumerSecret }),
    });
    if (!tokenResponse.ok) throw new Error("Pesapal authentication failed");
    const { token } = await tokenResponse.json();
    if (!token) throw new Error("Pesapal did not return an access token");

    const [firstName, ...lastParts] = String(order.customer_name ?? "Customer").trim().split(/\s+/);
    const submitResponse = await fetch(`${baseUrl}/api/Transactions/SubmitOrderRequest`, {
      method: "POST",
      headers: { "content-type": "application/json", Accept: "application/json", Authorization: `Bearer ${token}` },
      body: JSON.stringify({
        id: merchantReference, currency: "TZS", amount: Number(order.total_tzs),
        description: `SokoLink order ${merchantReference}`, callback_url: callbackUrl,
        notification_id: ipnId,
        billing_address: {
          email_address: user.email ?? "", phone_number: String(order.customer_phone ?? ""),
          country_code: "TZ", first_name: firstName || "Customer", last_name: lastParts.join(" ") || firstName || "Customer",
          line_1: "Tanzania", city: "Tanzania", zip_code: "",
        },
      }),
    });
    if (!submitResponse.ok) throw new Error("Pesapal could not create the checkout session");
    const result = await submitResponse.json();
    if (!result.redirect_url || !result.order_tracking_id) throw new Error("Pesapal returned an incomplete checkout session");
    const { error: updateError } = await admin.from("pesapal_payment_attempts")
      .update({ tracking_id: result.order_tracking_id }).eq("merchant_reference", merchantReference);
    if (updateError) throw new Error("Could not save Pesapal checkout reference");
    await admin.from("orders").update({ payment_status: "initiated" }).eq("id", order.id);
    return json({ redirect_url: result.redirect_url });
  } catch (error) {
    console.error("Pesapal checkout error:", error);
    await admin.from("pesapal_payment_attempts").update({ status: "failed" }).eq("merchant_reference", merchantReference);
    await admin.from("orders").update({ payment_status: "failed" }).eq("id", order.id);
    return json({ error: "Could not start payment. Your order remains visible in My Orders." }, 502);
  }
});
