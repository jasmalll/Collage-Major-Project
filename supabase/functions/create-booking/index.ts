// Creates an atomic seat hold + payment session. Price is computed in SQL, never from the client.
import { cors, json, requireUser, serviceClient } from "../_shared/mod.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const userId = await requireUser(req);
  if (!userId) return json({ error: "unauthorized" }, 401);

  let body: { departure_id?: string; seats?: number; traveler_details?: unknown[] };
  try { body = await req.json(); } catch { return json({ error: "invalid_json" }, 400); }

  const key = req.headers.get("Idempotency-Key");
  const seats = Number(body.seats);
  if (!key || key.length < 8 || key.length > 100) return json({ error: "idempotency_key_required" }, 400);
  if (!body.departure_id || !Number.isInteger(seats) || seats < 1 || seats > 20) {
    return json({ error: "invalid_input" }, 400);
  }
  const details = Array.isArray(body.traveler_details) ? body.traveler_details.slice(0, 20) : [];

  const db = serviceClient();
  const { data: booking, error } = await db.rpc("hold_seats", {
    p_user: userId, p_departure: body.departure_id, p_seats: seats, p_key: key,
    p_details: details, p_hold_minutes: Number(Deno.env.get("HOLD_MINUTES") ?? 15),
  });
  if (error) {
    const known = ["departure_unavailable", "departure_started", "not_enough_seats", "trip_unavailable"];
    const code = known.find((k) => error.message.includes(k));
    return json({ error: code ?? "booking_failed" }, code ? 409 : 500);
  }

  // Create hosted checkout session with the payment provider (Stripe shown).
  const stripeKey = Deno.env.get("STRIPE_SECRET_KEY");
  if (!stripeKey) return json({ error: "payment_not_configured" }, 500);

  const form = new URLSearchParams({
    mode: "payment",
    "line_items[0][price_data][currency]": String(booking.currency).toLowerCase(),
    "line_items[0][price_data][unit_amount]": String(booking.unit_price_cents),
    "line_items[0][price_data][product_data][name]": `TripFlow booking ${booking.reference}`,
    "line_items[0][quantity]": String(booking.seats),
    "metadata[booking_id]": booking.id,
    "payment_intent_data[metadata][booking_id]": booking.id,
    success_url: Deno.env.get("CHECKOUT_SUCCESS_URL") ?? "tripflow://booking/success",
    cancel_url: Deno.env.get("CHECKOUT_CANCEL_URL") ?? "tripflow://booking/cancel",
    expires_at: String(Math.floor(Date.parse(booking.hold_expires_at) / 1000)),
  });
  const res = await fetch("https://api.stripe.com/v1/checkout/sessions", {
    method: "POST",
    headers: { Authorization: `Bearer ${stripeKey}`, "Content-Type": "application/x-www-form-urlencoded",
               "Idempotency-Key": `${booking.id}` },
    body: form,
  });
  const session = await res.json();
  if (!res.ok) return json({ error: "payment_session_failed" }, 502);

  return json({ booking_id: booking.id, reference: booking.reference, total_cents: booking.total_cents,
                currency: booking.currency, hold_expires_at: booking.hold_expires_at, checkout_url: session.url });
});
