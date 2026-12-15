# Implementation status (unverified build)
This environment had no Flutter/Deno/Postgres toolchain, so nothing here has been compiled or executed. Run CI locally first and expect small fixes.

Done: schema, RLS, atomic holds, idempotent confirm, cancellation/refund calc, audit triggers, storage policies, 4 Edge Functions, SQL + Deno + Flutter tests, CI/CD, mobile browse/detail/book/cancel, admin login+MFA, dashboard/trips/bookings/complaints/audit tables.

Still to build: admin forms (create/edit trips, departures, pricing, staff assignment, refund actions, complaint resolution), staff-scoped views, traveler profile/notifications/reviews/complaint UIs, push notifications, Stripe refund API call, forgot-password flow, integration tests against a running Supabase, platform folders via `flutter create`.
