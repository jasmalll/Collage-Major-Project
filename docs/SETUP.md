# Setup
1. Install Flutter (stable), Supabase CLI, Deno. Generate platforms: `docs/PLATFORM_SCAFFOLDING.md`.
2. Backend: `supabase start && supabase db reset` (applies `supabase/migrations/*` and `supabase/seed.sql`).
3. Secrets: `cp .env.example .env`, fill values, `supabase secrets set --env-file .env`. Never commit `.env`.
4. `supabase functions deploy`. Register the `payment-webhook` URL in Stripe (events `checkout.session.completed`, `charge.refunded`).
5. Hold expiry: call `expire-holds` every minute with `Authorization: Bearer $CRON_SECRET`, or enable pg_cron and uncomment the schedule at the end of migration `..02_functions_rls.sql`.
6. First admin: sign up in the app, then `update profiles set role='admin' where id='<uuid>';`. Admins must complete TOTP MFA (RLS needs an `aal2` session).

## Run
Traveler app (repo root):
```bash
flutter pub get
flutter run --dart-define=SUPABASE_URL=<url> --dart-define=SUPABASE_ANON_KEY=<anon key>
```
Admin web:
```bash
cd admin_web && flutter pub get
flutter run -d chrome --dart-define=SUPABASE_URL=<url> --dart-define=SUPABASE_ANON_KEY=<anon key>
```
Tests: `flutter test` (root), `cd admin_web && flutter test`, `cd packages/tripflow_core && flutter test`, `supabase test db`, `deno test --allow-env supabase/functions/_shared`.
