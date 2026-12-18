-- =============================================================================
-- GrokBot for Real Estate Community: Supabase schema (Postgres 15+)
-- Implements ARCHITECTURE.md §7 (data model) and §7.10 (RLS principles).
-- Apply as supabase/migrations/0001_core.sql. RLS is on for every table.
-- Load-tested against Postgres 16 with rls-test.sql.
-- =============================================================================

create extension if not exists pgcrypto;
create extension if not exists pg_trgm;
create extension if not exists vector;

-- ---------- enums ------------------------------------------------------------
create type app_role           as enum ('member','moderator','admin');
create type member_status      as enum ('active','muted','suspended','deactivated');
create type member_type        as enum ('investor','agent','team_lead','other');
create type entitlement_source as enum ('ghl','manual','import');
create type entitlement_status as enum ('active','revoked','expired');
create type space_type         as enum ('post','chat','course','events');
create type space_layout       as enum ('feed','list','cards','single');
create type space_visibility   as enum ('public','members','tier','secret');
create type posting_permission as enum ('everyone','moderators_and_up','admins_only');
create type notify_level       as enum ('all','mentions','none');
create type tag_scope          as enum ('space','event','course','member');
create type post_status        as enum ('published','draft','hidden');
create type issue_status       as enum ('open','in_progress','resolved');
create type attachment_owner   as enum ('post','comment','chat_message','dm_message','lesson','replay');
create type attachment_kind    as enum ('image','file','video_embed','link');
create type reaction_target    as enum ('post','comment','chat_message','event');
create type drip_mode          as enum ('none','days_after_join','date','sequential');
create type lesson_kind        as enum ('lesson','quiz','action_items','bonus');
create type video_provider     as enum ('youtube','vimeo','mux','other');
create type resource_kind      as enum ('file','link','doc_copy_link');
create type progress_status    as enum ('not_started','completed');
create type question_type      as enum ('single','multi');
create type rsvp_style         as enum ('rsvp','accept_decline');
create type location_type      as enum ('virtual','in_person','all_day');
create type join_visibility    as enum ('all','rsvp_only');
create type event_status       as enum ('scheduled','cancelled');
create type rsvp_status        as enum ('going','not_going','accepted','declined');
create type library_kind       as enum ('template','guide','prompt','tool','quick_win');
create type notification_type  as enum ('mention','reply','comment','like','dm','event_reminder','announcement','moderation','level_up');
create type notify_channel     as enum ('in_app','email');
create type digest_mode        as enum ('instant','daily','off');
create type bookmark_target    as enum ('post','comment','event','lesson','chat_message');
create type follow_target      as enum ('member','post','space');
create type report_status      as enum ('open','reviewed','actioned','dismissed');
create type mod_action         as enum ('hide','restore','lock','mute','suspend','warn');
create type once_scope         as enum ('none','per_source','per_user');

-- ---------- shared trigger: updated_at --------------------------------------
create or replace function touch_updated_at() returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;

-- =============================================================================
-- 7.1 Identity and access
-- =============================================================================
create table levels (
  id         uuid primary key default gen_random_uuid(),
  level_no   int unique not null,
  name       text not null,
  min_points int not null,
  icon_url   text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table profiles (
  user_id      uuid primary key references auth.users on delete cascade,
  display_name text not null default '',
  avatar_url   text,
  cover_url    text,                                 -- profile banner
  headline     text,
  bio          text,                                 -- short bio (directory cards)
  about        jsonb not null default '{}'::jsonb,   -- rich About page (Tiptap JSON)
  social_links jsonb not null default '{}'::jsonb,   -- {website, linkedin, youtube, instagram, x, facebook}
  role_title   text,
  member_type  member_type,
  location_text text, city text, state text, country text,
  lat double precision, lng double precision,
  website_url  text,
  timezone     text not null default 'America/New_York',
  role         app_role not null default 'member',
  status       member_status not null default 'active',
  points_total int not null default 0,
  level_id     uuid references levels,
  last_seen_at timestamptz,
  onboarded_at timestamptz,
  dm_opt_in    boolean not null default true,
  search       tsvector generated always as (to_tsvector('simple',
                 coalesce(display_name,'') || ' ' || coalesce(headline,'') || ' ' || coalesce(location_text,''))) stored,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create index on profiles using gin (search);

create table tiers (
  id          uuid primary key default gen_random_uuid(),
  key         text unique not null check (key in ('free','member','agents','vip')),
  name        text not null,
  rank        int not null,
  implies     text[] not null default '{}',   -- e.g. agents implies {member}
  badge_label text,
  upgrade_url text,                           -- GHL offer page
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table user_entitlements (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references profiles on delete cascade,
  tier_id      uuid not null references tiers,
  source       entitlement_source not null default 'manual',
  status       entitlement_status not null default 'active',
  granted_at   timestamptz not null default now(),
  revoked_at   timestamptz,
  external_ref text,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (user_id, tier_id)
);

create table member_tags (
  id uuid primary key default gen_random_uuid(),
  label text not null unique, color text, is_public boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table profile_tags (
  user_id uuid references profiles on delete cascade,
  tag_id  uuid references member_tags on delete cascade,
  primary key (user_id, tag_id)
);

create table ghl_webhook_events (
  id           uuid primary key default gen_random_uuid(),
  event_id     text unique not null,
  event_type   text not null,
  payload      jsonb not null,
  email        text,
  processed_at timestamptz,
  result       text,
  error        text,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create table ghl_product_map (
  id                 uuid primary key default gen_random_uuid(),
  ghl_product_id     text,
  ghl_tag            text,
  tier_id            uuid not null references tiers,
  action_on_purchase text not null default 'grant',
  action_on_cancel   text not null default 'revoke',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check (ghl_product_id is not null or ghl_tag is not null)
);

create table site_settings (            -- single row: branding, links, limits, flags
  id         int primary key default 1 check (id = 1),
  site_name  text not null default 'GrokBot for Real Estate',
  logo_url   text,
  brand_color text not null default '#1F8BE0',
  chrome_color text not null default '#191B3A',
  default_upgrade_url text,
  email_sender text,
  max_image_mb int not null default 10,
  max_file_mb  int not null default 50,
  flags      jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

-- ---------- access helpers ---------------------------------------------------
create or replace function my_role() returns app_role
language sql stable security definer set search_path = public as $$
  select role from profiles where user_id = auth.uid() and status <> 'deactivated';
$$;
create or replace function is_admin() returns boolean
language sql stable security definer set search_path = public as $$ select coalesce(my_role() = 'admin', false) $$;
create or replace function is_staff() returns boolean
language sql stable security definer set search_path = public as $$ select coalesce(my_role() in ('admin','moderator'), false) $$;

-- every tier key the caller holds, implied tiers included
create or replace function my_tier_keys() returns text[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct k), '{}') from (
    select t.key as k from user_entitlements e join tiers t on t.id = e.tier_id
     where e.user_id = auth.uid() and e.status = 'active'
    union
    select unnest(t.implies) from user_entitlements e join tiers t on t.id = e.tier_id
     where e.user_id = auth.uid() and e.status = 'active'
  ) x;
$$;
create or replace function has_access() returns boolean   -- signed in, active, holds any tier (free counts)
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null
     and exists (select 1 from profiles where user_id = auth.uid() and status in ('active','muted'))
     and (cardinality(my_tier_keys()) > 0 or is_staff());
$$;

-- =============================================================================
-- 7.2 Spaces
-- =============================================================================
create table space_groups (
  id uuid primary key default gen_random_uuid(),
  name text not null, slug text unique not null,
  position int not null default 0,
  is_collapsed_default boolean not null default false,
  visibility space_visibility not null default 'members',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);

create table spaces (
  id uuid primary key default gen_random_uuid(),
  group_id uuid references space_groups on delete set null,
  name text not null,
  slug text unique not null check (slug ~ '^[a-z0-9-]{2,60}$'),
  emoji text,
  type space_type not null,
  layout space_layout,
  description text,
  cover_url text,
  visibility space_visibility not null default 'tier',
  required_tiers text[] not null default '{member}',
  join_gated boolean not null default false,
  posting_permission posting_permission not null default 'everyone',
  comments_enabled boolean not null default true,
  likes_enabled boolean not null default true,
  position int not null default 0,
  settings jsonb not null default '{}'::jsonb,
  is_hidden boolean not null default false,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);

create table space_memberships (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references spaces on delete cascade,
  user_id uuid not null references profiles on delete cascade,
  joined_at timestamptz not null default now(),
  last_read_at timestamptz not null default now(),
  notifications notify_level not null default 'all',
  muted boolean not null default false,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (space_id, user_id)
);

create table space_links (
  id uuid primary key default gen_random_uuid(),
  space_id uuid references spaces on delete cascade,   -- null = global sidebar Links
  label text not null, url text not null, position int not null default 0,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);

create table tags (
  id uuid primary key default gen_random_uuid(),
  name text not null, slug text not null, scope tag_scope not null default 'space',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (scope, slug)
);
create table space_tags (
  space_id uuid references spaces on delete cascade,
  tag_id uuid references tags on delete cascade,
  position int not null default 0,
  primary key (space_id, tag_id)
);

-- Listed in the sidebar (locked spaces are listed; secret/hidden are not, except to staff)
create or replace function can_see_space(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from spaces sp where sp.id = s and (
      is_staff()
      or (sp.visibility = 'public' and not sp.is_hidden)
      or (has_access() and not sp.is_hidden and (
            sp.visibility <> 'secret'
            or exists (select 1 from space_memberships m where m.space_id = sp.id and m.user_id = auth.uid())))
    ));
$$;

-- May read the space's content (posts, messages, lessons, events)
create or replace function can_read_space(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from spaces sp where sp.id = s and (
      is_staff()
      or (
        not sp.is_hidden
        and (
          sp.visibility = 'public'
          or (sp.visibility = 'members' and has_access())
          or (sp.visibility = 'tier'    and has_access() and sp.required_tiers && my_tier_keys())
          or (sp.visibility = 'secret'  and has_access()
              and exists (select 1 from space_memberships m where m.space_id = sp.id and m.user_id = auth.uid()))
        )
        and (not sp.join_gated
             or exists (select 1 from space_memberships m where m.space_id = sp.id and m.user_id = auth.uid()))
      )
    ));
$$;

-- Passes the tier check (used to let members click "Join" on a join-gated room)
create or replace function can_join_space(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from spaces sp where sp.id = s and not sp.is_hidden and has_access() and (
    sp.visibility in ('public','members')
    or (sp.visibility = 'tier' and sp.required_tiers && my_tier_keys())));
$$;

create or replace function can_post_in_space(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select can_read_space(s)
     and coalesce((select status from profiles where user_id = auth.uid()) = 'active', false)
     and exists (select 1 from spaces sp where sp.id = s and (
           sp.posting_permission = 'everyone'
           or (sp.posting_permission = 'moderators_and_up' and is_staff())
           or (sp.posting_permission = 'admins_only' and is_admin())));
$$;

-- =============================================================================
-- 7.3 Posts and comments
-- =============================================================================
create table posts (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references spaces on delete cascade,
  author_id uuid not null references profiles on delete cascade,
  title text,
  body jsonb not null default '{}'::jsonb,
  body_text text not null default '',
  cover_url text,
  is_pinned boolean not null default false,
  pinned_at timestamptz,
  status post_status not null default 'published',
  issue_status issue_status,
  comments_enabled boolean,                       -- null = inherit space
  comments_locked boolean not null default false,
  likes_count int not null default 0,
  comments_count int not null default 0,
  last_activity_at timestamptz not null default now(),
  published_at timestamptz not null default now(),
  deleted_at timestamptz,
  search tsvector generated always as (setweight(to_tsvector('english', coalesce(title,'')),'A')
                                     || setweight(to_tsvector('english', coalesce(body_text,'')),'B')) stored,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index on posts (space_id, is_pinned desc, last_activity_at desc);
create index on posts (last_activity_at desc);
create index on posts using gin (search);

create table post_tags (
  post_id uuid references posts on delete cascade,
  tag_id uuid references tags on delete cascade,
  primary key (post_id, tag_id)
);

create table attachments (
  id uuid primary key default gen_random_uuid(),
  owner_type attachment_owner not null,
  owner_id uuid not null,
  uploader_id uuid references profiles,
  kind attachment_kind not null,
  url text, storage_path text, file_name text, mime_type text, size_bytes bigint,
  position int not null default 0,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index on attachments (owner_type, owner_id);

create table comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references posts on delete cascade,
  author_id uuid not null references profiles on delete cascade,
  parent_id uuid references comments on delete cascade,
  body jsonb not null default '{}'::jsonb,
  body_text text not null default '',
  likes_count int not null default 0,
  is_best_answer boolean not null default false,
  deleted_at timestamptz,
  search tsvector generated always as (to_tsvector('english', coalesce(body_text,''))) stored,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index on comments (post_id, created_at);

create table reactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  target_type reaction_target not null,
  target_id uuid not null,
  emoji text not null default 'like',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (user_id, target_type, target_id, emoji)
);
create index on reactions (target_type, target_id);

-- one reply level only
create or replace function enforce_one_reply_level() returns trigger language plpgsql as $$
begin
  if new.parent_id is not null and exists (select 1 from comments where id = new.parent_id and parent_id is not null) then
    raise exception 'replies are one level deep';
  end if;
  return new;
end $$;
create trigger comments_one_level before insert on comments for each row execute function enforce_one_reply_level();

-- =============================================================================
-- 7.4 Chat and DMs
-- =============================================================================
create table chat_messages (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references spaces on delete cascade,
  author_id uuid not null references profiles on delete cascade,
  thread_root_id uuid references chat_messages on delete cascade,
  body jsonb not null default '{}'::jsonb,
  body_text text not null default '',
  reply_count int not null default 0,
  edited_at timestamptz,
  deleted_at timestamptz,
  search tsvector generated always as (to_tsvector('english', coalesce(body_text,''))) stored,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index on chat_messages (space_id, created_at desc);

create table chat_reads (
  space_id uuid references spaces on delete cascade,
  user_id uuid references profiles on delete cascade,
  last_read_message_id uuid references chat_messages on delete set null,
  last_read_at timestamptz not null default now(),
  primary key (space_id, user_id)
);

create table dm_threads (
  id uuid primary key default gen_random_uuid(),
  is_group boolean not null default false,
  title text,
  last_message_at timestamptz not null default now(),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table dm_participants (
  thread_id uuid references dm_threads on delete cascade,
  user_id uuid references profiles on delete cascade,
  last_read_at timestamptz not null default now(),
  muted boolean not null default false,
  primary key (thread_id, user_id)
);
create table dm_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references dm_threads on delete cascade,
  author_id uuid not null references profiles on delete cascade,
  body jsonb not null default '{}'::jsonb,
  body_text text not null default '',
  deleted_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index on dm_messages (thread_id, created_at desc);

create or replace function in_dm_thread(t uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from dm_participants where thread_id = t and user_id = auth.uid());
$$;

-- =============================================================================
-- 7.5 Courses
-- =============================================================================
create table courses (
  id uuid primary key default gen_random_uuid(),
  space_id uuid unique not null references spaces on delete cascade,
  title text not null, description text, cover_url text,
  is_certification boolean not null default false,
  drip_mode drip_mode not null default 'none',
  estimated_minutes int,
  published boolean not null default false,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table course_sections (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references courses on delete cascade,
  title text not null, position int not null default 0,
  unlock_days_after_join int, unlock_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table lessons (
  id uuid primary key default gen_random_uuid(),
  section_id uuid not null references course_sections on delete cascade,
  course_id uuid not null references courses on delete cascade,
  title text not null, slug text not null,
  kind lesson_kind not null default 'lesson',
  position int not null default 0,
  video_provider video_provider, video_url text, video_duration_seconds int,
  body jsonb not null default '{}'::jsonb,
  body_text text not null default '',
  thumbnail_url text,
  free_preview boolean not null default false,   -- readable by members who see the course listed but lack its tier
  published boolean not null default false,
  search tsvector generated always as (setweight(to_tsvector('english', coalesce(title,'')),'A')
                                     || setweight(to_tsvector('english', coalesce(body_text,'')),'B')) stored,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (course_id, slug)
);
create table lesson_resources (
  id uuid primary key default gen_random_uuid(),
  lesson_id uuid not null references lessons on delete cascade,
  label text not null, url text, storage_path text,
  kind resource_kind not null default 'link', position int not null default 0,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table lesson_progress (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  lesson_id uuid not null references lessons on delete cascade,
  status progress_status not null default 'not_started',
  completed_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (user_id, lesson_id)
);
create table quizzes (
  id uuid primary key default gen_random_uuid(),
  lesson_id uuid unique not null references lessons on delete cascade,
  pass_percent int not null default 80,
  show_answers_after boolean not null default true,
  required_to_complete boolean not null default false,
  max_attempts int,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table quiz_questions (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references quizzes on delete cascade,
  prompt text not null, type question_type not null default 'single',
  explanation text, position int not null default 0,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table quiz_options (
  id uuid primary key default gen_random_uuid(),
  question_id uuid not null references quiz_questions on delete cascade,
  label text not null, is_correct boolean not null default false, position int not null default 0,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table quiz_attempts (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references quizzes on delete cascade,
  user_id uuid not null references profiles on delete cascade,
  answers jsonb not null,
  score_percent int not null,
  passed boolean not null,
  submitted_at timestamptz not null default now(),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table certificates (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  course_id uuid not null references courses on delete cascade,
  issued_at timestamptz not null default now(),
  certificate_no text unique not null default upper(encode(gen_random_bytes(5),'hex')),
  pdf_path text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (user_id, course_id)
);

create or replace function course_space(c uuid) returns uuid
language sql stable security definer set search_path = public as $$ select space_id from courses where id = c $$;

-- Drip: is this section unlocked for the caller?
create or replace function section_unlocked(sec uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select is_staff() or coalesce((
    select case c.drip_mode
      when 'none' then true
      when 'days_after_join' then s.unlock_days_after_join is null
           or now() >= (select min(e.granted_at) from user_entitlements e where e.user_id = auth.uid() and e.status = 'active')
                       + make_interval(days => s.unlock_days_after_join)
      when 'date' then s.unlock_at is null or now() >= s.unlock_at
      else true   -- 'sequential' is enforced per lesson in the app + complete_lesson()
    end
    from course_sections s join courses c on c.id = s.course_id where s.id = sec), false);
$$;

-- =============================================================================
-- 7.6 Events and replays
-- =============================================================================
create table event_series (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references spaces on delete cascade,
  title text not null, description text,
  host_id uuid references profiles,
  rrule text not null,
  timezone text not null default 'America/New_York',
  duration_minutes int not null default 60,
  join_url text,
  cover_url text,
  rsvp_style rsvp_style not null default 'rsvp',
  required_tiers text[],
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table events (
  id uuid primary key default gen_random_uuid(),
  series_id uuid references event_series on delete cascade,
  space_id uuid not null references spaces on delete cascade,
  title text not null,
  description jsonb not null default '{}'::jsonb,
  host_id uuid references profiles,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  timezone text not null default 'America/New_York',
  location_type location_type not null default 'virtual',
  location_text text,
  join_url text,                                     -- column not selectable by members: use event_join_url()
  join_url_visibility join_visibility not null default 'all',
  cover_url text,
  replay_post_id uuid references posts on delete set null,
  rsvp_style rsvp_style not null default 'rsvp',
  status event_status not null default 'scheduled',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check (ends_at >= starts_at)
);
create index on events (starts_at);
create index on events (space_id, starts_at);
create unique index on events (series_id, starts_at) where series_id is not null;

create table event_tags (
  event_id uuid references events on delete cascade,
  tag_id uuid references tags on delete cascade,
  primary key (event_id, tag_id)
);
create table event_rsvps (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references events on delete cascade,
  user_id uuid not null references profiles on delete cascade,
  status rsvp_status not null,
  attended boolean,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (event_id, user_id)
);
create table replays (
  id uuid primary key default gen_random_uuid(),
  post_id uuid unique not null references posts on delete cascade,
  event_id uuid references events on delete set null,
  series_tag_id uuid references tags,
  recorded_on date,
  video_provider video_provider, video_url text, duration_seconds int,
  chapters jsonb not null default '[]'::jsonb,
  transcript_vtt_path text, chat_log_path text,
  summary jsonb not null default '{}'::jsonb,
  shared_links jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);

create or replace function event_join_url(ev uuid) returns text
language sql stable security definer set search_path = public as $$
  select e.join_url from events e
   where e.id = ev and e.status = 'scheduled' and can_read_space(e.space_id)
     and (is_staff() or e.join_url_visibility = 'all'
          or (exists (select 1 from event_rsvps r where r.event_id = e.id and r.user_id = auth.uid()
                        and r.status in ('going','accepted'))
              and now() >= e.starts_at - interval '15 minutes'));
$$;

-- =============================================================================
-- 7.7 Resources
-- =============================================================================
create table resources (
  id uuid primary key default gen_random_uuid(),
  post_id uuid unique not null references posts on delete cascade,
  kind library_kind not null,
  category_tag_id uuid references tags,
  external_url text, storage_path text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);

-- =============================================================================
-- 7.8 Member layer
-- =============================================================================
create table notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  type notification_type not null,
  actor_id uuid references profiles on delete set null,
  target_type text, target_id uuid,
  space_id uuid references spaces on delete cascade,
  read_at timestamptz, archived_at timestamptz,
  following boolean not null default false,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index on notifications (user_id, created_at desc);
create index on notifications (user_id) where read_at is null;

create table notification_preferences (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  channel notify_channel not null,
  type notification_type not null,
  enabled boolean not null default true,
  digest digest_mode not null default 'instant',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (user_id, channel, type)
);

create table bookmarks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  target_type bookmark_target not null, target_id uuid not null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (user_id, target_type, target_id)
);
create table follows (
  id uuid primary key default gen_random_uuid(),
  follower_id uuid not null references profiles on delete cascade,
  target_type follow_target not null, target_id uuid not null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (follower_id, target_type, target_id)
);

create table point_rules (
  id uuid primary key default gen_random_uuid(),
  action_key text unique not null,
  points int not null,
  daily_cap int,                       -- max points per user per day for this action
  once once_scope not null default 'none',
  enabled boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table points_ledger (               -- append-only; written only by security-definer functions
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  action_key text not null,
  points int not null,
  source_type text, source_id uuid,
  actor_id uuid references profiles on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on points_ledger (user_id, created_at);
create index on points_ledger (action_key, source_id);

create table reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references profiles on delete cascade,
  target_type text not null, target_id uuid not null,
  reason text not null, details text,
  status report_status not null default 'open',
  reviewed_by uuid references profiles,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table moderation_actions (
  id uuid primary key default gen_random_uuid(),
  moderator_id uuid not null references profiles,
  action mod_action not null,
  target_type text not null, target_id uuid not null,
  reason text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table audit_log (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references profiles,
  action text not null, entity_type text not null, entity_id uuid,
  diff jsonb,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);

create table assistant_documents (
  id uuid primary key default gen_random_uuid(),
  source_type text not null, source_id uuid not null,
  space_id uuid references spaces on delete cascade,
  title text, url text,
  chunk_index int not null default 0,
  chunk_text text not null,
  embedding vector(1024),
  required_tiers text[] not null default '{}',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (source_type, source_id, chunk_index)
);
create index on assistant_documents using hnsw (embedding vector_cosine_ops);

create table assistant_threads (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  title text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table assistant_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references assistant_threads on delete cascade,
  role text not null check (role in ('user','assistant')),
  content text not null,
  citations jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);

-- =============================================================================
-- Functions: profiles, points, counters, notifications, quizzes, progress
-- =============================================================================
create or replace function handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (user_id, display_name, avatar_url, level_id)
  values (new.id,
          coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email,'@',1)),
          new.raw_user_meta_data->>'avatar_url',
          (select id from levels order by min_points limit 1))
  on conflict do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function handle_new_user();

-- award points per rule with daily cap and once-semantics; returns points written
create or replace function award_points(u uuid, a text, st text, sid uuid, actor uuid default null) returns int
language plpgsql security definer set search_path = public as $$
declare r point_rules; today int; pts int;
begin
  select * into r from point_rules where action_key = a and enabled;
  if not found or u is null or u = actor then return 0; end if;           -- no rule / no self-awards
  if r.once = 'per_user' and exists (select 1 from points_ledger where user_id = u and action_key = a and points > 0) then return 0; end if;
  if r.once = 'per_source' and exists (
       select 1 from points_ledger where user_id = u and action_key = a and source_id = sid
       group by user_id having sum(points) > 0) then return 0; end if;
  pts := r.points;
  if r.daily_cap is not null then
    select coalesce(sum(points),0) into today from points_ledger
     where user_id = u and action_key = a and created_at >= date_trunc('day', now());
    pts := least(pts, r.daily_cap - today);
    if pts <= 0 then return 0; end if;
  end if;
  insert into points_ledger (user_id, action_key, points, source_type, source_id, actor_id) values (u, a, pts, st, sid, actor);
  return pts;
end $$;

-- reverse a previous award (e.g. like removed); writes a negative entry equal to the net awarded
create or replace function reverse_points(u uuid, a text, sid uuid, actor uuid default null) returns void
language plpgsql security definer set search_path = public as $$
declare net int;
begin
  select coalesce(sum(points),0) into net from points_ledger
   where user_id = u and action_key = a and source_id = sid and (actor is null or actor_id = actor);
  if net > 0 then
    insert into points_ledger (user_id, action_key, points, source_id, actor_id) values (u, a, -net, sid, actor);
  end if;
end $$;

-- cached total + level + level_up notification
create or replace function on_points_ledger() returns trigger
language plpgsql security definer set search_path = public as $$
declare old_level uuid; new_level uuid; total int;
begin
  update profiles set points_total = greatest(points_total + new.points, 0)
   where user_id = new.user_id returning points_total, level_id into total, old_level;
  select id into new_level from levels where min_points <= total order by min_points desc limit 1;
  if new_level is distinct from old_level then
    update profiles set level_id = new_level where user_id = new.user_id;
    if (select min_points from levels where id = new_level) > coalesce((select min_points from levels where id = old_level), -1) then
      insert into notifications (user_id, type, target_type, target_id) values (new.user_id, 'level_up', 'level', new_level);
    end if;
  end if;
  return new;
end $$;
create trigger points_ledger_after after insert on points_ledger for each row execute function on_points_ledger();

-- reactions: counters + like points (+1, shared daily cap) + reversal
create or replace function on_reaction() returns trigger
language plpgsql security definer set search_path = public as $$
declare r reactions; d int; owner uuid; sp uuid;
begin
  if tg_op = 'INSERT' then r := new; d := 1; else r := old; d := -1; end if;
  if r.target_type = 'post' then
    update posts set likes_count = likes_count + d where id = r.target_id returning author_id, space_id into owner, sp;
  elsif r.target_type = 'comment' then
    update comments set likes_count = likes_count + d where id = r.target_id returning author_id into owner;
  else
    return null;
  end if;
  if r.emoji = 'like' and owner is not null then
    if d = 1 then
      perform award_points(owner, 'like_received', r.target_type::text, r.target_id, r.user_id);
      if owner <> r.user_id then
        insert into notifications (user_id, type, actor_id, target_type, target_id, space_id)
        values (owner, 'like', r.user_id, r.target_type::text, r.target_id, sp);
      end if;
    else
      perform reverse_points(owner, 'like_received', r.target_id, r.user_id);
    end if;
  end if;
  return null;
end $$;
create trigger reactions_after after insert or delete on reactions for each row execute function on_reaction();

-- posts: intro / show & tell points, follow own post
create or replace function on_post_created() returns trigger
language plpgsql security definer set search_path = public as $$
declare slug text;
begin
  select s.slug into slug from spaces s where s.id = new.space_id;
  insert into follows (follower_id, target_type, target_id) values (new.author_id, 'post', new.id) on conflict do nothing;
  if new.status = 'published' then
    if slug = 'introduce-yourself' then perform award_points(new.author_id, 'intro_post', 'post', new.id); end if;
    if slug = 'show-and-tell'      then perform award_points(new.author_id, 'show_and_tell_post', 'post', new.id); end if;
  end if;
  return new;
end $$;
create trigger posts_after_insert after insert on posts for each row execute function on_post_created();

-- comments: counters, last activity, notifications, best answer points
create or replace function on_comment_created() returns trigger
language plpgsql security definer set search_path = public as $$
declare p posts; parent_author uuid;
begin
  update posts set comments_count = comments_count + 1, last_activity_at = now()
   where id = new.post_id returning * into p;
  insert into follows (follower_id, target_type, target_id) values (new.author_id, 'post', p.id) on conflict do nothing;
  if new.parent_id is not null then
    select author_id into parent_author from comments where id = new.parent_id;
    if parent_author <> new.author_id then
      insert into notifications (user_id, type, actor_id, target_type, target_id, space_id)
      values (parent_author, 'reply', new.author_id, 'comment', new.id, p.space_id);
    end if;
  end if;
  insert into notifications (user_id, type, actor_id, target_type, target_id, space_id, following)
  select f.follower_id, 'comment', new.author_id, 'comment', new.id, p.space_id, f.follower_id <> p.author_id
    from follows f
   where f.target_type = 'post' and f.target_id = p.id
     and f.follower_id <> new.author_id and f.follower_id is distinct from parent_author;
  return new;
end $$;
create trigger comments_after_insert after insert on comments for each row execute function on_comment_created();

create or replace function on_comment_best_answer() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.is_best_answer and not old.is_best_answer then
    perform award_points(new.author_id, 'best_answer', 'comment', new.id, auth.uid());
  elsif old.is_best_answer and not new.is_best_answer then
    perform reverse_points(new.author_id, 'best_answer', new.id);
  end if;
  return new;
end $$;
create trigger comments_best_answer after update of is_best_answer on comments for each row execute function on_comment_best_answer();

-- chat: reply counts
create or replace function on_chat_message() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.thread_root_id is not null then
    update chat_messages set reply_count = reply_count + 1 where id = new.thread_root_id;
  end if;
  return new;
end $$;
create trigger chat_messages_after_insert after insert on chat_messages for each row execute function on_chat_message();

-- DMs: start (or reuse) a 1:1 thread; respects dm_opt_in
create or replace function start_dm(other uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare t uuid;
begin
  if not has_access() then raise exception 'no access'; end if;
  if other = auth.uid() then raise exception 'cannot DM yourself'; end if;
  if not exists (select 1 from profiles where user_id = other and dm_opt_in and status = 'active') then
    raise exception 'recipient does not accept DMs';
  end if;
  select p1.thread_id into t from dm_participants p1
    join dm_participants p2 on p2.thread_id = p1.thread_id and p2.user_id = other
    join dm_threads th on th.id = p1.thread_id and not th.is_group
   where p1.user_id = auth.uid() limit 1;
  if t is null then
    insert into dm_threads default values returning id into t;
    insert into dm_participants (thread_id, user_id) values (t, auth.uid()), (t, other);
  end if;
  return t;
end $$;

create or replace function on_dm_message() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update dm_threads set last_message_at = new.created_at where id = new.thread_id;
  insert into notifications (user_id, type, actor_id, target_type, target_id)
  select user_id, 'dm', new.author_id, 'dm_thread', new.thread_id
    from dm_participants where thread_id = new.thread_id and user_id <> new.author_id and not muted;
  return new;
end $$;
create trigger dm_messages_after_insert after insert on dm_messages for each row execute function on_dm_message();

-- quiz: options without answers (members never select is_correct directly)
create or replace function quiz_for_lesson(l uuid)
returns table (quiz_id uuid, pass_percent int, question_id uuid, prompt text, qtype question_type, qpos int,
               option_id uuid, label text, opos int)
language sql stable security definer set search_path = public as $$
  select q.id, q.pass_percent, qq.id, qq.prompt, qq.type, qq.position, o.id, o.label, o.position
    from quizzes q join lessons ls on ls.id = q.lesson_id
    join quiz_questions qq on qq.quiz_id = q.id
    join quiz_options o on o.question_id = qq.id
   where q.lesson_id = l and ls.published and can_read_space(course_space(ls.course_id))
   order by qq.position, o.position;
$$;

-- grade server-side. answers = {"<question_id>": ["<option_id>", ...], ...}
create or replace function submit_quiz(qz uuid, answers jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare q quizzes; ls lessons; total int; correct int := 0; qq record; chosen uuid[]; right_ids uuid[];
        score int; ok boolean; attempts int; review jsonb := '[]'::jsonb;
begin
  select * into q from quizzes where id = qz;
  select * into ls from lessons where id = q.lesson_id;
  if ls.id is null or not ls.published or not can_read_space(course_space(ls.course_id)) then raise exception 'not allowed'; end if;
  select count(*) into attempts from quiz_attempts where quiz_id = qz and user_id = auth.uid();
  if q.max_attempts is not null and attempts >= q.max_attempts then raise exception 'no attempts left'; end if;
  select count(*) into total from quiz_questions where quiz_id = qz;
  for qq in select id from quiz_questions where quiz_id = qz loop
    if not (answers ? qq.id::text) or jsonb_array_length(answers->qq.id::text) = 0 then
      raise exception 'answer every question before submitting';
    end if;
    select array_agg(value::uuid order by value) into chosen from jsonb_array_elements_text(answers->qq.id::text);
    select array_agg(id order by id::text) into right_ids from quiz_options where question_id = qq.id and is_correct;
    select array_agg(x order by x::text) into chosen from unnest(chosen) x;
    if chosen = right_ids then correct := correct + 1; end if;
    review := review || jsonb_build_object('question_id', qq.id, 'correct', chosen = right_ids,
                'correct_option_ids', case when q.show_answers_after then to_jsonb(right_ids) else null end);
  end loop;
  score := case when total = 0 then 100 else round(100.0 * correct / total) end;
  ok := score >= q.pass_percent;
  insert into quiz_attempts (quiz_id, user_id, answers, score_percent, passed) values (qz, auth.uid(), answers, score, ok);
  if ok then
    perform award_points(auth.uid(), 'quiz_passed', 'quiz', qz);
    perform complete_lesson(ls.id, true);
  end if;
  return jsonb_build_object('score_percent', score, 'passed', ok, 'review', review);
end $$;

-- mark a lesson complete (quiz lessons only via submit_quiz); course completion + certificate
create or replace function complete_lesson(l uuid, from_quiz boolean default false) returns void
language plpgsql security definer set search_path = public as $$
declare ls lessons; c courses; done int; total int; slug text;
begin
  select * into ls from lessons where id = l;
  select * into c from courses where id = ls.course_id;
  if ls.id is null or not ls.published or not can_read_space(c.space_id) or not section_unlocked(ls.section_id) then
    raise exception 'not allowed';
  end if;
  if ls.kind = 'quiz' and not from_quiz then raise exception 'pass the quiz to complete it'; end if;
  insert into lesson_progress (user_id, lesson_id, status, completed_at) values (auth.uid(), l, 'completed', now())
  on conflict (user_id, lesson_id) do update set status = 'completed', completed_at = coalesce(lesson_progress.completed_at, now());
  select s.slug into slug from spaces s where s.id = c.space_id;
  perform award_points(auth.uid(), case when slug = 'onboarding-checklist' then 'onboarding_step' else 'lesson_completed' end, 'lesson', l);
  select count(*) into total from lessons where course_id = c.id and published;
  select count(*) into done from lesson_progress p join lessons x on x.id = p.lesson_id
   where p.user_id = auth.uid() and x.course_id = c.id and x.published and p.status = 'completed';
  if total > 0 and done = total then
    perform award_points(auth.uid(), 'course_completed', 'course', c.id);
    if c.is_certification then
      insert into certificates (user_id, course_id) values (auth.uid(), c.id) on conflict do nothing;
    end if;
  end if;
end $$;

create or replace function uncomplete_lesson(l uuid) returns void
language sql security definer set search_path = public as $$
  update lesson_progress set status = 'not_started', completed_at = null
   where user_id = auth.uid() and lesson_id = l
     and (select kind from lessons where id = l) <> 'quiz';
$$;

-- attendance (host/admin) awards points
create or replace function on_rsvp_attended() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.attended is true and old.attended is distinct from true then
    perform award_points(new.user_id, 'event_attended', 'event', new.event_id);
  end if;
  return new;
end $$;
create trigger rsvp_attended after update of attended on event_rsvps for each row execute function on_rsvp_attended();

-- only hosts/staff may set attendance
create or replace function guard_rsvp_attended() returns trigger language plpgsql as $$
begin
  if new.attended is distinct from old.attended and not is_staff()
     and current_user not in ('postgres','service_role','supabase_admin') then
    raise exception 'only hosts can mark attendance';
  end if;
  return new;
end $$;
create trigger rsvp_guard before update on event_rsvps for each row execute function guard_rsvp_attended();

-- GHL entitlements (called by the webhook route with the service role)
create or replace function grant_entitlement(u uuid, tier_key text, src entitlement_source, ref text) returns void
language sql security definer set search_path = public as $$
  insert into user_entitlements (user_id, tier_id, source, status, external_ref)
  select u, id, src, 'active', ref from tiers where key = tier_key
  on conflict (user_id, tier_id) do update set status = 'active', revoked_at = null, source = excluded.source, external_ref = excluded.external_ref;
$$;
create or replace function revoke_entitlement(u uuid, tier_key text) returns void
language sql security definer set search_path = public as $$
  update user_entitlements set status = 'revoked', revoked_at = now()
   where user_id = u and tier_id = (select id from tiers where key = tier_key) and status = 'active';
$$;
revoke execute on function grant_entitlement(uuid,text,entitlement_source,text), revoke_entitlement(uuid,text), award_points(uuid,text,text,uuid,uuid), reverse_points(uuid,text,uuid,uuid) from public;

-- sidebar unread counts (posts since last visit, chat messages since last read)
create or replace function sidebar_unread() returns table (space_id uuid, unread int)
language sql stable security definer set search_path = public as $$
  select sp.id,
    case when sp.type = 'chat' then
      (select count(*)::int from chat_messages m where m.space_id = sp.id and m.deleted_at is null and m.author_id <> auth.uid()
          and m.created_at > coalesce((select last_read_at from chat_reads r where r.space_id = sp.id and r.user_id = auth.uid()), now() - interval '14 days'))
    else
      (select count(*)::int from posts p where p.space_id = sp.id and p.status = 'published' and p.deleted_at is null and p.author_id <> auth.uid()
          and p.published_at > coalesce((select last_read_at from space_memberships m where m.space_id = sp.id and m.user_id = auth.uid()), now() - interval '14 days'))
    end
  from spaces sp where can_read_space(sp.id);
$$;

-- global search across what the caller can read
create or replace function search_all(q text, lim int default 20)
returns table (kind text, id uuid, space_id uuid, title text, snippet text, rank real)
language sql stable security definer set search_path = public as $$
  with query as (select websearch_to_tsquery('english', q) as tsq)
  (select 'post', p.id, p.space_id, p.title, ts_headline('english', p.body_text, tsq), ts_rank(p.search, tsq)
     from posts p, query where p.search @@ tsq and p.status = 'published' and p.deleted_at is null and can_read_space(p.space_id))
  union all
  (select 'lesson', l.id, c.space_id, l.title, ts_headline('english', l.body_text, tsq), ts_rank(l.search, tsq)
     from lessons l join courses c on c.id = l.course_id, query where l.search @@ tsq and l.published and can_read_space(c.space_id))
  union all
  (select 'member', pr.user_id, null, pr.display_name, pr.headline, ts_rank(pr.search, tsq)
     from profiles pr, query where has_access() and pr.status = 'active' and pr.search @@ tsq)
  order by 6 desc limit lim;
$$;

-- Scout retrieval, tier-filtered
create or replace function match_assistant_documents(qv vector(1024), k int default 8)
returns table (source_type text, source_id uuid, title text, url text, chunk_text text, similarity float)
language sql stable security definer set search_path = public as $$
  select d.source_type, d.source_id, d.title, d.url, d.chunk_text, 1 - (d.embedding <=> qv)
    from assistant_documents d
   where (d.space_id is null or can_read_space(d.space_id))
     and (cardinality(d.required_tiers) = 0 or d.required_tiers && my_tier_keys() or is_staff())
   order by d.embedding <=> qv limit k;
$$;

-- updated_at triggers on every table that has the column
do $$ declare t text; begin
  for t in select table_name from information_schema.columns
           where table_schema = 'public' and column_name = 'updated_at' loop
    execute format('create trigger %I before update on %I for each row execute function touch_updated_at()', t || '_touch', t);
  end loop;
end $$;

-- =============================================================================
-- RLS
-- =============================================================================
do $$ declare t text; begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table %I enable row level security', t);
  end loop;
end $$;

-- identity
create policy levels_read  on levels for select using (true);
create policy levels_admin on levels for all using (is_admin()) with check (is_admin());
create policy profiles_read on profiles for select using (user_id = auth.uid() or has_access());
create policy profiles_self on profiles for update using (user_id = auth.uid())
  with check (user_id = auth.uid());
create policy profiles_admin on profiles for all using (is_admin()) with check (is_admin());
create policy tiers_read  on tiers for select using (true);
create policy tiers_admin on tiers for all using (is_admin()) with check (is_admin());
create policy ent_self  on user_entitlements for select using (user_id = auth.uid() or is_admin());
create policy ent_admin on user_entitlements for all using (is_admin()) with check (is_admin());
create policy mtags_read  on member_tags for select using (has_access() and (is_public or is_staff()));
create policy mtags_admin on member_tags for all using (is_admin()) with check (is_admin());
create policy ptags_read  on profile_tags for select using (has_access());
create policy ptags_admin on profile_tags for all using (is_admin()) with check (is_admin());
create policy ghl_events_admin on ghl_webhook_events for all using (is_admin()) with check (is_admin());
create policy ghl_map_admin    on ghl_product_map    for all using (is_admin()) with check (is_admin());
create policy settings_read  on site_settings for select using (true);
create policy settings_admin on site_settings for all using (is_admin()) with check (is_admin());

-- spaces
create policy groups_read  on space_groups for select using (is_staff() or visibility = 'public' or has_access());
create policy groups_admin on space_groups for all using (is_admin()) with check (is_admin());
create policy spaces_read  on spaces for select using (can_see_space(id));
create policy spaces_admin on spaces for all using (is_admin()) with check (is_admin());
create policy sm_read on space_memberships for select using (user_id = auth.uid() or can_read_space(space_id));
create policy sm_join on space_memberships for insert with check (user_id = auth.uid() and can_join_space(space_id));
create policy sm_self on space_memberships for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy sm_leave on space_memberships for delete using (user_id = auth.uid());
create policy sm_staff on space_memberships for all using (is_staff()) with check (is_staff());
create policy links_read  on space_links for select using (space_id is null and has_access() or space_id is not null and can_read_space(space_id));
create policy links_admin on space_links for all using (is_admin()) with check (is_admin());
create policy tags_read  on tags for select using (has_access());
create policy tags_admin on tags for all using (is_admin()) with check (is_admin());
create policy stags_read  on space_tags for select using (can_see_space(space_id));
create policy stags_admin on space_tags for all using (is_admin()) with check (is_admin());

-- posts
create policy posts_read on posts for select using (
  can_read_space(space_id) and deleted_at is null and (status = 'published' or author_id = auth.uid() or is_staff()));
create policy posts_insert on posts for insert with check (
  author_id = auth.uid() and can_post_in_space(space_id) and is_pinned = false and (status <> 'hidden'));
create policy posts_update_own on posts for update using (author_id = auth.uid() and deleted_at is null)
  with check (author_id = auth.uid() and can_read_space(space_id));
create policy posts_staff on posts for all using (is_staff()) with check (is_staff());
create policy ptags2_read  on post_tags for select using (exists (select 1 from posts p where p.id = post_id));
create policy ptags2_write on post_tags for all using (exists (select 1 from posts p where p.id = post_id and (p.author_id = auth.uid() or is_staff())))
  with check (exists (select 1 from posts p where p.id = post_id and (p.author_id = auth.uid() or is_staff())));

create policy attach_read on attachments for select using (
  (owner_type = 'post'         and exists (select 1 from posts p where p.id = owner_id))
  or (owner_type = 'comment'   and exists (select 1 from comments c where c.id = owner_id))
  or (owner_type = 'chat_message' and exists (select 1 from chat_messages m where m.id = owner_id))
  or (owner_type = 'dm_message'   and exists (select 1 from dm_messages m where m.id = owner_id))
  or (owner_type = 'lesson'    and exists (select 1 from lessons l where l.id = owner_id))
  or (owner_type = 'replay'    and exists (select 1 from replays r where r.id = owner_id)));
create policy attach_insert on attachments for insert with check (uploader_id = auth.uid() and has_access());
create policy attach_staff  on attachments for all using (is_staff()) with check (is_staff());

create policy comments_read on comments for select using (exists (select 1 from posts p where p.id = post_id));
create policy comments_insert on comments for insert with check (
  author_id = auth.uid()
  and coalesce((select status from profiles where user_id = auth.uid()) = 'active', false)
  and exists (select 1 from posts p join spaces s on s.id = p.space_id
               where p.id = post_id and not p.comments_locked
                 and coalesce(p.comments_enabled, s.comments_enabled)));
create policy comments_update_own on comments for update using (author_id = auth.uid()) with check (author_id = auth.uid() and is_best_answer = false);
create policy comments_staff on comments for all using (is_staff()) with check (is_staff());

create policy reactions_read on reactions for select using (has_access());
create policy reactions_insert on reactions for insert with check (
  user_id = auth.uid() and (
    (target_type = 'post' and exists (select 1 from posts p join spaces s on s.id = p.space_id where p.id = target_id and s.likes_enabled))
    or (target_type = 'comment' and exists (select 1 from comments c where c.id = target_id))
    or (target_type = 'chat_message' and exists (select 1 from chat_messages m where m.id = target_id))
    or (target_type = 'event' and exists (select 1 from events e where e.id = target_id))));
create policy reactions_delete on reactions for delete using (user_id = auth.uid());

-- chat / DMs
create policy chat_read   on chat_messages for select using (can_read_space(space_id));
create policy chat_insert on chat_messages for insert with check (author_id = auth.uid() and can_post_in_space(space_id));
create policy chat_update_own on chat_messages for update using (author_id = auth.uid()) with check (author_id = auth.uid());
create policy chat_staff  on chat_messages for all using (is_staff()) with check (is_staff());
create policy chat_reads_self on chat_reads for all using (user_id = auth.uid()) with check (user_id = auth.uid() and can_read_space(space_id));
create policy dmt_read on dm_threads for select using (in_dm_thread(id));
create policy dmp_read on dm_participants for select using (in_dm_thread(thread_id));
create policy dmp_self on dm_participants for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy dmm_read on dm_messages for select using (in_dm_thread(thread_id));
create policy dmm_insert on dm_messages for insert with check (author_id = auth.uid() and in_dm_thread(thread_id) and has_access());
create policy dmm_update_own on dm_messages for update using (author_id = auth.uid()) with check (author_id = auth.uid());

-- courses (outline visible where the space is listed; content where readable or free preview)
create policy courses_read on courses for select using (can_see_space(space_id) and (published or is_staff()));
create policy courses_admin on courses for all using (is_admin()) with check (is_admin());
create policy sections_read on course_sections for select using (can_see_space(course_space(course_id)));
create policy sections_admin on course_sections for all using (is_admin()) with check (is_admin());
create policy lessons_read on lessons for select using (
  is_staff()
  or (published and can_see_space(course_space(course_id))
      and (free_preview or (can_read_space(course_space(course_id)) and section_unlocked(section_id)))));
create policy lessons_admin on lessons for all using (is_admin()) with check (is_admin());
create policy lres_read on lesson_resources for select using (exists (select 1 from lessons l where l.id = lesson_id));
create policy lres_admin on lesson_resources for all using (is_admin()) with check (is_admin());
create policy progress_self on lesson_progress for select using (user_id = auth.uid() or is_staff());
-- progress is written only through complete_lesson() / uncomplete_lesson()
create policy quizzes_read on quizzes for select using (exists (select 1 from lessons l where l.id = lesson_id));
create policy quizzes_admin on quizzes for all using (is_admin()) with check (is_admin());
create policy qq_read on quiz_questions for select using (exists (select 1 from quizzes q where q.id = quiz_id));
create policy qq_admin on quiz_questions for all using (is_admin()) with check (is_admin());
create policy qo_admin on quiz_options for all using (is_admin()) with check (is_admin());   -- members use quiz_for_lesson()
create policy attempts_self on quiz_attempts for select using (user_id = auth.uid() or is_staff());
create policy certs_self on certificates for select using (user_id = auth.uid() or is_staff());

-- events
create policy series_read on event_series for select using (can_read_space(space_id));
create policy series_staff on event_series for all using (is_staff()) with check (is_staff());
create policy events_read on events for select using (can_read_space(space_id));
create policy events_staff on events for all using (is_staff()) with check (is_staff());
create policy etags_read on event_tags for select using (exists (select 1 from events e where e.id = event_id));
create policy etags_staff on event_tags for all using (is_staff()) with check (is_staff());
create policy rsvp_read on event_rsvps for select using (exists (select 1 from events e where e.id = event_id));
create policy rsvp_insert on event_rsvps for insert with check (
  user_id = auth.uid() and attended is null and exists (select 1 from events e where e.id = event_id and e.status = 'scheduled'));
create policy rsvp_update on event_rsvps for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy rsvp_delete on event_rsvps for delete using (user_id = auth.uid());
create policy rsvp_staff on event_rsvps for all using (is_staff()) with check (is_staff());
create policy replays_read on replays for select using (exists (select 1 from posts p where p.id = post_id));
create policy replays_staff on replays for all using (is_staff()) with check (is_staff());
create policy resources_read on resources for select using (exists (select 1 from posts p where p.id = post_id));
create policy resources_staff on resources for all using (is_staff()) with check (is_staff());

-- member layer
create policy notif_self on notifications for select using (user_id = auth.uid());
create policy notif_mark on notifications for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy nprefs_self on notification_preferences for all using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy bookmarks_self on bookmarks for all using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy follows_self on follows for all using (follower_id = auth.uid()) with check (follower_id = auth.uid() and has_access());
create policy rules_read on point_rules for select using (true);
create policy rules_admin on point_rules for all using (is_admin()) with check (is_admin());
create policy ledger_read on points_ledger for select using (has_access());     -- no insert/update/delete policy: server functions only
create policy reports_insert on reports for insert with check (reporter_id = auth.uid() and has_access());
create policy reports_self on reports for select using (reporter_id = auth.uid() or is_staff());
create policy reports_staff on reports for update using (is_staff()) with check (is_staff());
create policy modact_staff on moderation_actions for select using (is_staff());
create policy modact_insert on moderation_actions for insert with check (is_staff() and moderator_id = auth.uid());
create policy audit_admin on audit_log for select using (is_admin());
-- assistant_documents: no policies (service role only; members query via match_assistant_documents)
create policy athreads_self on assistant_threads for all using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy amsgs_self on assistant_messages for select using (exists (select 1 from assistant_threads t where t.id = thread_id and t.user_id = auth.uid()));

-- members may not change their own role/status/points
create or replace function guard_profile_update() returns trigger language plpgsql as $$
begin
  if not is_admin() and current_user not in ('postgres','service_role','supabase_admin') and (
       new.role is distinct from old.role or new.status is distinct from old.status
       or new.points_total is distinct from old.points_total or new.level_id is distinct from old.level_id) then
    raise exception 'not allowed to change role, status or points';
  end if;
  return new;
end $$;
create trigger profiles_guard before update on profiles for each row execute function guard_profile_update();

-- leaderboard (security_invoker so RLS on points_ledger applies)
create or replace view leaderboard with (security_invoker = true) as
select l.user_id,
       sum(l.points) filter (where l.created_at > now() - interval '7 days')  as points_7d,
       sum(l.points) filter (where l.created_at > now() - interval '30 days') as points_30d,
       sum(l.points) as points_all
  from points_ledger l group by l.user_id;

-- ---------- grants (Supabase defaults made explicit) + column privileges ------
grant usage on schema public to anon, authenticated;
grant select on all tables in schema public to anon;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant execute on all functions in schema public to anon, authenticated;
revoke execute on function grant_entitlement(uuid,text,entitlement_source,text), revoke_entitlement(uuid,text),
  award_points(uuid,text,text,uuid,uuid), reverse_points(uuid,text,uuid,uuid) from anon, authenticated;
-- quiz answers: only admins (via service role or admin policies) see is_correct
revoke select on quiz_options from anon, authenticated;
grant select (id, question_id, label, position, created_at, updated_at) on quiz_options to authenticated;
-- event join links: only through event_join_url()
revoke select on events from anon, authenticated;
grant select (id, series_id, space_id, title, description, host_id, starts_at, ends_at, timezone, location_type,
              location_text, join_url_visibility, cover_url, replay_post_id, rsvp_style, status, created_at, updated_at)
  on events to anon, authenticated;
revoke select on event_series from anon, authenticated;
grant select (id, space_id, title, description, host_id, rrule, timezone, duration_minutes, cover_url, rsvp_style,
              required_tiers, created_at, updated_at) on event_series to authenticated;

-- ---------- realtime ---------------------------------------------------------
alter publication supabase_realtime add table chat_messages, dm_messages, notifications, comments, reactions;

-- ---------- storage buckets --------------------------------------------------
insert into storage.buckets (id, name, public) values
  ('avatars','avatars',true), ('covers','covers',true),
  ('post-media','post-media',false), ('chat-files','chat-files',false),
  ('lesson-files','lesson-files',false), ('replay-files','replay-files',false)
on conflict do nothing;
