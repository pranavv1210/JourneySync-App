-- Keep explicitly hidden ride locations out of the public activity payload.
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
    case when privacy.show_route then coalesce(ride.end_location, '') else '' end,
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
  where auth.uid() is not null
    and lower(coalesce(ride.status, '')) in ('completed', 'finished', 'ended')
    and lower(coalesce(ride.ride_visibility, 'private')) = 'public'
  order by coalesce(ride.ended_at, summary.created_at, ride.created_at) desc
  limit least(greatest(coalesce(feed_limit, 30), 1), 100)
$$;

revoke all on function public.js_activity_feed(integer) from public, anon;
grant execute on function public.js_activity_feed(integer) to authenticated;
