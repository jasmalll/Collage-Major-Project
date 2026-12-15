// Trusted server-side payment verification (Stripe signature scheme). Idempotent.
import { hmacHex, json, serviceClient, timingSafeEqual } from "../_shared/mod.ts";

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  const secret = Deno.env.get("STRIPE_WEBHOOK_SECRET");
  const header = req.headers.get("stripe-signature");
  if (!secret || !header) return json({ error: "unauthorized" }, 401);

  const raw = await req.text();
  const parts = Object.fromEntries(header.split(",").map((p) => p.split("=") as [string, string]));
  const ts = Number(parts["t"]);
  if (!ts || Math.abs(Date.now() / 1000 - ts) > 300) return json({ error: "stale" }, 400);
  const expected = await hmacHex(secret, `${parts["t"]}.${raw}`);
  if (!parts["v1"] || !timingSafeEqual(expected, parts["v1"])) return json({ error: "bad_signature" }, 401);

  const event = JSON.parse(raw);
  const db = serviceClient();

  // Duplicate event guard
  const { error: dupErr } = await db.from("webhook_events")
    .insert({ provider: "stripe", event_id: event.id, payload: event });
  if (dupErr) {
    if (dupErr.code === "23505") return json({ received: true, duplicate: true });
    return json({ error: "storage_error" }, 500);
  }

  if (event.type === "checkout.session.completed" || event.type === "checkout.session.async_payment_succeeded") {
    const s = event.data.object;
    if (s.payment_status === "paid") {
      const { error } = await db.rpc("confirm_booking_payment", {
        p_booking: s.metadata?.booking_id,
        p_provider: "stripe",
        p_provider_payment_id: String(s.payment_intent ?? s.id),
        p_amount: s.amount_total,
        p_currency: s.currency,
        p_raw: s,
      });
      if (error) {
        console.error("confirm failed", error.message);
        // allow provider retry for transient errors; permanent mismatch is recorded as failed
        if (!error.message.includes("amount_mismatch")) {
          await db.from("webhook_events").delete().eq("provider", "stripe").eq("event_id", event.id);
          return json({ error: "processing_failed" }, 500);
        }
      }
    }
  } else if (event.type === "charge.refunded") {
    const pi = event.data.object.payment_intent;
    await db.from("payments").update({ status: "refunded", updated_at: new Date().toISOString() })
      .eq("provider", "stripe").eq("provider_payment_id", pi);
  }
  return json({ received: true });
});
