-- Helpers
create or replace function public.current_role_name() returns public.app_role
language sql stable security definer set search_path = public as $$
  select role from public.profiles where id = auth.uid() and is_active
$$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  -- Admin MFA: privileged access requires an aal2 (MFA-verified) session
  select coalesce(public.current_role_name() = 'admin', false)
     and coalesce(auth.jwt() ->> 'aal', '') = 'aal2'
$$;

create or replace function public.is_staff_for_trip(t uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.current_role_name() = 'staff', false)
     and exists (select 1 from public.staff_assignments where staff_id = auth.uid() and trip_id = t)
$$;

-- Prevent users from escalating their own role / active flag
create or replace function public.guard_profile_update() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and not public.is_admin() then
    if new.role is distinct from old.role or new.is_active is distinct from old.is_active then
      raise exception 'not allowed to change role or status';
    end if;
  end if;
  new.updated_at = now();
  return new;
end $$;
create trigger profiles_guard before update on public.profiles
  for each row execute function public.guard_profile_update();

-- Auto-create profile on signup (always traveler)
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name) values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''));
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Booking status history trigger
create or replace function public.log_booking_status() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    insert into booking_status_history(booking_id, from_status, to_status, changed_by)
    values (new.id, null, new.status, auth.uid());
  elsif new.status is distinct from old.status then
    insert into booking_status_history(booking_id, from_status, to_status, changed_by)
    values (new.id, old.status, new.status, auth.uid());
  end if;
  new.updated_at = now();
  return new;
end $$;
create trigger bookings_status_ins after insert on public.bookings
  for each row execute function public.log_booking_status();
create or replace function public.touch_booking() returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end $$;
create trigger bookings_status_upd after update on public.bookings
  for each row when (old.status is distinct from new.status)
  execute function public.log_booking_status();

-- Generic audit trigger for privileged tables
create or replace function public.audit_row() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into audit_logs(actor_id, action, entity, entity_id, before, after)
  values (auth.uid(), tg_op, tg_table_name,
          coalesce((case when tg_op='DELETE' then old.id else new.id end)::text, ''),
          case when tg_op in ('UPDATE','DELETE') then to_jsonb(old) end,
          case when tg_op in ('INSERT','UPDATE') then to_jsonb(new) end);
  return coalesce(new, old);
end $$;
create trigger audit_trips after insert or update or delete on public.trips for each row execute function public.audit_row();
create trigger audit_departures after insert or update or delete on public.departures for each row execute function public.audit_row();
create trigger audit_profiles after update or delete on public.profiles for each row execute function public.audit_row();
create trigger audit_refunds after insert or update on public.refunds for each row execute function public.audit_row();
create trigger audit_complaints after update on public.complaints for each row execute function public.audit_row();

-- ATOMIC HOLD: price computed server-side, seats locked with row lock
create or replace function public.hold_seats(
  p_user uuid, p_departure uuid, p_seats int, p_key text, p_details jsonb, p_hold_minutes int default 15
) returns public.bookings
language plpgsql security definer set search_path = public as $$
declare
  d public.departures; b public.bookings;
begin
  select * into b from bookings where user_id = p_user and idempotency_key = p_key;
  if found then return b; end if;

  select * into d from departures where id = p_departure for update;
  if not found or d.status <> 'scheduled' then raise exception 'departure_unavailable'; end if;
  if d.starts_on <= current_date then raise exception 'departure_started'; end if;
  if d.capacity - d.seats_held - d.seats_booked < p_seats then raise exception 'not_enough_seats'; end if;
  if not exists (select 1 from trips where id = d.trip_id and status = 'published') then
    raise exception 'trip_unavailable';
  end if;

  update departures set seats_held = seats_held + p_seats where id = d.id;

  insert into bookings(user_id, departure_id, seats, unit_price_cents, total_cents, currency,
                       status, hold_expires_at, idempotency_key, traveler_details)
  values (p_user, d.id, p_seats, d.price_cents, d.price_cents * p_seats, d.currency,
          'pending_payment', now() + make_interval(mins => p_hold_minutes), p_key, coalesce(p_details,'[]'))
  returning * into b;
  return b;
end $$;

-- Confirm after verified payment (idempotent)
create or replace function public.confirm_booking_payment(
  p_booking uuid, p_provider text, p_provider_payment_id text, p_amount int, p_currency text, p_raw jsonb
) returns public.bookings
language plpgsql security definer set search_path = public as $$
declare b public.bookings;
begin
  select * into b from bookings where id = p_booking for update;
  if not found then raise exception 'booking_not_found'; end if;
  if b.status = 'confirmed' then return b; end if;       -- duplicate processing guard
  if p_amount <> b.total_cents or upper(p_currency) <> upper(b.currency) then
    update bookings set status = 'failed' where id = b.id and status = 'pending_payment';
    raise exception 'amount_mismatch';
  end if;
  insert into payments(booking_id, provider, provider_payment_id, amount_cents, currency, status, raw)
  values (b.id, p_provider, p_provider_payment_id, p_amount, upper(p_currency), 'succeeded', p_raw)
  on conflict (provider, provider_payment_id) do nothing;

  if b.status = 'pending_payment' then
    update departures set seats_held = seats_held - b.seats, seats_booked = seats_booked + b.seats
      where id = b.departure_id;
  elsif b.status = 'expired' then
    -- paid after hold expired: re-take seats if still available, else flag for refund
    if (select capacity - seats_held - seats_booked from departures where id = b.departure_id for update) >= b.seats then
      update departures set seats_booked = seats_booked + b.seats where id = b.departure_id;
    else
      update bookings set status = 'failed', cancel_reason = 'paid_after_expiry_no_seats' where id = b.id;
      select * into b from bookings where id = b.id;
      return b;
    end if;
  end if;
  update bookings set status = 'confirmed', hold_expires_at = null where id = b.id returning * into b;
  insert into notifications(user_id, title, body, data)
  values (b.user_id, 'Booking confirmed', 'Your booking ' || b.reference || ' is confirmed.', jsonb_build_object('booking_id', b.id));
  return b;
end $$;

-- Release expired holds
create or replace function public.expire_holds() returns int
language plpgsql security definer set search_path = public as $$
declare r record; n int := 0;
begin
  for r in select id, departure_id, seats from bookings
           where status = 'pending_payment' and hold_expires_at < now() for update skip locked loop
    update departures set seats_held = seats_held - r.seats where id = r.departure_id;
    update bookings set status = 'expired' where id = r.id;
    n := n + 1;
  end loop;
  return n;
end $$;

-- Cancellation with policy-based refund calculation
create or replace function public.cancel_booking(p_booking uuid, p_user uuid, p_reason text)
returns public.bookings
language plpgsql security definer set search_path = public as $$
declare b public.bookings; d public.departures; days_left int; pct int := 0; t jsonb; pol jsonb;
begin
  select * into b from bookings where id = p_booking for update;
  if not found then raise exception 'booking_not_found'; end if;
  if b.user_id <> p_user and not public.is_admin() then raise exception 'forbidden'; end if;
  if b.status <> 'confirmed' then raise exception 'not_cancellable'; end if;
  select * into d from departures where id = b.departure_id for update;
  days_left := d.starts_on - current_date;
  select tiers into pol from cancellation_policy where id = 1;
  for t in select * from jsonb_array_elements(pol) order by (value->>'days')::int desc loop
    if days_left >= (t->>'days')::int then pct := (t->>'percent')::int; exit; end if;
  end loop;
  update departures set seats_booked = seats_booked - b.seats where id = d.id;
  update bookings set status = 'cancelled', cancelled_at = now(), cancel_reason = p_reason,
         refund_cents = (b.total_cents * pct / 100) where id = b.id returning * into b;
  if b.refund_cents > 0 then
    insert into refunds(payment_id, booking_id, amount_cents)
    select id, b.id, b.refund_cents from payments where booking_id = b.id and status = 'succeeded' limit 1;
  end if;
  return b;
end $$;

-- Rating aggregate
create or replace function public.refresh_trip_rating() returns trigger
language plpgsql security definer set search_path = public as $$
declare tid uuid := coalesce(new.trip_id, old.trip_id);
begin
  update trips set
    rating_avg = coalesce((select round(avg(rating)::numeric,2) from reviews where trip_id = tid and not is_hidden),0),
    rating_count = (select count(*) from reviews where trip_id = tid and not is_hidden)
  where id = tid;
  return null;
end $$;
create trigger reviews_rating after insert or update or delete on public.reviews
  for each row execute function public.refresh_trip_rating();

-- Review only for own confirmed past booking
create or replace function public.guard_review() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not exists (
    select 1 from bookings b join departures d on d.id = b.departure_id
    where b.id = new.booking_id and b.user_id = new.user_id and b.status = 'confirmed'
      and d.ends_on < current_date and d.trip_id = new.trip_id) then
    raise exception 'review_not_allowed';
  end if;
  return new;
end $$;
create trigger reviews_guard before insert on public.reviews for each row execute function public.guard_review();

-- Lock down privileged functions: only service_role may call
revoke all on function public.hold_seats(uuid,uuid,int,text,jsonb,int) from public, anon, authenticated;
revoke all on function public.confirm_booking_payment(uuid,text,text,int,text,jsonb) from public, anon, authenticated;
revoke all on function public.expire_holds() from public, anon, authenticated;
revoke all on function public.cancel_booking(uuid,uuid,text) from public, anon, authenticated;
grant execute on function public.hold_seats(uuid,uuid,int,text,jsonb,int) to service_role;
grant execute on function public.confirm_booking_payment(uuid,text,text,int,text,jsonb) to service_role;
grant execute on function public.expire_holds() to service_role;
grant execute on function public.cancel_booking(uuid,uuid,text) to service_role;

-- ================= RLS =================
alter table public.profiles enable row level security;
alter table public.trips enable row level security;
alter table public.itinerary_days enable row level security;
alter table public.staff_assignments enable row level security;
alter table public.departures enable row level security;
alter table public.bookings enable row level security;
alter table public.booking_status_history enable row level security;
alter table public.payments enable row level security;
alter table public.webhook_events enable row level security;
alter table public.refunds enable row level security;
alter table public.reviews enable row level security;
alter table public.complaints enable row level security;
alter table public.notifications enable row level security;
alter table public.cancellation_policy enable row level security;
alter table public.audit_logs enable row level security;

-- profiles
create policy profiles_self_read on public.profiles for select using (id = auth.uid() or public.is_admin());
create policy profiles_self_update on public.profiles for update using (id = auth.uid() or public.is_admin()) with check (id = auth.uid() or public.is_admin());

-- trips & itinerary: public read of published, admin full, staff on assigned
create policy trips_read on public.trips for select using (status = 'published' or public.is_admin() or public.is_staff_for_trip(id));
create policy trips_admin_write on public.trips for all using (public.is_admin()) with check (public.is_admin());
create policy trips_staff_update on public.trips for update using (public.is_staff_for_trip(id)) with check (public.is_staff_for_trip(id));

create policy itin_read on public.itinerary_days for select using (
  exists (select 1 from trips t where t.id = trip_id and (t.status='published' or public.is_admin() or public.is_staff_for_trip(t.id))));
create policy itin_admin_write on public.itinerary_days for all using (public.is_admin()) with check (public.is_admin());
create policy itin_staff_write on public.itinerary_days for all using (public.is_staff_for_trip(trip_id)) with check (public.is_staff_for_trip(trip_id));

create policy assign_admin on public.staff_assignments for all using (public.is_admin()) with check (public.is_admin());
create policy assign_self_read on public.staff_assignments for select using (staff_id = auth.uid());

-- departures (counts only mutable via functions; admin may edit price/capacity)
create policy dep_read on public.departures for select using (
  exists (select 1 from trips t where t.id = trip_id and (t.status='published' or public.is_admin() or public.is_staff_for_trip(t.id))));
create policy dep_admin_write on public.departures for all using (public.is_admin()) with check (public.is_admin());

-- bookings: travelers read own; staff read assigned; admin all. Writes only via service role.
create policy bookings_read on public.bookings for select using (
  user_id = auth.uid() or public.is_admin()
  or exists (select 1 from departures d where d.id = departure_id and public.is_staff_for_trip(d.trip_id)));
create policy bhist_read on public.booking_status_history for select using (
  exists (select 1 from bookings b where b.id = booking_id and (b.user_id = auth.uid() or public.is_admin())));

create policy payments_read on public.payments for select using (
  public.is_admin() or exists (select 1 from bookings b where b.id = booking_id and b.user_id = auth.uid()));
create policy refunds_read on public.refunds for select using (
  public.is_admin() or exists (select 1 from bookings b where b.id = booking_id and b.user_id = auth.uid()));
create policy refunds_admin_update on public.refunds for update using (public.is_admin()) with check (public.is_admin());

-- reviews
create policy reviews_read on public.reviews for select using (not is_hidden or user_id = auth.uid() or public.is_admin());
create policy reviews_insert on public.reviews for insert with check (user_id = auth.uid());
create policy reviews_admin on public.reviews for update using (public.is_admin()) with check (public.is_admin());

-- complaints
create policy complaints_read on public.complaints for select using (user_id = auth.uid() or public.is_admin());
create policy complaints_insert on public.complaints for insert with check (user_id = auth.uid() and status = 'open');
create policy complaints_admin on public.complaints for update using (public.is_admin()) with check (public.is_admin());

-- notifications
create policy notif_read on public.notifications for select using (user_id = auth.uid());
create policy notif_update on public.notifications for update using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy policy_read on public.cancellation_policy for select using (true);
create policy policy_admin on public.cancellation_policy for update using (public.is_admin()) with check (public.is_admin());

create policy audit_admin_read on public.audit_logs for select using (public.is_admin());
-- webhook_events: no policies => service role only

-- Column-level hardening: notifications update only read_at
revoke update on public.notifications from authenticated;
grant update (read_at) on public.notifications to authenticated;
revoke update on public.profiles from authenticated;
grant update (full_name, phone, avatar_path, push_token, role, is_active) on public.profiles to authenticated; -- role/is_active guarded by trigger + RLS

-- Storage buckets
insert into storage.buckets (id, name, public) values
  ('trip-media','trip-media', true),
  ('traveler-documents','traveler-documents', false)
on conflict (id) do nothing;

create policy "trip media admin write" on storage.objects for all
  using (bucket_id = 'trip-media' and public.is_admin()) with check (bucket_id = 'trip-media' and public.is_admin());
create policy "trip media public read" on storage.objects for select using (bucket_id = 'trip-media');
create policy "docs owner rw" on storage.objects for all
  using (bucket_id = 'traveler-documents' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'traveler-documents' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "docs admin read" on storage.objects for select
  using (bucket_id = 'traveler-documents' and public.is_admin());

-- Scheduled hold expiry (requires pg_cron enabled in the project)
-- select cron.schedule('expire-holds', '* * * * *', $$ select public.expire_holds(); $$);
