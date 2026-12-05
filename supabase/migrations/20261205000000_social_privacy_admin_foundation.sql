-- Social visibility and owner-only aggregate foundations for the Stitch
-- redesign. Existing ride data is preserved and remains private by default.

begin;

alter table public.profiles
  add column if not exists home_city text;

create table if not exists public.activity_privacy_settings (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  activity_visibility text not null default 'private'
    check (activity_visibility in ('public', 'private')),
  show_route boolean not null default false,
  updated_at timestamptz not null default now()
);

alter table public.activity_privacy_settings enable row level security;
revoke all on table public.activity_privacy_settings from public, anon;
grant select, insert, update on table public.activity_privacy_settings to authenticated;

drop policy if exists activity_privacy_owner_select on public.activity_privacy_settings;
drop policy if exists activity_privacy_owner_insert on public.activity_privacy_settings;
drop policy if exists activity_privacy_owner_update on public.activity_privacy_settings;

create policy activity_privacy_owner_select
on public.activity_privacy_settings for select to authenticated
using (profile_id::text = public.js_current_profile_id());

create policy activity_privacy_owner_insert
on public.activity_privacy_settings for insert to authenticated
with check (profile_id::text = public.js_current_profile_id());

create policy activity_privacy_owner_update
on public.activity_privacy_settings for update to authenticated
using (profile_id::text = public.js_current_profile_id())
with check (profile_id::text = public.js_current_profile_id());

create or replace function public.js_activity_feed(feed_limit integer default 30)
returns table (
  ride_id uuid,
  rider_id uuid,
  rider_name text,
  rider_avatar_url text,
  title text,
  end_location text,
  completed_at timestamptz,
  distance_km double precision,
  duration_seconds integer,
  show_route boolean
)
language sql
stable
security definer
set search_path = public, pg_catalog
as $$
  select
    ride.id,
    profile.id,
    coalesce(nullif(profile.name, ''), 'Rider'),
    nullif(to_jsonb(profile)->>'avatar_url', ''),
    coalesce(nullif(ride.title, ''), 'Ride'),
    coalesce(ride.end_location, ''),
    coalesce(ride.ended_at, summary.created_at, ride.created_at),
    summary.distance_km,
    summary.duration_seconds,
    privacy.show_route
  from public.rides ride
  join public.profiles profile on profile.id = ride.host_id
  join public.activity_privacy_settings privacy
    on privacy.profile_id = profile.id
   and privacy.activity_visibility = 'public'
  left join public.ride_summaries summary on summary.ride_id = ride.id
  where lower(coalesce(ride.status, '')) in ('completed', 'finished')
    and lower(coalesce(ride.ride_visibility, 'private')) = 'public'
  order by coalesce(ride.ended_at, summary.created_at, ride.created_at) desc
  limit least(greatest(coalesce(feed_limit, 30), 1), 100)
$$;

revoke all on function public.js_activity_feed(integer) from public, anon;
grant execute on function public.js_activity_feed(integer) to authenticated;

create or replace function public.js_admin_overview_metrics()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_catalog
as $$
declare
  result jsonb;
begin
  if not public.js_is_admin() then
    raise exception 'owner authorization required' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'total_users', (select count(*) from public.profiles),
    'new_users_7d', (select count(*) from public.profiles where created_at >= now() - interval '7 days'),
    'total_rides', (select count(*) from public.rides),
    'completed_rides', (select count(*) from public.rides where lower(coalesce(status, '')) in ('completed', 'finished')),
    'active_group_rides', (select count(*) from public.rides where lower(coalesce(status, '')) in ('active', 'live') and lower(coalesce(ride_mode, 'group')) <> 'solo'),
    'notifications_7d', (select count(*) from public.notifications where created_at >= now() - interval '7 days'),
    'sos_incidents_7d', (select count(*) from public.ride_alerts where created_at >= now() - interval '7 days'),
    'generated_at', now()
  ) into result;
  return result;
end
$$;

revoke all on function public.js_admin_overview_metrics() from public, anon;
grant execute on function public.js_admin_overview_metrics() to authenticated;

commit;
