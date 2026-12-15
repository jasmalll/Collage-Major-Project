-- Dev seed. Promote an admin after signing up:  update profiles set role='admin' where id='<uuid>';
insert into trips (title, slug, summary, description, destination, duration_days, status) values
 ('Alpine Escape','alpine-escape','5 days in the Swiss Alps','Hiking, lakes and mountain villages.','Switzerland',5,'published'),
 ('Kyoto Culture Week','kyoto-culture','Temples and tea','A slow week in Kyoto.','Japan',7,'published')
on conflict do nothing;
insert into departures (trip_id, starts_on, ends_on, price_cents, capacity)
select id, current_date + 45, current_date + 45 + duration_days, 129900, 20 from trips on conflict do nothing;
