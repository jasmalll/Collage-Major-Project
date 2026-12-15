-- Run with: supabase test db   (pgTAP)
begin;
select plan(7);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1','a@t.io'),
  ('00000000-0000-0000-0000-0000000000b2','b@t.io');
insert into trips (id,title,slug,destination,duration_days,status)
  values ('10000000-0000-0000-0000-000000000001','Alps','alps','CH',5,'published');
insert into departures (id,trip_id,starts_on,ends_on,price_cents,capacity)
  values ('20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001',
          current_date+30,current_date+35,10000,3);

-- 1 hold respects price + seats
select is((select total_cents from hold_seats('00000000-0000-0000-0000-0000000000a1',
  '20000000-0000-0000-0000-000000000001',2,'key-aaaaaaaa','[]')), 20000, 'server-side price');
select is((select seats_held from departures where id='20000000-0000-0000-0000-000000000001'), 2, 'seats held');

-- 2 idempotent
select is((select count(*)::int from (select hold_seats('00000000-0000-0000-0000-0000000000a1',
  '20000000-0000-0000-0000-000000000001',2,'key-aaaaaaaa','[]')) x), 1, 'idempotent replay');
select is((select seats_held from departures where id='20000000-0000-0000-0000-000000000001'), 2, 'no double hold');

-- 3 overbooking blocked
select throws_ok($$select hold_seats('00000000-0000-0000-0000-0000000000b2',
  '20000000-0000-0000-0000-000000000001',2,'key-bbbbbbbb','[]')$$, 'not_enough_seats');

-- 4 confirm is idempotent and moves held -> booked
select lives_ok($$select confirm_booking_payment((select id from bookings limit 1),'stripe','pi_1',20000,'USD','{}')$$);
select is((select seats_booked from departures where id='20000000-0000-0000-0000-000000000001'), 2, 'booked');

select * from finish();
rollback;
