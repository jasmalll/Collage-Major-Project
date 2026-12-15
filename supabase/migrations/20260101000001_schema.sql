-- TripFlow core schema
create extension if not exists "pgcrypto";

create type public.app_role as enum ('traveler','staff','admin');
create type public.trip_status as enum ('draft','published','archived');
create type public.departure_status as enum ('scheduled','closed','cancelled','completed');
create type public.booking_status as enum ('pending_payment','confirmed','cancelled','expired','refunded','failed');
create type public.payment_status as enum ('initiated','succeeded','failed','refunded','partially_refunded');
create type public.complaint_status as enum ('open','in_progress','resolved','rejected');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  phone text,
  avatar_path text,
  role public.app_role not null default 'traveler',
  push_token text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.trips (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  slug text unique not null,
  summary text not null default '',
  description text not null default '',
  destination text not null,
  duration_days int not null check (duration_days > 0),
  cover_path text,
  gallery_paths text[] not null default '{}',
  status public.trip_status not null default 'draft',
  rating_avg numeric(3,2) not null default 0,
  rating_count int not null default 0,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index trips_status_idx on public.trips(status);
create index trips_search_idx on public.trips using gin (to_tsvector('simple', title || ' ' || destination || ' ' || summary));

create table public.itinerary_days (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references public.trips(id) on delete cascade,
  day_number int not null check (day_number > 0),
  title text not null,
  details text not null default '',
  unique (trip_id, day_number)
);

create table public.staff_assignments (
  staff_id uuid not null references public.profiles(id) on delete cascade,
  trip_id uuid not null references public.trips(id) on delete cascade,
  primary key (staff_id, trip_id)
);

create table public.departures (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references public.trips(id) on delete cascade,
  starts_on date not null,
  ends_on date not null,
  price_cents int not null check (price_cents >= 0),
  currency char(3) not null default 'USD',
  capacity int not null check (capacity >= 0),
  seats_held int not null default 0 check (seats_held >= 0),
  seats_booked int not null default 0 check (seats_booked >= 0),
  status public.departure_status not null default 'scheduled',
  created_at timestamptz not null default now(),
  check (ends_on >= starts_on),
  check (seats_held + seats_booked <= capacity)
);
create index departures_trip_idx on public.departures(trip_id, starts_on);

create table public.bookings (
  id uuid primary key default gen_random_uuid(),
  reference text unique not null default upper(substr(encode(gen_random_bytes(5),'hex'),1,8)),
  user_id uuid not null references public.profiles(id),
  departure_id uuid not null references public.departures(id),
  seats int not null check (seats between 1 and 20),
  unit_price_cents int not null,
  total_cents int not null,
  currency char(3) not null,
  status public.booking_status not null default 'pending_payment',
  hold_expires_at timestamptz,
  idempotency_key text not null,
  traveler_details jsonb not null default '[]',
  cancelled_at timestamptz,
  cancel_reason text,
  refund_cents int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, idempotency_key)
);
create index bookings_user_idx on public.bookings(user_id);
create index bookings_departure_idx on public.bookings(departure_id);
create index bookings_hold_idx on public.bookings(hold_expires_at) where status = 'pending_payment';

create table public.booking_status_history (
  id bigint generated always as identity primary key,
  booking_id uuid not null references public.bookings(id) on delete cascade,
  from_status public.booking_status,
  to_status public.booking_status not null,
  changed_by uuid,
  note text,
  created_at timestamptz not null default now()
);

create table public.payments (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id),
  provider text not null,
  provider_payment_id text,
  amount_cents int not null,
  currency char(3) not null,
  status public.payment_status not null default 'initiated',
  raw jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (provider, provider_payment_id)
);

-- Idempotent webhook processing
create table public.webhook_events (
  provider text not null,
  event_id text not null,
  received_at timestamptz not null default now(),
  payload jsonb,
  primary key (provider, event_id)
);

create table public.refunds (
  id uuid primary key default gen_random_uuid(),
  payment_id uuid not null references public.payments(id),
  booking_id uuid not null references public.bookings(id),
  amount_cents int not null,
  status text not null default 'pending',
  provider_refund_id text,
  created_at timestamptz not null default now()
);

create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references public.trips(id) on delete cascade,
  booking_id uuid not null unique references public.bookings(id),
  user_id uuid not null references public.profiles(id),
  rating int not null check (rating between 1 and 5),
  comment text not null default '',
  is_hidden boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.complaints (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id),
  booking_id uuid references public.bookings(id),
  subject text not null,
  body text not null,
  status public.complaint_status not null default 'open',
  resolution text,
  handled_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  body text not null,
  data jsonb not null default '{}',
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index notifications_user_idx on public.notifications(user_id, created_at desc);

create table public.cancellation_policy (
  id int primary key default 1 check (id = 1),
  -- ordered tiers: days before departure -> refund percent
  tiers jsonb not null default '[{"days":14,"percent":100},{"days":7,"percent":50},{"days":0,"percent":0}]'
);
insert into public.cancellation_policy default values;

create table public.audit_logs (
  id bigint generated always as identity primary key,
  actor_id uuid,
  action text not null,
  entity text not null,
  entity_id text,
  before jsonb,
  after jsonb,
  created_at timestamptz not null default now()
);
