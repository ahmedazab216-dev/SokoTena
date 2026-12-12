// Deploy with Supabase Edge Functions. Configure a Database Webhook on
// public.user_notifications INSERT to POST the row payload to this function.
// Required secrets: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY,
// FCM_SERVICE_ACCOUNT_JSON, and PUSH_WEBHOOK_SECRET.
import { createClient } from "npm:@supabase/supabase-js@2";
import { SignJWT, importPKCS8 } from "npm:jose@5.9.6";

const corsHeaders = { "content-type": "application/json" };
const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: corsHeaders });

async function accessToken(serviceAccount: Record<string, string>) {
  const key = await importPKCS8(serviceAccount.private_key, "RS256");
  const now = Math.floor(Date.now() / 1000);
  const assertion = await new SignJWT({
    scope: "https://www.googleapis.com/auth/firebase.messaging",
  })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(serviceAccount.client_email)
    .setSubject(serviceAccount.client_email)
    .setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt(now)
    .setExpirationTime(now + 3600)
    .sign(key);

  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!response.ok) throw new Error("Google OAuth token request failed");
  const result = await response.json();
  return result.access_token as string;
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return json(405, { error: "Method not allowed" });
  const expectedSecret = Deno.env.get("PUSH_WEBHOOK_SECRET");
  if (!expectedSecret || request.headers.get("x-sokolink-webhook-secret") !== expectedSecret) {
    return json(401, { error: "Unauthorized" });
  }

  try {
    const payload = await request.json();
    const row = payload?.record ?? payload?.data?.record ?? payload;
    if (!row?.id || !row?.recipient_id || !row?.title || !row?.body) {
      return json(400, { error: "Missing notification record fields" });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const serviceAccount = JSON.parse(Deno.env.get("FCM_SERVICE_ACCOUNT_JSON")!);
    const projectId = serviceAccount.project_id as string;
    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: tokens, error } = await admin
      .from("push_device_tokens")
      .select("id,fcm_token")
      .eq("user_id", row.recipient_id);
    if (error) throw error;
    if (!tokens?.length) return json(200, { sent: 0, reason: "No registered devices" });

    const bearer = await accessToken(serviceAccount);
    let sent = 0;
    let skipped = 0;
    const staleIds: string[] = [];
    for (const token of tokens) {
      const { data: previous } = await admin
        .from("push_delivery_attempts")
        .select("id,status,attempts")
        .eq("notification_id", row.id)
        .eq("device_token_id", token.id)
        .maybeSingle();
      if (previous?.status === "sent") {
        skipped++;
        continue;
      }
      const attemptPayload = {
        notification_id: row.id,
        device_token_id: token.id,
        status: "pending",
        attempts: Number(previous?.attempts ?? 0) + 1,
        last_error: null,
        updated_at: new Date().toISOString(),
      };
      const { error: attemptError } = await admin
        .from("push_delivery_attempts")
        .upsert(attemptPayload, { onConflict: "notification_id,device_token_id" });
      if (attemptError) throw attemptError;

      const safeTitle = ["payment_update", "commission_pending", "commission_payable"].includes(row.notification_type)
        ? "SokoLink account update"
        : row.title;
      const safeBody = ["payment_update", "commission_pending", "commission_payable"].includes(row.notification_type)
        ? "There is an update in your SokoLink account. Sign in to view details."
        : row.body;
      let response: Response | null = null;
      let detail = "";
      for (let attempt = 0; attempt < 3; attempt++) {
        try {
          response = await fetch(
            `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
            {
              method: "POST",
              headers: {
                authorization: `Bearer ${bearer}`,
                "content-type": "application/json",
              },
              body: JSON.stringify({
                message: {
                  token: token.fcm_token,
                  notification: { title: safeTitle, body: safeBody },
                  data: {
                    notification_id: String(row.id),
                    notification_type: String(row.notification_type ?? "update"),
                  },
                  android: {
                    priority: "HIGH",
                    notification: { channel_id: "sokolink_updates" },
                  },
                },
              }),
            },
          );
          if (response.ok) break;
          detail = await response.text();
          if (response.status < 500 && response.status !== 429) break;
        } catch (sendError) {
          detail = String(sendError);
          response = null;
        }
        if (attempt < 2) await new Promise((resolve) => setTimeout(resolve, 500 * (attempt + 1)));
      }

      if (response?.ok) {
        sent++;
        await admin.from("push_delivery_attempts")
          .update({ status: "sent", last_error: null, updated_at: new Date().toISOString() })
          .eq("notification_id", row.id).eq("device_token_id", token.id);
      } else {
        await admin.from("push_delivery_attempts")
          .update({ status: "failed", last_error: detail.slice(0, 500), updated_at: new Date().toISOString() })
          .eq("notification_id", row.id).eq("device_token_id", token.id);
        if (detail.includes("UNREGISTERED") || detail.includes("registration-token-not-registered")) {
          staleIds.push(token.id);
        }
      }
    }

    if (staleIds.length) {
      await admin.from("push_device_tokens").delete().in("id", staleIds);
    }
    return json(200, { sent, skipped, staleTokensRemoved: staleIds.length });
  } catch (error) {
    console.error("FCM send failed", error);
    return json(500, { error: "Push delivery failed" });
  }
});
