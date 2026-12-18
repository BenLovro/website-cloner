# Build Script — Community Platform (for Claude Code)

**Who runs this:** Chief, in Claude Code (web or desktop).
**What it builds:** a complete, freestanding community app — sign-up/login,
member profiles with an About page, free areas, member-only free trainings,
and paid (tier-gated) video courses, events, DMs, notifications, leaderboard,
admin, and an AI assistant.
**Inputs in this folder:** `ARCHITECTURE.md` (the design), `schema.sql` (the
database, already load-tested), `rls-test.sql` (the access test that must keep
passing), `mockup/*.png` (the UI mockup the owner approved: build to these) and `reference-feed.webp` (original layout reference).

---

## How to start (paste this into Claude Code)

```
Read docs/community-platform/BUILD_SCRIPT.md, ARCHITECTURE.md and schema.sql
in this repo, then build the community app phase by phase exactly as the
build script says. Stop at each phase's checkpoint, run its checks, and only
move on when they pass. Ask me before anything that costs money or touches
production (Stripe live mode, paid services, deleting data).
```

---

## Ground rules (apply to every phase)

1. **Build inside the Lovable repo**, not in this template. Before Phase 1, the
   owner creates a Lovable project → Connect to GitHub → Create Repository, and
   gives Chief the repo URL. Clone it and read its real scaffold first — if it
   differs from ARCHITECTURE §1, follow the repo, not the doc.
2. **Never replace Lovable scaffold files**: `.lovable/`, `vite.config.ts`,
   `src/router.tsx`, `src/server.ts`, `src/start.ts`, `src/routes/__root.tsx`
   (add providers inside it, don't rewrite it), `src/lib/lovable-error-reporting.ts`,
   `package.json` (add deps with `bun add`, don't hand-rewrite). One
   `package.json`. No Next.js, no `"use client"`.
3. **SSR-safe**: no `window`/`document`/`localStorage` during render; relative
   times and countdowns get `suppressHydrationWarning`; Realtime in `useEffect`.
4. **Security lives in the database.** Every table has RLS (see `schema.sql`).
   The UI may hide a locked thing, but the database must refuse it too.
   Never ship the Supabase service-role key to the browser.
5. **Brand is config.** Name, logo, colours, nav live in `src/config/brand.ts`
   and the `communities` row. Do **not** copy the reference community's logo,
   name, banner art, member names or posts — use placeholders.
6. **Each phase ends green**: `bun run build` passes, `rls-test.sql` passes,
   the phase's own checks pass, then commit with a clear message and push.
   Never push a broken build to the synced branch (usually `main`).
7. **Parallel work**: if using an agent team, each teammate works in its own
   git worktree branch on one phase-slice; the lead merges at the end of each
   phase and re-runs the checks.
8. TypeScript strict, no `any`; Tailwind classes, no inline styles; 2-space indent.

---

## Phase 0 — Accounts and setup (owner + Chief, ~30 min)

Owner provides (Chief asks for each; secrets go in env settings, **never pasted in chat**):

| Item | Where it goes |
|---|---|
| Lovable repo URL | clone target |
| Supabase project (or let Lovable Cloud create it) | `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` (client); service-role key only in Edge Function secrets |
| Stripe account, **test mode** keys | Edge Function secrets `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET` |
| Resend API key + sending domain | Edge Function secret `RESEND_API_KEY` |
| Anthropic API key (AI assistant) | Edge Function secret `ANTHROPIC_API_KEY` |
| Embeddings provider key (Voyage AI, 1024-dim, or change `vector(1024)` to match) | Edge Function secret |
| Video host (Mux or Bunny) — optional in v1, YouTube/Vimeo links work without it | Edge Function secrets |
| Brand: community name, logo (SVG/PNG), icon, brand colour | `src/config/brand.ts` |

Chief:
- Clone the Lovable repo; `bun install`; `bun run build` must pass on the untouched scaffold.
- Install Supabase CLI; `supabase init` (if not present); link to the project.
- Add deps: `@supabase/supabase-js @supabase/ssr @tanstack/react-query @tiptap/react @tiptap/starter-kit @tiptap/extension-mention @tiptap/extension-link @tiptap/extension-image @tiptap/extension-placeholder date-fns date-fns-tz zod react-hook-form @hookform/resolvers`
  (plus any shadcn components via `bunx shadcn@latest add …`).

**Checkpoint 0:** scaffold builds; Supabase linked; env vars set; nothing else changed.

---

## Phase 1 — Database (~1 hr)

1. Copy `schema.sql` to `supabase/migrations/0001_community_core.sql`.
2. `supabase db push` (or apply via the Supabase MCP / Lovable database tool).
3. `supabase gen types typescript --linked > src/lib/database.types.ts`.
4. Create `supabase/seed.sql` with **placeholder** content:
   - one community (`slug` from brand config), `is_public = true`
   - access groups: `PRO`
   - plans: PRO monthly + yearly (Stripe **test** price IDs — create them in Stripe test mode)
   - space groups + spaces mirroring the reference sidebar shape, with generic names:
     - WELCOME: Start Here (posts, `public_preview = true`), Introduce Yourself (posts), Onboarding Checklist (posts)
     - FREE TRAINING: Starter Kit (course, members only)
     - CLASSROOM (PRO): Core Modules (course, PRO), Module Archive (course, PRO), 10-Minute Wins (course, PRO)
     - COMMUNITY: Announcements (posts, `members_can_post = false`), Discussions (posts), PRO Discussions (posts, PRO)
     - EVENTS: Live Events (event), Call Replays (course, PRO)
     - MY PERKS: Tools (links)
   - nav links: Home, Courses, Events, Leaderboard, Support
   - point rules: post 3, comment 2, reaction_received 1, lesson_complete 5, event_attended 5; levels 1–9
   - one dismissible banner, two sample events, a few sample posts by a seed admin
5. Run `rls-test.sql` against the local/branch database (`supabase start` then
   `psql "$(supabase status -o env | grep DB_URL | cut -d= -f2-)" -f docs/community-platform/rls-test.sql`).
   **It must print `RLS OK`.** Add it to CI if the repo has CI.

**Checkpoint 1:** migration applied, types generated, seed loads, `RLS OK`.

---

## Phase 2 — Auth, onboarding, profile & About page (~half day)

Build:
- `lib/supabase.ts`: SSR-safe clients (browser + server via `@supabase/ssr` cookies).
- Routes: `/login`, `/signup`, `/auth/callback`, `/reset-password`, `/join/$inviteCode`.
  Email + password, magic link, Google OAuth. Clean, centred card using brand logo.
- `c.$community.tsx` `beforeLoad` guard: no session → `/login?next=`; signed in but
  not a member → **Join** page (free join for public communities; pending state if
  `require_approval`).
- **Profile-setup wizard** shown when `profiles.onboarded_at is null`:
  1. Photo (upload to `avatars` bucket, crop square) + full name + handle (live uniqueness check)
  2. Headline, location, timezone (auto-detect in `useEffect`)
  3. Community profile questions (`profile_fields`; required ones enforced)
  4. Social links
  5. Done → set `onboarded_at`, land on Start Here
- **Profile page** `/c/$community/u/$handle` with tabs: **About** (rich `about_html`,
  headline, location, social links, profile-field answers, member tags, join date,
  level + points), **Posts**, **Comments**. Cover banner image. "Message" button (DM).
- **Edit profile** `/c/$community/settings` → Profile tab: everything above plus
  a TipTap editor for the About page; Account tab (email, password, delete account);
  Notifications tab (`notification_prefs`); Billing tab (Phase 5).

Checks:
- New user can sign up → wizard → lands in community; refresh keeps session (SSR cookie).
- Handle collisions rejected; required profile questions enforced.
- About page renders rich text safely (sanitise HTML on save and render — use DOMPurify or TipTap's JSON → HTML on the server).
- Another member can view the profile; logged-out visitor cannot.

---

## Phase 3 — App shell (~half day)

Build to `ARCHITECTURE.md §2` and the reference screenshot:
- `AppShell` = `CommunityRail` (56px) + `TopBar` (70px navy, nav pills, search, bell,
  DMs, bookmarks, avatar menu) + `SpaceSidebar` (320px navy, collapsible groups,
  emoji + name + unread badge "99+", active row brand-blue, admin `⋯` menus) + `<Outlet/>`.
- **Locked spaces** (listed but not readable — PRO spaces for free members) show a
  lock icon in the sidebar; clicking opens the **Upgrade** page for that space.
- Design tokens from ARCHITECTURE as CSS variables merged into `src/styles.css`
  (`--chrome`, `--brand`, etc.), overridable from the `communities` row at runtime.
- Inter font via the route `head()` links.
- Responsive per ARCHITECTURE §7 (slide-over sidebar, bottom tab bar on mobile).
- Unread counts from `space_unread_counts()`; visiting a space updates `space_members.last_read_at`.

Checks: matches the reference layout at 1440px (screenshot side-by-side and
compare); works at 1024, 768, 390; no hydration warnings in console.

---

## Phase 4 — Posts, feed, comments (~1 day)

- Home feed `/c/$community` and per-space feed: `SpaceHeader` (cover, title, follow,
  New post, `⋯`), banners (dismissible → `banner_dismissals`), composer, infinite
  `PostCard` list (pinned first), sort: Latest / Trending / Oldest.
- `PostCard` exactly as ARCHITECTURE §2 (title, author, up to 3 member-tag chips + `+N`,
  relative time, "Posted in", 4-line clamp + See more, comment count, Like/Comment,
  bookmark, follow, `⋯` edit/delete/pin/report/copy link).
- Post composer modal: title, TipTap body (images to `post-media`, links, embeds
  for YouTube/Vimeo/Loom, @mentions → `mentions` rows), space picker (only spaces
  where `can_post_in_space`), cover image.
- Post detail page with threaded comments (1 level of replies), reactions on comments,
  live new comments via Realtime.
- Right rail: `UpcomingEventsWidget` (next 5 readable events), `TrendingPostsWidget`
  (`trending_score`, refreshed by cron: reactions + 2×comments, decayed over 7 days).
- Bookmarks page; optimistic likes with React Query.

Checks: free member cannot see PRO posts anywhere (feed, trending, search,
direct URL → upgrade page); only admins can post in Announcements; mentions
and replies create notifications.

---

## Phase 5 — Paywalls, tiers and billing (~1 day)

- **Upgrade page** (`/c/$community/upgrade?space=`): what's included in PRO, plan cards
  (monthly/yearly from `plans`), CTA → `create-checkout` Edge Function → Stripe Checkout.
- `stripe-webhook` Edge Function (verify signature!): on `checkout.session.completed`,
  `customer.subscription.updated/deleted`, `invoice.payment_failed` → upsert
  `subscriptions`, add/remove `access_group_members` (source `stripe`, `expires_at`
  = period end + grace).
- Settings → Billing: current plan, next charge, **Manage billing** → Stripe Customer Portal.
- Admin → Access groups: create tiers, link spaces to tiers, grant/revoke manually,
  invite links that grant a tier (`invitations.access_group_id`).
- Optional: free trial days on a plan.

Checks (Stripe **test mode**, card 4242…):
- Free member hits PRO course → upgrade page → pays → immediately sees the course.
- Cancel in portal → access stays until period end → then locked again (simulate with Stripe test clock).
- Webhook replay is idempotent. `rls-test.sql` still `RLS OK`.

---

## Phase 6 — Courses & video (~1 day)

- `CourseSpace`: course cover, progress %, outline of sections → lessons
  (locked members see titles with lock icons + "Upgrade to unlock"; `is_preview`
  lessons playable for them).
- Lesson page `/c/$community/s/$space/l/$lesson`: video player (Mux/Bunny player, or
  YouTube/Vimeo embed), rich body, downloadable attachments (signed URLs from
  `course-media`), Mark complete, Previous/Next, lesson comments (a post per lesson
  or a `lesson_id` column on comments — pick one and document it), resume position
  (`lesson_progress.position_s`).
- Drip: `course_sections.drip_days` → section unlocks N days after the member joined.
- `/c/$community/courses`: grid of all course spaces with progress, locked badge for PRO.
- Admin course builder: drag-and-drop sections/lessons, upload video, publish toggle,
  preview toggle.
- Awards `lesson_complete` points.

Checks: free member can watch free-training lessons and PRO preview lessons only;
PRO member can watch all; gated files can't be fetched without a valid signed URL.

---

## Phase 7 — Events (~half day)

- `EventsSpace` + `/c/$community/events`: list and month calendar, date tiles like
  the reference ("21 / Dec", time range in the viewer's timezone + tz abbreviation).
- Event page: cover, host, description, add-to-calendar (.ics), RSVP (going /
  interested), attendee avatars, **join link revealed only to RSVP'd members**
  (expose via an RPC `event_join_url(event_id)` that checks RSVP + `can_read_space`;
  revoke direct `select` of `join_url` by moving it to an `event_private` table or a
  column-privilege revoke), replay link after the event.
- Recurring events (RRULE) expanded by a cron job into child rows.
- Reminders: `pg_cron` → notifications + email 24h and 1h before.

---

## Phase 8 — Members, DMs, notifications, search (~1 day)

- Members directory with search and filters (tag, tier, location), profile hover cards.
- DMs: inbox drawer from the top bar + full page; `start_dm()` RPC; realtime messages,
  unread counts, typing indicator (presence), image attachments.
- Chat-type spaces (`chat_messages`) with threads.
- Notifications popover + page: grouped, mark all read, realtime badge; email for
  mentions/DMs and daily/weekly digest (`send-digest` cron Edge Function via Resend).
- ⌘K search across posts, lessons, events, members (`search_content()` RPC — extend
  it to lessons/events/members).

---

## Phase 9 — Leaderboard & gamification (~2 hrs)

- `/c/$community/leaderboard`: 7-day / 30-day / all-time tabs, top 10 podium + your
  rank, levels from `levels`. Level badge on avatars and profile.
- Admin → Points: edit `point_rules` and level names/thresholds.

---

## Phase 10 — Admin console (~1 day)

Admin-only (`is_community_admin`) pages: General (name, slug, approval), Branding
(logo, icon, colours, cover — live preview), Spaces & groups (create, reorder by
drag, type, visibility, tier link, public preview, who can post), Members (search,
role, ban, tags, tiers, export CSV), Member tags, Profile questions, Access groups &
plans, Invitations, Nav links, Banners, Moderation queue (`reports`), Points & levels,
AI assistant settings, Analytics (members over time, active members, posts,
lesson completions, MRR from `subscriptions`).

---

## Phase 11 — AI assistant (~half day)

- `embed-content` Edge Function triggered by DB webhook on posts/lessons/events
  insert/update: chunk (~800 tokens), embed, upsert `content_embeddings`.
- `assistant-chat` Edge Function: verify the user's JWT, embed the question,
  `match_content()` (already filters to spaces the caller can read — so it never
  leaks PRO content to free members), call the Claude API (current Sonnet model)
  with `assistant_settings.system_prompt` + retrieved chunks, stream the answer with
  source links.
- `AssistantLauncher` bottom-right pill (name + avatar from settings) → chat panel.

Check: ask the assistant about a PRO-only lesson as a free member → it must not
reveal it.

---

## Phase 12 — Hardening & launch checklist

- [ ] `bun run build` clean; no TypeScript errors; no hydration warnings
- [ ] `rls-test.sql` → `RLS OK`; extended with tests for DMs, events, comments
- [ ] Supabase **Security Advisor** and **Performance Advisor**: zero errors
- [ ] All Edge Functions verify JWT (except the Stripe webhook, which verifies its signature)
- [ ] Rate limits on post/comment/DM creation (simple per-user count check in RLS or Edge Function)
- [ ] HTML sanitised everywhere user content renders
- [ ] Accessibility pass: keyboard nav through sidebar/menus/modals, focus rings, alt text, contrast
- [ ] Lighthouse ≥ 90 performance on the feed (lazy images, paginated queries, indexes used)
- [ ] Email deliverability (SPF/DKIM on Resend domain)
- [ ] Legal pages: Terms, Privacy, Refund policy (owner supplies text)
- [ ] Stripe switched to **live** keys — **owner approves this step explicitly**
- [ ] Custom domain connected in Lovable; Supabase auth redirect URLs updated
- [ ] Brand placeholders all replaced; seed demo content removed or kept on purpose
- [ ] Pushed to the Lovable-synced branch; Lovable preview shows the app

**Definition of done:** a brand-new person can land on the public Start Here page,
sign up, set up a profile and About page, browse the free areas and free
trainings, see PRO courses listed but locked, pay with Stripe, and immediately
watch the PRO videos — and every lock above holds when tested directly against
the database, not just in the UI.
