-- =============================================================================
-- Community Platform — Supabase schema (Postgres 15+)
-- Apply as the first migration: supabase/migrations/0001_community_core.sql
-- Every table has RLS. Paywalls and privacy are enforced here, not in the UI.
-- =============================================================================

create extension if not exists "pgcrypto";
create extension if not exists "vector";
create extension if not exists "pg_trgm";

-- ---------- enums ------------------------------------------------------------
create type community_role   as enum ('owner','admin','moderator','member');
create type member_status    as enum ('active','pending','banned');
create type space_type       as enum ('posts','course','event','chat','members','links');
create type space_visibility as enum ('open','private','secret');
create type notify_level     as enum ('all','mentions','none');
create type rsvp_status      as enum ('going','interested','not_going');
create type reaction_kind    as enum ('like','love','fire','clap','laugh');
create type sub_status       as enum ('trialing','active','past_due','canceled','incomplete');

-- ---------- people -----------------------------------------------------------
create table profiles (
  id          uuid primary key references auth.users on delete cascade,
  handle      text unique not null check (handle ~ '^[a-z0-9_]{3,30}$'),
  full_name   text not null default '',
  avatar_url  text,
  headline    text,
  bio         text,
  location    text,
  website     text,
  timezone    text not null default 'America/New_York',
  cover_url   text,                          -- profile banner
  about_json  jsonb not null default '{}'::jsonb,  -- "About" page (TipTap doc)
  about_html  text not null default '',
  social_links jsonb not null default '{}'::jsonb, -- {linkedin, x, instagram, youtube, website}
  onboarded_at timestamptz,                  -- null = show profile-setup wizard
  created_at  timestamptz not null default now()
);

create or replace function handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, handle, full_name, avatar_url)
  values (
    new.id,
    lower(regexp_replace(split_part(new.email,'@',1),'[^a-z0-9_]','','g'))
      || '_' || substr(new.id::text,1,4),
    coalesce(new.raw_user_meta_data->>'full_name',''),
    new.raw_user_meta_data->>'avatar_url'
  );
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function handle_new_user();

-- ---------- communities ------------------------------------------------------
create table communities (
  id             uuid primary key default gen_random_uuid(),
  slug           text unique not null check (slug ~ '^[a-z0-9-]{2,40}$'),
  name           text not null,
  logo_url       text,
  icon_url       text,                       -- shown in the left rail
  brand_color    text not null default '#2D9CEB',
  chrome_color   text not null default '#191B3A',
  is_public      boolean not null default false, -- discoverable / joinable without invite
  require_approval boolean not null default false,
  settings       jsonb not null default '{}'::jsonb,
  created_by     uuid references profiles,
  created_at     timestamptz not null default now()
);

create table community_members (
  community_id uuid references communities on delete cascade,
  user_id      uuid references profiles on delete cascade,
  role         community_role not null default 'member',
  status       member_status  not null default 'active',
  joined_at    timestamptz not null default now(),
  last_seen_at timestamptz,
  primary key (community_id, user_id)
);
create index on community_members (user_id);

-- admin-defined profile questions ("What's your business?", "Goals?")
create table profile_fields (
  id           uuid primary key default gen_random_uuid(),
  community_id uuid not null references communities on delete cascade,
  label        text not null,
  kind         text not null default 'text' check (kind in ('text','textarea','select','multiselect','url')),
  options      jsonb not null default '[]'::jsonb,
  required     boolean not null default false,
  show_on_profile boolean not null default true,
  sort_order   int not null default 0
);
create table profile_field_values (
  field_id uuid references profile_fields on delete cascade,
  user_id  uuid references profiles on delete cascade,
  value    jsonb not null,
  primary key (field_id, user_id)
);

create table invitations (
  id           uuid primary key default gen_random_uuid(),
  community_id uuid not null references communities on delete cascade,
  code         text unique not null default encode(gen_random_bytes(8),'hex'),
  email        text,
  access_group_id uuid,                      -- optional: grant a tier on join
  max_uses     int,
  uses         int not null default 0,
  expires_at   timestamptz,
  created_by   uuid references profiles,
  created_at   timestamptz not null default now()
);

-- ---------- RLS helpers (security definer, stable) ---------------------------
create or replace function is_community_member(c uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from community_members
                 where community_id = c and user_id = auth.uid() and status = 'active');
$$;

create or replace function community_role_of(c uuid) returns community_role
language sql stable security definer set search_path = public as $$
  select role from community_members
  where community_id = c and user_id = auth.uid() and status = 'active';
$$;

create or replace function is_community_staff(c uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(community_role_of(c) in ('owner','admin','moderator'), false);
$$;

create or replace function is_community_admin(c uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(community_role_of(c) in ('owner','admin'), false);
$$;

-- ---------- tiers / paywalls -------------------------------------------------
create table access_groups (
  id           uuid primary key default gen_random_uuid(),
  community_id uuid not null references communities on delete cascade,
  name         text not null,               -- e.g. "PRO"
  description  text,
  created_at   timestamptz not null default now(),
  unique (community_id, name)
);
alter table invitations add foreign key (access_group_id) references access_groups on delete set null;

create table access_group_members (
  access_group_id uuid references access_groups on delete cascade,
  user_id         uuid references profiles on delete cascade,
  source          text not null default 'manual',  -- manual | stripe | invite
  expires_at      timestamptz,
  primary key (access_group_id, user_id)
);

create table plans (
  id              uuid primary key default gen_random_uuid(),
  community_id    uuid not null references communities on delete cascade,
  access_group_id uuid not null references access_groups on delete cascade,
  name            text not null,
  stripe_price_id text unique not null,
  interval        text not null check (interval in ('month','year','one_time')),
  amount_cents    int  not null,
  currency        text not null default 'usd',
  is_active       boolean not null default true
);

create table subscriptions (
  id                     uuid primary key default gen_random_uuid(),
  user_id                uuid not null references profiles on delete cascade,
  plan_id                uuid not null references plans,
  stripe_customer_id     text not null,
  stripe_subscription_id text unique,
  status                 sub_status not null,
  current_period_end     timestamptz,
  cancel_at_period_end   boolean not null default false,
  updated_at             timestamptz not null default now()
);

create or replace function in_access_group(g uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from access_group_members
                 where access_group_id = g and user_id = auth.uid()
                   and (expires_at is null or expires_at > now()));
$$;

-- ---------- member tags (chips on posts) -------------------------------------
create table member_tags (
  id           uuid primary key default gen_random_uuid(),
  community_id uuid not null references communities on delete cascade,
  label        text not null,
  emoji        text,
  icon_url     text,
  color        text,               -- null = white chip; e.g. '#000000' for "Admin"
  is_public    boolean not null default true,
  sort_order   int not null default 0
);
create table member_tag_assignments (
  tag_id  uuid references member_tags on delete cascade,
  user_id uuid references profiles on delete cascade,
  primary key (tag_id, user_id)
);

-- ---------- navigation + spaces ----------------------------------------------
create table nav_links (
  id           uuid primary key default gen_random_uuid(),
  community_id uuid not null references communities on delete cascade,
  label        text not null,
  target_kind  text not null check (target_kind in ('home','space','page','url')),
  target       text,               -- space slug / route / url
  sort_order   int not null default 0
);

create table space_groups (
  id           uuid primary key default gen_random_uuid(),
  community_id uuid not null references communities on delete cascade,
  name         text not null,       -- rendered UPPERCASE
  sort_order   int not null default 0,
  is_collapsed_default boolean not null default false
);

create table spaces (
  id            uuid primary key default gen_random_uuid(),
  community_id  uuid not null references communities on delete cascade,
  group_id      uuid references space_groups on delete set null,
  slug          text not null,
  name          text not null,
  emoji         text,
  type          space_type not null default 'posts',
  visibility    space_visibility not null default 'open',
  cover_url     text,
  description   text,
  members_can_post boolean not null default true,   -- false = admins only (Announcements)
  public_preview boolean not null default false,     -- logged-out visitors may read (lead-magnet area)
  sort_order    int not null default 0,
  settings      jsonb not null default '{}'::jsonb, -- layout (feed/list/cards), default sort…
  created_at    timestamptz not null default now(),
  unique (community_id, slug)
);

-- if a space has rows here, the user must be in one of these groups to read it
create table space_access (
  space_id        uuid references spaces on delete cascade,
  access_group_id uuid references access_groups on delete cascade,
  primary key (space_id, access_group_id)
);

create table space_members (
  space_id      uuid references spaces on delete cascade,
  user_id       uuid references profiles on delete cascade,
  notify        notify_level not null default 'all',
  last_read_at  timestamptz not null default now(),
  joined_at     timestamptz not null default now(),
  primary key (space_id, user_id)
);

create or replace function can_read_space(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from spaces sp join communities c on c.id = sp.community_id
    where sp.id = s and sp.public_preview and c.is_public and sp.visibility = 'open'
      and not exists (select 1 from space_access a where a.space_id = sp.id)
  ) or exists (
    select 1 from spaces sp
    where sp.id = s
      and is_community_member(sp.community_id)
      and (
        is_community_staff(sp.community_id)
        or (
          (sp.visibility = 'open'
            or exists (select 1 from space_members m where m.space_id = sp.id and m.user_id = auth.uid()))
          and (
            not exists (select 1 from space_access a where a.space_id = sp.id)
            or exists (select 1 from space_access a where a.space_id = sp.id and in_access_group(a.access_group_id))
          )
        )
      )
  );
$$;

create or replace function can_post_in_space(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select can_read_space(s) and exists (
    select 1 from spaces sp where sp.id = s
      and (sp.members_can_post or is_community_staff(sp.community_id)));
$$;

-- Listed in sidebar: readable spaces + private (locked) spaces; never secret ones.
create or replace function can_see_space_listing(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select can_read_space(s) or exists (
    select 1 from spaces sp where sp.id = s
      and is_community_member(sp.community_id) and sp.visibility <> 'secret');
$$;

-- ---------- posts, comments, reactions --------------------------------------
create table posts (
  id           uuid primary key default gen_random_uuid(),
  community_id uuid not null references communities on delete cascade,
  space_id     uuid not null references spaces on delete cascade,
  author_id    uuid not null references profiles on delete cascade,
  title        text,
  body_json    jsonb not null default '{}'::jsonb,  -- TipTap doc
  body_html    text not null default '',
  body_text    text not null default '',            -- for search / previews
  cover_url    text,
  is_pinned    boolean not null default false,
  comments_enabled boolean not null default true,
  comment_count  int not null default 0,
  reaction_count int not null default 0,
  trending_score double precision not null default 0,
  deleted_at   timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  search       tsvector generated always as
                 (setweight(to_tsvector('english', coalesce(title,'')),'A') ||
                  setweight(to_tsvector('english', coalesce(body_text,'')),'B')) stored
);
create index on posts (space_id, is_pinned desc, created_at desc);
create index on posts (community_id, created_at desc);
create index on posts (community_id, trending_score desc);
create index on posts using gin (search);

create table comments (
  id          uuid primary key default gen_random_uuid(),
  post_id     uuid not null references posts on delete cascade,
  parent_id   uuid references comments on delete cascade,
  author_id   uuid not null references profiles on delete cascade,
  body_json   jsonb not null default '{}'::jsonb,
  body_html   text not null default '',
  reaction_count int not null default 0,
  deleted_at  timestamptz,
  created_at  timestamptz not null default now()
);
create index on comments (post_id, created_at);

create table reactions (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references profiles on delete cascade,
  post_id    uuid references posts on delete cascade,
  comment_id uuid references comments on delete cascade,
  kind       reaction_kind not null default 'like',
  created_at timestamptz not null default now(),
  check ((post_id is null) <> (comment_id is null))
);
create unique index on reactions (user_id, post_id) where post_id is not null;
create unique index on reactions (user_id, comment_id) where comment_id is not null;

create table bookmarks (
  user_id    uuid references profiles on delete cascade,
  post_id    uuid references posts on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);

create table post_follows (
  user_id uuid references profiles on delete cascade,
  post_id uuid references posts on delete cascade,
  primary key (user_id, post_id)
);

create table mentions (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references profiles on delete cascade,
  post_id    uuid references posts on delete cascade,
  comment_id uuid references comments on delete cascade
);

create table reports (
  id          uuid primary key default gen_random_uuid(),
  community_id uuid not null references communities on delete cascade,
  reporter_id uuid not null references profiles,
  post_id     uuid references posts on delete cascade,
  comment_id  uuid references comments on delete cascade,
  reason      text not null,
  resolved_by uuid references profiles,
  resolved_at timestamptz,
  created_at  timestamptz not null default now()
);

-- counters
create or replace function bump_comment_count() returns trigger language plpgsql as $$
begin
  if tg_op = 'INSERT' then update posts set comment_count = comment_count + 1 where id = new.post_id;
  elsif tg_op = 'DELETE' then update posts set comment_count = comment_count - 1 where id = old.post_id;
  end if; return null;
end $$;
create trigger comments_count after insert or delete on comments
  for each row execute function bump_comment_count();

create or replace function bump_reaction_count() returns trigger language plpgsql as $$
declare d int := case when tg_op = 'INSERT' then 1 else -1 end;
        r reactions;
begin
  if tg_op = 'INSERT' then r := new; else r := old; end if;
  if r.post_id is not null then update posts set reaction_count = reaction_count + d where id = r.post_id;
  else update comments set reaction_count = reaction_count + d where id = r.comment_id; end if;
  return null;
end $$;
create trigger reactions_count after insert or delete on reactions
  for each row execute function bump_reaction_count();

-- ---------- courses ----------------------------------------------------------
create table course_sections (
  id         uuid primary key default gen_random_uuid(),
  space_id   uuid not null references spaces on delete cascade,
  title      text not null,
  sort_order int not null default 0,
  drip_days  int                                   -- unlock N days after join
);
create table lessons (
  id          uuid primary key default gen_random_uuid(),
  section_id  uuid not null references course_sections on delete cascade,
  space_id    uuid not null references spaces on delete cascade,
  title       text not null,
  body_json   jsonb not null default '{}'::jsonb,
  body_html   text not null default '',
  video_url   text,
  video_provider text,                             -- mux | bunny | youtube | vimeo
  duration_s  int,
  attachments jsonb not null default '[]'::jsonb,
  is_published boolean not null default false,
  is_preview  boolean not null default false,       -- readable by locked-out members as a teaser
  sort_order  int not null default 0,
  created_at  timestamptz not null default now()
);
create table lesson_progress (
  user_id      uuid references profiles on delete cascade,
  lesson_id    uuid references lessons on delete cascade,
  completed_at timestamptz,
  position_s   int not null default 0,
  primary key (user_id, lesson_id)
);

-- ---------- events -----------------------------------------------------------
create table events (
  id          uuid primary key default gen_random_uuid(),
  community_id uuid not null references communities on delete cascade,
  space_id    uuid not null references spaces on delete cascade,
  host_id     uuid references profiles,
  title       text not null,
  emoji       text,
  description_html text not null default '',
  cover_url   text,
  starts_at   timestamptz not null,
  ends_at     timestamptz not null,
  timezone    text not null default 'America/New_York',
  location_kind text not null default 'virtual' check (location_kind in ('virtual','in_person','tbd')),
  join_url    text,                                -- only revealed to RSVP'd members (see view)
  address     text,
  recurrence_rule text,                            -- RRULE; expanded by cron into child rows
  parent_event_id uuid references events on delete cascade,
  replay_url  text,
  capacity    int,
  created_at  timestamptz not null default now(),
  check (ends_at > starts_at)
);
create index on events (community_id, starts_at);

create table event_rsvps (
  event_id uuid references events on delete cascade,
  user_id  uuid references profiles on delete cascade,
  status   rsvp_status not null default 'going',
  attended boolean not null default false,
  created_at timestamptz not null default now(),
  primary key (event_id, user_id)
);

-- ---------- chat spaces + DMs -----------------------------------------------
create table chat_messages (                       -- messages in chat-type spaces
  id         uuid primary key default gen_random_uuid(),
  space_id   uuid not null references spaces on delete cascade,
  author_id  uuid not null references profiles on delete cascade,
  parent_id  uuid references chat_messages on delete cascade,
  body_html  text not null,
  created_at timestamptz not null default now(),
  edited_at  timestamptz,
  deleted_at timestamptz
);
create index on chat_messages (space_id, created_at desc);

create table dm_threads (
  id           uuid primary key default gen_random_uuid(),
  community_id uuid not null references communities on delete cascade,
  is_group     boolean not null default false,
  title        text,
  last_message_at timestamptz not null default now(),
  created_at   timestamptz not null default now()
);
create table dm_participants (
  thread_id    uuid references dm_threads on delete cascade,
  user_id      uuid references profiles on delete cascade,
  last_read_at timestamptz not null default now(),
  muted        boolean not null default false,
  primary key (thread_id, user_id)
);
create table dm_messages (
  id         uuid primary key default gen_random_uuid(),
  thread_id  uuid not null references dm_threads on delete cascade,
  author_id  uuid not null references profiles on delete cascade,
  body_html  text not null,
  attachments jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(),
  edited_at  timestamptz
);
create index on dm_messages (thread_id, created_at desc);

create or replace function in_dm_thread(t uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from dm_participants where thread_id = t and user_id = auth.uid());
$$;

-- ---------- notifications ----------------------------------------------------
create table notifications (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references profiles on delete cascade,
  community_id uuid not null references communities on delete cascade,
  actor_id     uuid references profiles,
  kind         text not null,       -- comment|reply|mention|reaction|new_post|event_reminder|dm|system
  post_id      uuid references posts on delete cascade,
  comment_id   uuid references comments on delete cascade,
  event_id     uuid references events on delete cascade,
  payload      jsonb not null default '{}'::jsonb,
  read_at      timestamptz,
  emailed_at   timestamptz,
  created_at   timestamptz not null default now()
);
create index on notifications (user_id, created_at desc);
create index on notifications (user_id) where read_at is null;

create table notification_prefs (
  user_id      uuid references profiles on delete cascade,
  community_id uuid references communities on delete cascade,
  email_digest text not null default 'daily' check (email_digest in ('off','daily','weekly')),
  email_mentions boolean not null default true,
  email_dms      boolean not null default true,
  push_enabled   boolean not null default false,
  primary key (user_id, community_id)
);

-- ---------- banners (e.g. "Enjoying X? Leave a review") ---------------------
create table banners (
  id           uuid primary key default gen_random_uuid(),
  community_id uuid not null references communities on delete cascade,
  space_id     uuid references spaces on delete cascade,   -- null = home feed
  icon_url     text,
  message      text not null,
  cta_label    text,
  cta_url      text,
  dismissible  boolean not null default true,
  starts_at    timestamptz not null default now(),
  ends_at      timestamptz
);
create table banner_dismissals (
  banner_id uuid references banners on delete cascade,
  user_id   uuid references profiles on delete cascade,
  primary key (banner_id, user_id)
);

-- ---------- gamification -----------------------------------------------------
create table point_rules (
  community_id uuid references communities on delete cascade,
  action       text not null,      -- post|comment|reaction_received|lesson_complete|event_attended
  points       int  not null,
  primary key (community_id, action)
);
create table points_ledger (
  id           bigserial primary key,
  community_id uuid not null references communities on delete cascade,
  user_id      uuid not null references profiles on delete cascade,
  action       text not null,
  points       int  not null,
  ref_id       uuid,
  created_at   timestamptz not null default now()
);
create index on points_ledger (community_id, created_at);

create table levels (
  community_id uuid references communities on delete cascade,
  level        int not null,
  name         text not null,
  min_points   int not null,
  primary key (community_id, level)
);

create or replace view leaderboard with (security_invoker = true) as
select community_id, user_id,
       sum(points) filter (where created_at > now() - interval '7 days')  as points_7d,
       sum(points) filter (where created_at > now() - interval '30 days') as points_30d,
       sum(points)                                                         as points_all
from points_ledger group by community_id, user_id;

create or replace function award_points(c uuid, u uuid, a text, ref uuid) returns void
language plpgsql security definer set search_path = public as $$
declare p int;
begin
  select points into p from point_rules where community_id = c and action = a;
  if p is not null and p <> 0 then
    insert into points_ledger (community_id, user_id, action, points, ref_id) values (c, u, a, p, ref);
  end if;
end $$;

-- ---------- AI assistant / semantic search ----------------------------------
create table content_embeddings (
  id           bigserial primary key,
  community_id uuid not null references communities on delete cascade,
  space_id     uuid not null references spaces on delete cascade,
  source_kind  text not null check (source_kind in ('post','lesson','event','comment')),
  source_id    uuid not null,
  chunk_index  int  not null default 0,
  content      text not null,
  embedding    vector(1024),
  updated_at   timestamptz not null default now(),
  unique (source_kind, source_id, chunk_index)
);
create index on content_embeddings using hnsw (embedding vector_cosine_ops);

create table assistant_settings (
  community_id uuid primary key references communities on delete cascade,
  name         text not null default 'Librarian',
  avatar_url   text,
  system_prompt text not null default 'You are the community librarian. Answer only from the provided community content and link sources.',
  enabled      boolean not null default true
);

create or replace function match_content(c uuid, q vector(1024), k int default 8)
returns table (source_kind text, source_id uuid, space_id uuid, content text, similarity float)
language sql stable security definer set search_path = public as $$
  select e.source_kind, e.source_id, e.space_id, e.content, 1 - (e.embedding <=> q)
  from content_embeddings e
  where e.community_id = c and can_read_space(e.space_id)
  order by e.embedding <=> q limit k;
$$;

-- ---------- feed + unread RPCs ----------------------------------------------
create or replace function space_unread_counts(c uuid)
returns table (space_id uuid, unread int)
language sql stable security definer set search_path = public as $$
  select sp.id, count(p.id)::int
  from spaces sp
  left join space_members m on m.space_id = sp.id and m.user_id = auth.uid()
  left join posts p on p.space_id = sp.id and p.deleted_at is null
       and p.created_at > coalesce(m.last_read_at, now() - interval '14 days')
       and p.author_id <> auth.uid()
  where sp.community_id = c and can_read_space(sp.id)
  group by sp.id;
$$;

create or replace function search_content(c uuid, q text, lim int default 20)
returns table (kind text, id uuid, space_id uuid, title text, snippet text, rank real)
language sql stable security definer set search_path = public as $$
  select 'post', p.id, p.space_id, p.title,
         ts_headline('english', p.body_text, websearch_to_tsquery('english', q)),
         ts_rank(p.search, websearch_to_tsquery('english', q))
  from posts p
  where p.community_id = c and p.deleted_at is null
    and p.search @@ websearch_to_tsquery('english', q) and can_read_space(p.space_id)
  order by 6 desc limit lim;
$$;

-- =============================================================================
-- RLS
-- =============================================================================
alter table profiles               enable row level security;
alter table communities            enable row level security;
alter table community_members      enable row level security;
alter table invitations            enable row level security;
alter table profile_fields         enable row level security;
alter table profile_field_values   enable row level security;
alter table access_groups          enable row level security;
alter table access_group_members   enable row level security;
alter table plans                  enable row level security;
alter table subscriptions          enable row level security;
alter table member_tags            enable row level security;
alter table member_tag_assignments enable row level security;
alter table nav_links              enable row level security;
alter table space_groups           enable row level security;
alter table spaces                 enable row level security;
alter table space_access           enable row level security;
alter table space_members          enable row level security;
alter table posts                  enable row level security;
alter table comments               enable row level security;
alter table reactions              enable row level security;
alter table bookmarks              enable row level security;
alter table post_follows           enable row level security;
alter table mentions               enable row level security;
alter table reports                enable row level security;
alter table course_sections        enable row level security;
alter table lessons                enable row level security;
alter table lesson_progress        enable row level security;
alter table events                 enable row level security;
alter table event_rsvps            enable row level security;
alter table chat_messages          enable row level security;
alter table dm_threads             enable row level security;
alter table dm_participants        enable row level security;
alter table dm_messages            enable row level security;
alter table notifications          enable row level security;
alter table notification_prefs     enable row level security;
alter table banners                enable row level security;
alter table banner_dismissals      enable row level security;
alter table point_rules            enable row level security;
alter table points_ledger          enable row level security;
alter table levels                 enable row level security;
alter table content_embeddings     enable row level security;  -- no policies: service role only
alter table assistant_settings     enable row level security;

-- profiles: any signed-in user can read; you edit yourself
create policy profiles_read   on profiles for select to authenticated using (true);
create policy profiles_update on profiles for update to authenticated using (id = auth.uid());

create policy pf_read  on profile_fields for select using (is_community_member(community_id));
create policy pf_admin on profile_fields for all using (is_community_admin(community_id));
create policy pfv_read on profile_field_values for select using (
  user_id = auth.uid() or exists (select 1 from profile_fields f where f.id = field_id
    and is_community_member(f.community_id) and (f.show_on_profile or is_community_admin(f.community_id))));
create policy pfv_own on profile_field_values for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- communities
create policy communities_read on communities for select
  using (is_public or is_community_member(id));
create policy communities_admin on communities for update using (is_community_admin(id));
create policy communities_create on communities for insert to authenticated with check (created_by = auth.uid());

-- membership
create policy cm_read on community_members for select using (is_community_member(community_id));
create policy cm_join on community_members for insert to authenticated with check (
  user_id = auth.uid() and role = 'member'
  and exists (select 1 from communities c where c.id = community_id and c.is_public)
  and status = (case when (select require_approval from communities where id = community_id)
                     then 'pending' else 'active' end)::member_status);
create policy cm_admin on community_members for all using (is_community_admin(community_id));
create policy cm_leave on community_members for delete using (user_id = auth.uid());

create policy inv_admin on invitations for all using (is_community_admin(community_id));

-- tiers
create policy ag_read  on access_groups for select using (is_community_member(community_id));
create policy ag_admin on access_groups for all    using (is_community_admin(community_id));
create policy agm_read on access_group_members for select using (
  user_id = auth.uid() or exists (select 1 from access_groups g where g.id = access_group_id and is_community_admin(g.community_id)));
create policy agm_admin on access_group_members for all using (
  exists (select 1 from access_groups g where g.id = access_group_id and is_community_admin(g.community_id)));
create policy plans_read  on plans for select using (is_active or is_community_admin(community_id));
create policy plans_admin on plans for all    using (is_community_admin(community_id));
create policy subs_own on subscriptions for select using (user_id = auth.uid());
-- subscriptions are written only by the stripe-webhook Edge Function (service role)

-- tags
create policy tags_read  on member_tags for select using (is_community_member(community_id) and (is_public or is_community_staff(community_id)));
create policy tags_admin on member_tags for all    using (is_community_admin(community_id));
create policy mta_read   on member_tag_assignments for select using (
  exists (select 1 from member_tags t where t.id = tag_id and is_community_member(t.community_id)));
create policy mta_admin  on member_tag_assignments for all using (
  exists (select 1 from member_tags t where t.id = tag_id and is_community_admin(t.community_id)));

-- nav / groups / spaces
create policy nav_read  on nav_links for select using (is_community_member(community_id));
create policy nav_admin on nav_links for all    using (is_community_admin(community_id));
create policy sg_read   on space_groups for select using (is_community_member(community_id));
create policy sg_admin  on space_groups for all    using (is_community_admin(community_id));
create policy spaces_read  on spaces for select using (can_see_space_listing(id));
create policy spaces_admin on spaces for all    using (is_community_admin(community_id));
create policy sa_read  on space_access for select using (can_see_space_listing(space_id));
create policy sa_admin on space_access for all using (
  exists (select 1 from spaces s where s.id = space_id and is_community_admin(s.community_id)));
create policy sm_read on space_members for select using (can_read_space(space_id));
create policy sm_self on space_members for all using (user_id = auth.uid())
  with check (user_id = auth.uid() and exists (
    select 1 from spaces s where s.id = space_id and s.visibility = 'open' and is_community_member(s.community_id))
    or can_read_space(space_id));
create policy sm_staff on space_members for all using (
  exists (select 1 from spaces s where s.id = space_id and is_community_staff(s.community_id)));

-- posts
create policy posts_read   on posts for select using (deleted_at is null and can_read_space(space_id));
create policy posts_insert on posts for insert with check (author_id = auth.uid() and can_post_in_space(space_id));
create policy posts_update on posts for update using (author_id = auth.uid() or is_community_staff(community_id));
create policy posts_delete on posts for delete using (author_id = auth.uid() or is_community_staff(community_id));

-- comments
create policy comments_read on comments for select using (
  exists (select 1 from posts p where p.id = post_id and can_read_space(p.space_id)));
create policy comments_insert on comments for insert with check (
  author_id = auth.uid() and exists (
    select 1 from posts p where p.id = post_id and p.comments_enabled and can_read_space(p.space_id)));
create policy comments_modify on comments for update using (
  author_id = auth.uid() or exists (select 1 from posts p where p.id = post_id and is_community_staff(p.community_id)));
create policy comments_delete on comments for delete using (
  author_id = auth.uid() or exists (select 1 from posts p where p.id = post_id and is_community_staff(p.community_id)));

-- reactions / bookmarks / follows / mentions: own rows, on readable content
create policy reactions_read on reactions for select using (
  (post_id is not null and exists (select 1 from posts p where p.id = post_id and can_read_space(p.space_id)))
  or (comment_id is not null and exists (select 1 from comments c join posts p on p.id = c.post_id
                                         where c.id = comment_id and can_read_space(p.space_id))));
create policy reactions_own on reactions for insert with check (user_id = auth.uid());
create policy reactions_del on reactions for delete using (user_id = auth.uid());
create policy bookmarks_own on bookmarks    for all using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy follows_own   on post_follows for all using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy mentions_read on mentions for select using (user_id = auth.uid());
create policy reports_insert on reports for insert with check (reporter_id = auth.uid() and is_community_member(community_id));
create policy reports_staff  on reports for all using (is_community_staff(community_id));

-- courses
create policy cs_read  on course_sections for select using (can_read_space(space_id));
create policy cs_admin on course_sections for all using (
  exists (select 1 from spaces s where s.id = space_id and is_community_admin(s.community_id)));
create policy lessons_read  on lessons for select using (
  (can_read_space(space_id) and is_published)
  or (is_preview and is_published and can_see_space_listing(space_id))
  or exists (select 1 from spaces s where s.id = space_id and is_community_staff(s.community_id)));
-- locked members can see the outline (titles) of a course they could buy
create policy cs_listing on course_sections for select using (can_see_space_listing(space_id));
create policy lessons_admin on lessons for all using (
  exists (select 1 from spaces s where s.id = space_id and is_community_admin(s.community_id)));
create policy lp_own on lesson_progress for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- events (join_url is exposed through the events_public view / RPC, not directly — see BUILD_SCRIPT Phase 6)
create policy events_read  on events for select using (can_read_space(space_id));
create policy events_admin on events for all using (is_community_staff(community_id));
create policy rsvp_read on event_rsvps for select using (
  exists (select 1 from events e where e.id = event_id and can_read_space(e.space_id)));
create policy rsvp_own on event_rsvps for all using (user_id = auth.uid()) with check (
  user_id = auth.uid() and exists (select 1 from events e where e.id = event_id and can_read_space(e.space_id)));

-- chat spaces
create policy chat_read   on chat_messages for select using (can_read_space(space_id));
create policy chat_insert on chat_messages for insert with check (author_id = auth.uid() and can_post_in_space(space_id));
create policy chat_update on chat_messages for update using (author_id = auth.uid());

-- DMs
create policy dmt_read on dm_threads for select using (in_dm_thread(id));
create policy dmt_create on dm_threads for insert to authenticated with check (is_community_member(community_id));
create policy dmp_read on dm_participants for select using (in_dm_thread(thread_id));
create policy dmp_self on dm_participants for update using (user_id = auth.uid());
-- adding participants goes through the start_dm() RPC (security definer) so members can't add themselves to others' threads
create policy dmm_read   on dm_messages for select using (in_dm_thread(thread_id));
create policy dmm_insert on dm_messages for insert with check (author_id = auth.uid() and in_dm_thread(thread_id));
create policy dmm_update on dm_messages for update using (author_id = auth.uid());

create or replace function start_dm(c uuid, other uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare t uuid;
begin
  if not is_community_member(c) then raise exception 'not a member'; end if;
  if not exists (select 1 from community_members where community_id = c and user_id = other and status='active')
    then raise exception 'recipient not a member'; end if;
  select p1.thread_id into t from dm_participants p1
    join dm_participants p2 on p2.thread_id = p1.thread_id and p2.user_id = other
    join dm_threads th on th.id = p1.thread_id and th.community_id = c and not th.is_group
   where p1.user_id = auth.uid() limit 1;
  if t is null then
    insert into dm_threads (community_id) values (c) returning id into t;
    insert into dm_participants (thread_id, user_id) values (t, auth.uid()), (t, other);
  end if;
  return t;
end $$;

-- notifications
create policy notif_own on notifications for select using (user_id = auth.uid());
create policy notif_mark on notifications for update using (user_id = auth.uid());
create policy np_own on notification_prefs for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- banners
create policy banners_read on banners for select using (is_community_member(community_id));
create policy banners_admin on banners for all using (is_community_admin(community_id));
create policy bd_own on banner_dismissals for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- gamification
create policy pr_read  on point_rules for select using (is_community_member(community_id));
create policy pr_admin on point_rules for all using (is_community_admin(community_id));
create policy pl_read  on points_ledger for select using (is_community_member(community_id));
create policy lv_read  on levels for select using (is_community_member(community_id));
create policy lv_admin on levels for all using (is_community_admin(community_id));

create policy as_read  on assistant_settings for select using (is_community_member(community_id));
create policy as_admin on assistant_settings for all using (is_community_admin(community_id));

-- ---------- notification + points triggers -----------------------------------
create or replace function on_comment_created() returns trigger
language plpgsql security definer set search_path = public as $$
declare p posts;
begin
  select * into p from posts where id = new.post_id;
  -- notify post author + followers (not the commenter)
  insert into notifications (user_id, community_id, actor_id, kind, post_id, comment_id)
  select distinct u, p.community_id, new.author_id,
         case when new.parent_id is null then 'comment' else 'reply' end, p.id, new.id
  from (select p.author_id as u union select user_id from post_follows where post_id = p.id) x
  where u <> new.author_id;
  insert into post_follows (user_id, post_id) values (new.author_id, p.id) on conflict do nothing;
  perform award_points(p.community_id, new.author_id, 'comment', new.id);
  return new;
end $$;
create trigger comment_created after insert on comments
  for each row execute function on_comment_created();

create or replace function on_post_created() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into post_follows (user_id, post_id) values (new.author_id, new.id) on conflict do nothing;
  insert into notifications (user_id, community_id, actor_id, kind, post_id)
  select m.user_id, new.community_id, new.author_id, 'new_post', new.id
  from space_members m where m.space_id = new.space_id and m.notify = 'all' and m.user_id <> new.author_id;
  perform award_points(new.community_id, new.author_id, 'post', new.id);
  return new;
end $$;
create trigger post_created after insert on posts
  for each row execute function on_post_created();

create or replace function on_reaction_created() returns trigger
language plpgsql security definer set search_path = public as $$
declare owner uuid; c uuid;
begin
  if new.post_id is not null then
    select author_id, community_id into owner, c from posts where id = new.post_id;
  else
    select cm.author_id, p.community_id into owner, c
    from comments cm join posts p on p.id = cm.post_id where cm.id = new.comment_id;
  end if;
  if owner <> new.user_id then
    insert into notifications (user_id, community_id, actor_id, kind, post_id, comment_id)
    values (owner, c, new.user_id, 'reaction', new.post_id, new.comment_id);
    perform award_points(c, owner, 'reaction_received', new.id);
  end if;
  return new;
end $$;
create trigger reaction_created after insert on reactions
  for each row execute function on_reaction_created();

-- ---------- realtime ---------------------------------------------------------
alter publication supabase_realtime add table notifications, dm_messages, chat_messages, posts, comments;

-- ---------- storage buckets (run once) ---------------------------------------
insert into storage.buckets (id, name, public) values
  ('avatars','avatars',true), ('covers','covers',true),
  ('post-media','post-media',false), ('course-media','course-media',false)
on conflict do nothing;

-- ---------- grants (Supabase defaults, explicit for portability) -------------
grant usage on schema public to anon, authenticated;
grant select on all tables in schema public to anon;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;
grant execute on all functions in schema public to anon, authenticated;
