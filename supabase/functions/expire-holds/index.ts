// Invoke on a schedule (pg_cron / Supabase Cron). Protected by a shared secret.
import { json, serviceClient, timingSafeEqual } from "../_shared/mod.ts";

Deno.serve(async (req) => {
  const secret = Deno.env.get("CRON_SECRET") ?? "";
  const given = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
  if (!secret || !timingSafeEqual(secret, given)) return json({ error: "unauthorized" }, 401);
  const { data, error } = await serviceClient().rpc("expire_holds");
  if (error) return json({ error: "failed" }, 500);
  return json({ expired: data });
});
