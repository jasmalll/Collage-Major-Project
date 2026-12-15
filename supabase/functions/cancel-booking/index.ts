import { cors, json, requireUser, serviceClient } from "../_shared/mod.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  const userId = await requireUser(req);
  if (!userId) return json({ error: "unauthorized" }, 401);

  const { booking_id, reason } = await req.json().catch(() => ({}));
  if (!booking_id) return json({ error: "invalid_input" }, 400);

  const { data, error } = await serviceClient().rpc("cancel_booking", {
    p_booking: booking_id, p_user: userId, p_reason: String(reason ?? "").slice(0, 500),
  });
  if (error) {
    if (error.message.includes("forbidden")) return json({ error: "forbidden" }, 403);
    if (error.message.includes("not_cancellable")) return json({ error: "not_cancellable" }, 409);
    return json({ error: "failed" }, 500);
  }
  return json({ booking: data });
});
