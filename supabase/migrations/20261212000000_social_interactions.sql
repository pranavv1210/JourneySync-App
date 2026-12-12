-- Real social actions used by the Stitch activity and rider-profile screens.
-- All objects are default-deny and expose only the minimum authenticated API.

begin;

create table if not exists public.activity_reactions (
  ride_id uuid not null references public.rides(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (ride_id, profile_id)
);

alter table public.activity_reactions enable row level security;
revoke all on table public.activity_reactions from public, anon;
grant select, insert, delete on table public.activity_reactions to authenticated;

create policy activity_reactions_authenticated_read
on public.activity_reactions for select to authenticated using (true);
create policy activity_reactions_owner_insert
on public.activity_reactions for insert to authenticated
with check (profile_id::text = public.js_current_profile_id());
create policy activity_reactions_owner_delete
on public.activity_reactions for delete to authenticated
using (profile_id::text = public.js_current_profile_id());

create table if not exists public.activity_comments (
  id uuid primary key default gen_random_uuid(),
  ride_id uuid not null references public.rides(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 500),
  created_at timestamptz not null default now()
);

create index if not exists activity_comments_ride_created_idx
on public.activity_comments (ride_id, created_at);
alter table public.activity_comments enable row level security;
revoke all on table public.activity_comments from public, anon;
grant select, insert, delete on table public.activity_comments to authenticated;

create policy activity_comments_authenticated_read
on public.activity_comments for select to authenticated using (true);
create policy activity_comments_owner_insert
on public.activity_comments for insert to authenticated
with check (profile_id::text = public.js_current_profile_id());
create policy activity_comments_owner_delete
on public.activity_comments for delete to authenticated
using (profile_id::text = public.js_current_profile_id());

create table if not exists public.rider_follows (
  follower_id uuid not null references public.profiles(id) on delete cascade,
  followed_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, followed_id),
  check (follower_id <> followed_id)
);

alter table public.rider_follows enable row level security;
revoke all on table public.rider_follows from public, anon;
grant select, insert, delete on table public.rider_follows to authenticated;

create policy rider_follows_authenticated_read
on public.rider_follows for select to authenticated using (true);
create policy rider_follows_owner_insert
on public.rider_follows for insert to authenticated
with check (follower_id::text = public.js_current_profile_id());
create policy rider_follows_owner_delete
on public.rider_follows for delete to authenticated
using (follower_id::text = public.js_current_profile_id());

create table if not exists public.content_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  ride_id uuid references public.rides(id) on delete cascade,
  target_profile_id uuid references public.profiles(id) on delete cascade,
  reason text not null check (char_length(btrim(reason)) between 3 and 500),
  status text not null default 'pending'
    check (status in ('pending', 'dismissed', 'unlisted')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);

alter table public.content_reports enable row level security;
revoke all on table public.content_reports from public, anon;
grant select, insert, update on table public.content_reports to authenticated;

create policy content_reports_owner_select
on public.content_reports for select to authenticated
using (reporter_id::text = public.js_current_profile_id() or public.js_is_admin());
create policy content_reports_owner_insert
on public.content_reports for insert to authenticated
with check (reporter_id::text = public.js_current_profile_id());
create policy content_reports_admin_update
on public.content_reports for update to authenticated
using (public.js_is_admin()) with check (public.js_is_admin());

create or replace function public.js_moderate_report(
  report_id uuid,
  decision text
)
returns void
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  reported_ride_id uuid;
begin
  if not public.js_is_admin() then
    raise exception 'Admin access required' using errcode = '42501';
  end if;
  if decision not in ('dismissed', 'unlisted') then
    raise exception 'Invalid moderation decision' using errcode = '22023';
  end if;

  update public.content_reports
  set status = decision, reviewed_at = now()
  where id = report_id
  returning ride_id into reported_ride_id;

  if not found then
    raise exception 'Report not found' using errcode = 'P0002';
  end if;

  if decision = 'unlisted' and reported_ride_id is not null then
    update public.rides
    set ride_visibility = 'private'
    where id = reported_ride_id;
  end if;
end;
$$;

revoke all on function public.js_moderate_report(uuid, text)
from public, anon;
grant execute on function public.js_moderate_report(uuid, text)
to authenticated;

commit;
