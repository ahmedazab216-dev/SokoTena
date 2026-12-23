import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const respond = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

function backendSecretKey(): string | null {
  const raw = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (raw) {
    try {
      const keys = JSON.parse(raw) as Record<string, unknown>;
      const key = keys["soko_link_backend_new_key"];
      if (typeof key === "string" && key.length > 0) return key;
    } catch (error) {
      console.error("Could not parse Supabase secret-key dictionary", error);
    }
  }
  return Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? null;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return respond({ error: "Method not allowed" }, 405);
  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const secretKey = backendSecretKey();
  if (!url || !anonKey || !secretKey) return respond({ error: "Private listing storage is not configured." }, 503);
  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) return respond({ error: "Please sign in first." }, 401);
  const userClient = createClient(url, anonKey, { global: { headers: { Authorization: authorization } } });
  const { data: { user }, error: authError } = await userClient.auth.getUser();
  if (authError || !user) return respond({ error: "Your session has expired. Please sign in again." }, 401);
  let body: Record<string, unknown>;
  try { body = await req.json() as Record<string, unknown>; } catch { return respond({ error: "Invalid request." }, 400); }
  if (body.mode !== "prepare") return respond({ error: "Unsupported media operation." }, 400);

  const { data: profile, error: profileError } = await userClient.from("profiles")
    .select("role").eq("id", user.id).maybeSingle();
  if (profileError || !profile || !["customer", "seller", "admin", "owner"].includes(String(profile.role))) {
    return respond({ error: "Seller access has not been approved." }, 403);
  }

  const admin = createClient(url, secretKey);
  const bucket = "sokotena-product-staging";
  const { data: existingBucket, error: bucketError } = await admin.storage.getBucket(bucket);
  const bucketOptions = {
    public: false,
    fileSizeLimit: 15 * 1024 * 1024,
    allowedMimeTypes: ["image/jpeg", "image/png", "image/webp", "image/heic", "video/mp4", "video/quicktime", "video/webm"],
  };
  if (!existingBucket) {
    const { error: createError } = await admin.storage.createBucket(bucket, bucketOptions);
    if (createError) {
      const { data: racedBucket, error: racedError } = await admin.storage.getBucket(bucket);
      if (racedError || !racedBucket) {
        console.error("Could not create private listing media bucket", {
          bucketError: bucketError?.message?.slice(0, 160),
          createError: createError.message.slice(0, 200),
        });
        return respond({ error: "Private listing storage could not be initialized. Please try again." }, 503);
      }
    }
  }
  // Do not trust a pre-existing bucket's configuration. Enforce private access
  // and the expected limits on every preparation request, then verify the result.
  const { error: updateBucketError } = await admin.storage.updateBucket(bucket, bucketOptions);
  if (updateBucketError) {
    console.error("Could not enforce private listing media bucket settings", updateBucketError.message.slice(0, 180));
    return respond({ error: "Private listing storage settings could not be verified. Please try again." }, 503);
  }
  const { data: verifiedBucket, error: verifyBucketError } = await admin.storage.getBucket(bucket);
  if (verifyBucketError || !verifiedBucket || verifiedBucket.public !== false) {
    console.error("Private listing media bucket verification failed", verifyBucketError?.message ?? "Bucket is missing or public.");
    return respond({ error: "Private listing storage is not safely configured. Please contact support." }, 503);
  }
  return respond({ ready: true, bucket, private: true });
});