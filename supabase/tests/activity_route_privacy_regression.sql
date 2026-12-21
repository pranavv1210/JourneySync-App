\set ON_ERROR_STOP on

begin;

alter table public.rides add column end_location text, add column ended_at timestamptz;
alter table public.ride_summaries add column duration_seconds integer;
create table public.activity_privacy_settings (
  profile_id uuid primary key references public.profiles(id),
  activity_visibility text not null,
  show_route boolean not null
);

insert into public.activity_privacy_settings values
  ('10000000-0000-0000-0000-000000000001', 'public', true),
  ('10000000-0000-0000-0000-000000000003', 'public', false);

update public.rides
set status = 'completed', ended_at = now(), end_location = 'Public destination'
where id = '20000000-0000-0000-0000-0000000000a1';

update public.rides
set status = 'completed', ended_at = now(), end_location = 'Hidden destination'
where id in ('20000000-0000-0000-0000-0000000000b2', '20000000-0000-0000-0000-0000000000c3');

\ir ../migrations/20261220000000_redact_hidden_activity_destinations.sql

set local role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-0000-0000-000000000006', true);

do $$
begin
  if not exists (
    select 1 from public.js_activity_feed()
    where ride_id = '20000000-0000-0000-0000-0000000000a1'
      and show_route and end_location = 'Public destination'
  ) then
    raise exception 'A shared public route must retain its destination';
  end if;
  if not exists (
    select 1 from public.js_activity_feed()
    where ride_id = '20000000-0000-0000-0000-0000000000c3'
      and not show_route and end_location = ''
  ) then
    raise exception 'A public activity must omit its hidden destination';
  end if;
  if exists (
    select 1 from public.js_activity_feed()
    where ride_id = '20000000-0000-0000-0000-0000000000b2'
  ) then
    raise exception 'A private ride must not be in the public feed';
  end if;
end
$$;

reset role;
select set_config('request.jwt.claim.sub', '', true);

do $$
begin
  if has_function_privilege('anon', 'public.js_activity_feed(integer)', 'EXECUTE') then
    raise exception 'The anonymous role must not read the activity feed';
  end if;
end
$$;

rollback;
