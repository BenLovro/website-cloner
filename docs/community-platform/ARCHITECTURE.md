# Community Platform — Architecture

A freestanding, Circle-style community app: spaces organised in a sidebar, a
feed of posts, courses, events, DMs, notifications, a leaderboard, paid tiers,
and an AI assistant. Reference layout: `reference-feed.webp` (the Feed page of a
Circle-hosted community).

> **Branding rule.** The reference screenshot belongs to someone else's
> community ("AI for Business"). We copy the **layout and feature set**, never
> their logo, name, banner, member names or posts. Every brand-specific value
> lives in one config object (`src/config/brand.ts`) and the database
> (`communities` row), so the owner fills it in at the end.

---

## 1. Stack

Same stack as the rest of the owner's projects, so it can live in Lovable:

| Layer | Choice | Why |
|---|---|---|
| App framework | TanStack Start (SSR) + React 19 + TypeScript, file routes in `src/routes/` | Lovable's current scaffold. Confirm against the real repo before building (see BUILD_SCRIPT Phase 0). |
| Styling | Tailwind v4 (`src/styles.css`, `@theme inline`, oklch tokens) + shadcn/ui new-york | Lovable default |
| Icons | `lucide-react` | Matches Circle's thin-stroke icons |
| Backend | Supabase: Postgres + Row-Level Security, Auth, Storage, Realtime, Edge Functions | One managed backend; RLS enforces paywalls and privacy server-side |
| Data fetching | `@tanstack/react-query` + typed Supabase client (`supabase gen types`) | Cache, optimistic likes, infinite feeds |
| Rich text | TipTap (posts, comments, lessons) stored as JSON + rendered HTML | Mentions, embeds, images |
| Payments | Stripe Checkout + Customer Portal, webhooks in an Edge Function | Paid tiers ("PRO") |
| Email | Resend (via Edge Function) | Digests, notifications, invites |
| Video | Mux or Bunny Stream (course lessons, replays); YouTube/Vimeo embeds allowed | Circle-like lesson player |
| Live events | Zoom/Google Meet links on the event; optional embedded stream later | Keep v1 simple |
| AI assistant | Edge Function calling the Claude API, retrieval over posts/lessons with `pgvector` | The floating "Librarian" widget |
| Search | Postgres full-text (`tsvector`) v1; `pgvector` hybrid later | No extra service |

Package manager **bun**; one `package.json`; build check is `bun run build`.

---

## 2. Screen anatomy (from the reference)

```
┌──┬──────────────────────────────────────────────────────────────────────────┐
│R │ TOP BAR (h 70, navy): logo · [Home][Courses][Events][Leaderboard][Support] │
│A │                                         search · bell · DMs · saved · me  │
│I ├──────────────┬───────────────────────────────────────────────────────────┤
│L │ SIDEBAR      │ MAIN (bg #F7F7F8)                                         │
│  │ (w 320,navy) │  ┌───────────── space cover banner ─────────────┐         │
│56│ ▸ Feed       │  │                                              │         │
│px│ WELCOME!     │  ├──────────────────────────────────────────────┤         │
│  │  📍 Start    │  │ Feed                  [◇follow][New post][⋯] │         │
│w │  👋 Intro 99+│  └──────────────────────────────────────────────┘         │
│h │ CLASSROOM ⋯  │  ┌──── feed column (≈680) ────┐ ┌─ right rail (≈320) ─┐   │
│i │  AI starter  │  │ review/announcement banner │ │ Upcoming events      │   │
│t │ COMMUNITY    │  │ composer "Start a post" +  │ │  21 Dec  Title       │   │
│e │  Announce 99+│  │ post card                  │ │         1:00–1:30 PM │   │
│  │ EVENTS       │  │  title · ◇ · 🔖 · ⋯        │ ├──────────────────────┤   │
│  │ MY PERKS     │  │  avatar name [tags][+3] 1h │ │ Trending posts       │   │
│  │ AFFILIATE    │  │  Posted in <space>         │ │  avatar title/author │   │
│  │              │  │  body … See more           │ └──────────────────────┘   │
│  │              │  │  0 comments | Like Comment │        [AI assistant ●]    │
└──┴──────────────┴───────────────────────────────────────────────────────────┘
```

| Region | Component | Behaviour |
|---|---|---|
| Community rail (left, 56px, white) | `CommunityRail` | Switch between communities the user belongs to; `+` to join/create. Hidden < md. |
| Top bar | `TopBar` | Brand logo, primary nav links (configurable per community, can point to a space, a page, or URL), search (⌘K), notifications popover, DMs drawer, bookmarks, avatar menu. Active link = filled blue pill. |
| Sidebar | `SpaceSidebar` | Collapsible **space groups** (UPPERCASE labels) holding **spaces** (emoji/icon + name + unread badge, capped "99+"). Admin sees `⋯` per group (add space, reorder, settings). Active item = blue rounded row. Drawer on mobile. |
| Space header | `SpaceHeader` | Optional cover image, title, follow toggle (◇ = notification bell-ish), primary action ("New post" / "New event" / "New lesson"), `⋯` menu. |
| Feed column | `FeedList` | Banner cards (dismissable), composer, infinite list of `PostCard`. |
| Post card | `PostCard` | Title, follow/bookmark/`⋯`, author avatar + name + **member tags** (up to 3 chips then `+N`) + relative time, "Posted in {space}", body truncated at ~4 lines with "See more", comment count, Like / Comment actions, top comments preview. |
| Right rail | `UpcomingEventsWidget`, `TrendingPostsWidget` | Date tile (day / month), title, time range with tz. Trending = most engagement in last 7 days. Hidden < lg. |
| Floating | `AssistantLauncher` | Bottom-right pill with avatar + name; opens chat panel. |

### Design tokens (measured from the screenshot — refine with `getComputedStyle` if a live page is available)

| Token | Value | Use |
|---|---|---|
| `--chrome` | `#191B3A` (navy) | top bar + sidebar background |
| `--chrome-foreground` | `#FFFFFF` | sidebar text |
| `--chrome-muted` | `#C9CBE0` | sidebar icons, counts |
| `--brand` | `#2D9CEB` (Circle-style blue) | active nav pill, active sidebar row, primary buttons |
| `--background` | `#F7F7F8` | main canvas |
| `--card` | `#FFFFFF`, border `#E4E5E9`, radius `16px` | all cards |
| `--foreground` | `#191B1F` | titles |
| `--muted-foreground` | `#6B6F76` | meta text |
| badge (count) | bg `rgba(255,255,255,.08)`, border `rgba(255,255,255,.18)`, radius 8, 12px | "99+" |
| tag chip | bg white, border `#E4E5E9`, radius 6, 12px, optional icon; "Admin" chip = black bg white text | member tags |
| Font | Inter (400/500/600/700); post title 24/600, body 16/26, meta 13, sidebar item 15/500, group label 14/600 uppercase | |
| Layout | top bar 70, sidebar 320, feed max 680, right rail 320, gap 24, card padding 24 | |

All of these are CSS variables so the community owner can re-theme (brand colour, chrome colour, logo, font) from admin settings.

---

## 3. Domain model

```
community ─┬─ community_members (role: owner|admin|moderator|member) ── profile
           ├─ member_tags ── member_tag_assignments           (chips on posts)
           ├─ access_groups (tiers, e.g. Free / PRO) ── access_group_members
           │        └─ plans (Stripe price) ── subscriptions
           ├─ nav_links                                       (top bar)
           ├─ space_groups ── spaces (type: posts|course|event|chat|members|links)
           │                    ├─ space_access (which access_groups may see/post)
           │                    ├─ space_members (joined, notification level, last_read_at)
           │                    ├─ posts ── comments ── reactions / bookmarks / post_follows
           │                    ├─ course_sections ── lessons ── lesson_progress
           │                    └─ events ── event_rsvps
           ├─ banners ── banner_dismissals
           ├─ dm_threads ── dm_participants ── dm_messages
           ├─ notifications
           ├─ points_ledger ──> leaderboard (view)
           └─ content_embeddings (pgvector, for search + AI assistant)
```

### Access levels (what is free vs. paid)

| Level | Who | What they get | How it's set |
|---|---|---|---|
| **Public** | Anyone, logged out | Read-only "Start Here"-style areas (lead magnet) | `spaces.public_preview = true` on an open, untiered space in a public community |
| **Member (free)** | Signed up + joined | All open spaces, **free trainings** (course spaces with no tier), events, DMs, profile, leaderboard. Paid spaces are *listed with a lock* and show the course outline + any preview lessons | default for `community_members` |
| **Paid tier (e.g. PRO)** | Members in an access group (via Stripe or granted by admin) | Every space linked to that access group: video courses, replays, PRO discussions, PRO events | `space_access` row linking the space to the access group |
| **Staff** | owner / admin / moderator | Everything, plus admin console and moderation | `community_members.role` |

Multiple tiers are supported (e.g. PRO and VIP); a space can be unlocked by any of several tiers.

### Profiles & About page

Each person has one `profiles` row (shared across communities): photo, cover
banner, name, @handle, headline, location, timezone, social links, and a rich-text
**About** page (`about_json`/`about_html`). Each community can add its own profile
questions (`profile_fields` → `profile_field_values`), shown on the About tab.
A first-login wizard collects these (`onboarded_at` marks completion).

Key rules:

- A **space** is the unit of everything. Its `type` decides which page component renders (`PostsSpace`, `CourseSpace`, `EventsSpace`, `ChatSpace`, `MembersSpace`).
- **Visibility**: `open` (all members), `private` (listed but must request/join), `secret` (hidden unless member). **Access groups** layer paywalls on top: a space linked to the PRO access group is invisible/locked to non-PRO members. Enforced by RLS, not just the UI.
- The home **Feed** aggregates posts from every space the user can read, ordered by `pinned`, then recency (or "trending" score).
- **Unread badges** = posts created after `space_members.last_read_at` (computed by a SQL function, cached per request, capped at 99+ in UI).
- **Member tags** are admin-defined chips (icon + label + colour); `is_public` tags show on posts, max 3 then `+N`.
- **Points**: like received +1, comment +2, post +3, lesson complete +5, event attend +5 (configurable). Leaderboard = sum over 7d / 30d / all-time, with levels.

Full DDL + RLS is in `schema.sql`; `rls-test.sql` proves the free/member/paid locks hold at the database level.

---

## 4. Routes (`src/routes/`)

```
__root.tsx                          (Lovable shell — do not replace; only add providers)
index.tsx                           → redirect to /c/$community or marketing/landing
login.tsx, signup.tsx, auth.callback.tsx, reset-password.tsx
join.$inviteCode.tsx
c.$community.tsx                    → AppShell layout (rail + top bar + sidebar + <Outlet/>)
c.$community.index.tsx              → Home feed
c.$community.s.$space.tsx           → space (switches on space.type)
c.$community.s.$space.p.$post.tsx   → post detail + comments
c.$community.s.$space.l.$lesson.tsx → lesson player (course spaces)
c.$community.s.$space.e.$event.tsx  → event detail + RSVP
c.$community.courses.tsx            → all course spaces ("Courses" nav)
c.$community.events.tsx             → calendar / list of all events
c.$community.leaderboard.tsx
c.$community.members.tsx            → directory with filters (tag, access group)
c.$community.u.$handle.tsx          → profile (posts, comments, badges, points)
c.$community.messages.tsx           → DM inbox; messages.$thread.tsx
c.$community.notifications.tsx
c.$community.bookmarks.tsx
c.$community.search.tsx
c.$community.settings.tsx           → my profile / notification prefs / billing
c.$community.admin.*.tsx            → general, branding, spaces, members, tags,
                                      access groups & plans, nav links, banners,
                                      points rules, AI assistant, analytics
api.stripe-webhook.ts (or Supabase Edge Function)
```

Auth guard lives in `c.$community.tsx`'s `beforeLoad`: no session → `/login?next=…`; not a member → join/paywall page.

---

## 5. Server side

| Concern | Implementation |
|---|---|
| Auth | Supabase Auth: email magic link + password + Google. `profiles` row created by trigger on `auth.users`. |
| Authorization | RLS on every table, via SQL helpers `is_community_member()`, `community_role()`, `can_read_space()`, `can_post_in_space()`. UI hides what RLS already blocks. |
| Realtime | Supabase Realtime channels: `dm:<thread>`, `notifications:<user>`, `space:<id>` (new post toast), presence for "online" dots. |
| Notifications | DB triggers insert into `notifications` (reply, mention, like, new post in followed space, event reminder). Edge Function `send-digest` (cron) emails daily/weekly digests via Resend. |
| Payments | `create-checkout` Edge Function → Stripe Checkout. `stripe-webhook` upserts `subscriptions` and adds/removes `access_group_members`. Customer Portal for cancel/upgrade. |
| Media | Storage buckets: `avatars` (public), `covers` (public), `post-media` (auth), `course-media` (RLS by access group). Signed URLs for gated files. |
| Search | `posts.search` generated `tsvector`; `search_content(q)` RPC returns posts, lessons, members, events the caller can read. |
| AI assistant | `assistant-chat` Edge Function: embeds the question, `match_content()` over `content_embeddings` filtered by caller's readable spaces, calls Claude with the top chunks, streams answer with source links. `embed-content` function runs on insert/update via DB webhook. |
| Scheduled jobs | `pg_cron`: event reminders (24h, 1h), digest emails, trending score refresh, leaderboard materialized view refresh. |
| Moderation | Report post/comment → `reports` queue for moderators; soft-delete; ban member (`community_members.status = 'banned'`). |

---

## 6. Front-end structure

```
src/
  config/brand.ts            name, logo, colours, default nav — the ONLY brand file
  lib/supabase.ts            browser + server clients (SSR-safe)
  lib/database.types.ts      generated
  lib/queries/*.ts           react-query hooks per domain (useFeed, usePost, useSpaces…)
  components/shell/          CommunityRail, TopBar, SpaceSidebar, MobileNav, AppShell
  components/feed/           FeedList, PostCard, PostComposer, BannerCard, CommentThread,
                             ReactionBar, MemberTagChips, RichTextEditor, RichTextView
  components/spaces/         SpaceHeader, PostsSpace, CourseSpace, EventsSpace,
                             ChatSpace, MembersSpace
  components/course/         CourseOutline, LessonPlayer, ProgressBar
  components/events/         EventDateTile, EventCard, RsvpButton, CalendarView
  components/widgets/        UpcomingEventsWidget, TrendingPostsWidget
  components/dm/             InboxList, ThreadView, MessageComposer
  components/assistant/      AssistantLauncher, AssistantPanel
  components/admin/          … one component per admin page
  components/ui/             shadcn primitives (unchanged)
```

SSR gotchas: no `window`/`localStorage` during render; relative times ("1h") and
countdowns get `suppressHydrationWarning`; Realtime subscriptions start in
`useEffect`.

---

## 7. Responsive

- ≥1280: rail + sidebar + feed + right rail.
- 1024–1279: right rail drops below feed (or hidden; widgets move to `/events`).
- 768–1023: sidebar becomes a slide-over (hamburger in top bar); rail hidden.
- <768: top bar collapses to logo + icons; bottom tab bar (Home, Spaces, Messages, Notifications, Me).

---

## 8. Out of scope for v1 (listed so nobody builds them early)

Native mobile apps, live streaming built in, affiliate payouts (the "Affiliate
Hub" is a plain posts/links space in v1), workflows/automations builder, custom
domains per community, data import from Circle (possible later via Circle's
Admin API export of the owner's own community).
