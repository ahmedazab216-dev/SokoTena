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
  const { data: profile, error: profileError } = await userClient.from("profiles")
    .select("role").eq("id", user.id).maybeSingle();
  if (profileError || !profile || !["customer", "seller", "admin", "owner"].includes(String(profile.role))) {
    return respond({ error: "Seller access has not been approved." }, 403);
  }

  const admin = createClient(url, secretKey);

  // Owner-only promotion for legacy listings that still reference private
  // staging media. The public catalogue URL is written only after every copy
  // succeeds; originals are retained so a failed/partial operation is safe.
  if (body.mode === "owner_publish") {
    if (profile.role !== "owner") return respond({ error: "Only the company owner can publish pending listings." }, 403);
    const productId = typeof body.product_id === "string" ? body.product_id.trim() : "";
    if (!/^[0-9a-f-]{36}$/i.test(productId)) return respond({ error: "A valid listing ID is required." }, 400);
    const { data: product, error: productError } = await userClient.from("products")
      .select("id,seller_id,image_url,image_urls,video_url")
      .eq("id", productId).maybeSingle();
    if (productError || !product) return respond({ error: "The listing could not be found." }, 404);

    const stagingPrefix = "sokolink-staging://";
    const sourceImages = Array.isArray(product.image_urls)
      ? product.image_urls.filter((value: unknown): value is string => typeof value === "string" && value.length > 0)
      : [];
    if (typeof product.image_url === "string" && product.image_url.length > 0 && !sourceImages.includes(product.image_url)) {
      sourceImages.unshift(product.image_url);
    }
    if (sourceImages.length === 0) return respond({ error: "At least one listing photo is required before publishing." }, 422);

    const publicImages: string[] = [];
    for (const imageUrl of sourceImages) {
      if (!imageUrl.startsWith(stagingPrefix)) {
        publicImages.push(imageUrl);
        continue;
      }
      const sourcePath = imageUrl.slice(stagingPrefix.length);
      if (!sourcePath.startsWith(String(product.seller_id) + "/")) {
        return respond({ error: "The listing contains a media path that does not belong to its seller." }, 403);
      }
      const fileName = sourcePath.split("/").pop() ?? "listing-media";
      const targetPath = "owner-published/" + productId + "/" + crypto.randomUUID() + "-" + fileName;
      const { error: copyError } = await admin.storage.from("sokotena-product-staging")
        .copy(sourcePath, targetPath, { destinationBucket: "sokotena-products" });
      if (copyError) {
        console.error("Owner listing image promotion failed", { productId, message: copyError.message.slice(0, 180) });
        return respond({ error: "A private listing photo could not be promoted safely. The listing remains unchanged." }, 503);
      }
      publicImages.push(admin.storage.from("sokotena-products").getPublicUrl(targetPath).data.publicUrl);
    }

    let publicVideoUrl: string | null = typeof product.video_url === "string" && product.video_url.length > 0
      ? product.video_url : null;
    if (publicVideoUrl?.startsWith(stagingPrefix)) {
      const sourcePath = publicVideoUrl.slice(stagingPrefix.length);
      if (!sourcePath.startsWith(String(product.seller_id) + "/")) {
        return respond({ error: "The listing video path does not belong to its seller." }, 403);
      }
      const fileName = sourcePath.split("/").pop() ?? "listing-video";
      const targetPath = "owner-published/" + productId + "/video-" + crypto.randomUUID() + "-" + fileName;
      const { error: copyError } = await admin.storage.from("sokotena-product-staging")
        .copy(sourcePath, targetPath, { destinationBucket: "sokotena-products" });
      if (copyError) {
        console.error("Owner listing video promotion failed", { productId, message: copyError.message.slice(0, 180) });
        return respond({ error: "The private listing video could not be promoted safely. The listing remains unchanged." }, 503);
      }
      publicVideoUrl = admin.storage.from("sokotena-products").getPublicUrl(targetPath).data.publicUrl;
    }

    const { data: updated, error: updateError } = await userClient.from("products").update({
      image_url: publicImages[0],
      image_urls: publicImages,
      video_url: publicVideoUrl,
      is_active: true,
      moderation_status: "approved",
      moderation_reason: null,
      moderation_reviewed_at: new Date().toISOString(),
    }).eq("id", productId).eq("seller_id", product.seller_id).select("id").maybeSingle();
    if (updateError || !updated) {
      console.error("Owner listing promotion could not finalize", {
        productId, message: updateError?.message?.slice(0, 180) ?? "No row updated",
      });
      return respond({ error: "Media was copied, but the listing could not be safely published. The original private files remain intact." }, 503);
    }
    return respond({ approved: true, product_id: productId, image_urls: publicImages, video_url: publicVideoUrl });
  }

  if (body.mode !== "prepare") return respond({ error: "Unsupported media operation." }, 400);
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