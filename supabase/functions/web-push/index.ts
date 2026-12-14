import { createClient } from "npm:@supabase/supabase-js@2.118.0";
import webpush from "npm:web-push@3.6.7";

const origin = "https://mol4868.github.io";
const cors = {
  "Access-Control-Allow-Origin": origin,
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};
const respond = (data: unknown, status = 200) =>
  new Response(JSON.stringify(data), { status, headers: cors });

Deno.serve(async req => {
  if (req.method === "OPTIONS") return new Response(null, { headers: cors });
  if (req.method !== "POST") return respond({ error: "method" }, 405);
  try {
    const token = (req.headers.get("Authorization") || "").replace(/^Bearer /i, "");
    if (!token) return respond({ error: "authentication" }, 401);
    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false }
    });
    const { data: { user }, error: authError } = await admin.auth.getUser(token);
    if (authError || !user) return respond({ error: "authentication" }, 401);
    const payload = await req.json();
    if (!["key", "test"].includes(payload.action)) return respond({ error: "action" }, 400);
    const generated = webpush.generateVAPIDKeys();
    const { data, error } = await admin.rpc("web_push_keys", {
      p_public: generated.publicKey, p_private: generated.privateKey
    }).single();
    if (error || !data) return respond({ error: "storage" }, 503);
    if (payload.action === "key") return respond({ publicKey: data.public_key });
    const subscription = payload.subscription;
    if (!subscription || typeof subscription.endpoint !== "string" ||
        !subscription.keys || typeof subscription.keys.p256dh !== "string" ||
        typeof subscription.keys.auth !== "string") return respond({ error: "subscription" }, 400);
    const endpoint = new URL(subscription.endpoint);
    const host = endpoint.hostname;
    const allowed = host === "fcm.googleapis.com" ||
      host === "updates.push.services.mozilla.com" ||
      host === "web.push.apple.com" ||
      host.endsWith(".notify.windows.com");
    if (!allowed || endpoint.protocol !== "https:" || endpoint.port ||
        endpoint.username || endpoint.password) return respond({ error: "endpoint" }, 400);
    const { data: accepted, error: limitError } = await admin.rpc("web_push_allow_test", { p_user: user.id });
    if (limitError) return respond({ error: "storage" }, 503);
    if (!accepted) return respond({ error: "подождите 30 секунд" }, 429);
    await webpush.sendNotification(subscription, JSON.stringify({
      title: "Mol", body: "тестовое push-уведомление", url: origin + "/"
    }), {
      TTL: 60, timeout: 10000,
      vapidDetails: { subject: origin, publicKey: data.public_key, privateKey: data.private_key }
    });
    return respond({ sent: true });
  } catch {
    return respond({ error: "не удалось отправить уведомление" }, 502);
  }
});
