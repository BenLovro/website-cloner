# Client Pro AI Community: Architecture & Build Spec

**Community name:** Client Pro AI · **Owner:** Ben Lovro · **Version:** 1.0 (Dec 18, 2026) · **Member domain:** training.clientpro.ai
**Built by:** Claude Code, phase by phase, from this file.
**Status:** Complete build spec. Structure, UI, data model, access rules and phases are final.
Content is placeholder text by design (§6) until Ben records the real material.

This file merges three things: Ben's architecture spec (product, information architecture,
content, data model, phases), the approved UI mockup (`ui-mockup/*.png`), and a database
schema that has been load-tested with an automated access test (Appendices A–C, also in
this folder as `schema.sql`, `seed.sql`, `rls-test.sql`).

> **Originality rule.** This product mirrors the *structure and feature set* of a
> Circle-based reference community. Every name, label, lesson title and description here is
> written for Client Pro AI, Grok Bot and REI BOSS. Never paste text, lesson
> wording, video titles, thumbnails, videos, downloads or brand names from the reference
> community into this product. All videos and resources must be our own or properly licensed.
> No third-party community-platform branding appears anywhere in the UI.

---

## Contents

0. [How to use this file](#0-how-to-use-this-file)
1. [Product, audiences, roles and tiers](#1-product-audiences-roles-and-tiers)
2. [Information architecture](#2-information-architecture)
3. [UI design system (the clean UI)](#3-ui-design-system-the-clean-ui)
4. [Space types and their features](#4-space-types-and-their-features)
5. [Screens and routes](#5-screens-and-routes)
6. [Content outlines (seed placeholders)](#6-content-outlines-seed-placeholders)
7. [Data model and access rules](#7-data-model-and-access-rules)
8. [Gamification](#8-gamification)
9. [Tech stack and system architecture](#9-tech-stack-and-system-architecture)
10. [Admin and moderation tools](#10-admin-and-moderation-tools)
11. [Build phases, acceptance criteria and tests](#11-build-phases-acceptance-criteria-and-tests)
12. [Repo structure](#12-repo-structure)
13. [CLAUDE.md build brief](#13-claudemd-build-brief)
14. [Open decisions for Ben](#14-open-decisions-for-ben)
- [Appendix A: schema.sql](#appendix-a-schemasql)
- [Appendix B: seed.sql](#appendix-b-seedsql)
- [Appendix C: rls-test.sql](#appendix-c-rls-testsql)

---

## 0. How to use this file

**For Claude Code:**

1. Read this whole file before writing code. When two parts seem to disagree, the order of
   authority is: §7 + Appendix A (data and access) → §2.2 (which spaces exist) → §3 (how it
   looks) → everything else.
2. Copy §13 into the repo's `CLAUDE.md`. Copy this file to `docs/spec.md`.
3. Copy Appendix A to `supabase/migrations/0001_core.sql`, Appendix B to `supabase/seed.sql`,
   Appendix C to `tests/rls/rls-test.sql`. Do not "improve" the access functions without
   re-running Appendix C.
4. Build in the phases of §11. Do not start a phase until the previous phase's acceptance
   criteria and tests pass.
5. Words in `code` are routes, tables, columns or enums: use them as written.
6. Where this file says **[Ben decides]**, use the placeholder shown and list it in your
   phase report. Never invent prices, schedules or claims.

**For Ben:** §14 lists everything still waiting on you. Nothing else blocks the build.

---

## 1. Product, audiences, roles and tiers

### 1.1 What we are building

**Client Pro AI** is the community: a freestanding, members-only web app. Inside it sits
**Grok Bot for Real Estate**, a paid training program with its own course, chat room, calls,
replays, guides and templates (the GROK BOT FOR REAL ESTATE space group, §2.2). The community combines:

- **Community:** feeds, discussions, chat rooms, introductions, show and tell, support.
- **Classroom:** onboarding checklist, AI Starter Kit, Client Pro Modules (certification track
  with quizzes), a Quick Wins gallery, and an archive.
- **Grok Bot for Real Estate training (paid program):** the program's training course plus its
  announcements, chat rooms, weekly call calendar, replays, guides, templates and product updates.
- **Events:** month calendar, recurring live-call schedule with RSVP and join links, and a
  replay library with video, transcript, summary and shared links.
- **Resource libraries:** templates, guides, prompts and a tool directory.
- **Member layer:** profiles with an About page, directory, leaderboard and levels,
  notifications, direct messages, bookmarks, search, and **Scout**, the AI help assistant.

GoHighLevel (ClientPro sub-account) stays the system for sales pages, funnels, checkout and
payments. This app owns the member experience and replaces the need for Circle.

### 1.2 Audiences

- Real estate investors (wholesalers, flippers, landlords) learning to run Grok Bot desks.
- Real estate agents and teams using Grok Bot and ClientPro AI for lead follow-up and client care.
- Ben and the Client Pro AI team (hosts, coaches, moderators, support).

### 1.3 Roles and tiers

Two separate axes: **role** (what you can do) and **tier** (what you paid for, so what you can see).

| Role | Who | Capabilities |
|---|---|---|
| `guest` | Not signed in | Public landing, login, magic-link request, "Join" link out to the GHL checkout. No member content. |
| `member` | Signed-in customer | Read spaces their tier allows, post, comment, chat, RSVP, take courses, DM, bookmark. |
| `moderator` | Team member | Everything a member can do, plus hide/restore posts and messages, lock threads, review reports, mute members, see staging spaces. Cannot change billing, tiers or settings. |
| `admin` | Ben and designated staff | Everything, plus manage spaces, courses, events, replays, resources, members, tiers, points, integrations and site settings. |

| Tier | Comes from | Sees |
|---|---|---|
| `free` (optional) | Free lead magnet / free training sign-up in GHL | Start Here, Introduce Yourself, Quick Start Guide, Need Help?, AI Starter Kit preview lessons, and every other space **listed with a lock** and an upgrade card. |
| `member` | Core paid membership in GHL | All standard spaces, all classroom content, call schedule, replays, libraries. |
| `agents` (displayed as **Grok Bot for Real Estate**) | Separate Grok Bot for Real Estate training purchase or tag in GHL (sold separately; not part of core membership) | Everything in `member` plus the GROK BOT FOR REAL ESTATE group: the training course and all program spaces. (`tiers.implies = {member}`) |
| `vip` (future) | Upsell tier | Everything plus VIP-only spaces. The flag exists now; hide it in the UI until used. (`implies = {member, agents}`) |

- Tiers are stored per user as entitlements (`user_entitlements`), so one person can hold
  several. A higher tier **implies** the ones below it through `tiers.implies`.
- Author badges: Team (moderator/admin), Member, Grok Bot, VIP, Founding Member (optional member tag).
- The tier key stays `agents` internally (schema, seed, tests); every label members see says
  "Grok Bot for Real Estate" (`tiers.name`) or "Grok Bot" (`tiers.badge_label`).
- Tier names and prices are **[Ben decides]**. Nothing here sets pricing.
- A person whose last entitlement is revoked keeps their account and profile, but all
  member content locks and they land on `/no-access`.

### 1.4 Access rules

- Every space has a `visibility`:
  - `public`: guests can see (not used at launch).
  - `members`: anyone signed in with any active tier, `free` included.
  - `tier`: requires one of `required_tiers` (implied tiers count).
  - `secret`: only members explicitly added, plus moderators/admins (for example Templates Staging).
- Every `tier` space is still **listed** in the sidebar for members who lack the tier, with a
  lock icon. Opening it shows the `LockedSpaceCard` with an upgrade button to the tier's
  `upgrade_url` (GHL offer page, set in admin).
- Course spaces show their outline to anyone who can see the listing; lesson content opens
  only with the tier, except lessons marked `free_preview`.
- Chat rooms can be **join-gated**: visible in the sidebar, but messages appear only after
  the member clicks **Join space** (creates a `space_memberships` row). Joining still requires the tier.
- All of this is enforced in Postgres by `can_see_space()`, `can_read_space()`,
  `can_join_space()` and `can_post_in_space()` (Appendix A). The UI may hide things, but the
  database is what refuses them.

---

## 2. Information architecture

### 2.1 Global chrome

- **Top bar:** logo "Client Pro AI" · Home · Classroom · Events · Leaderboard ·
  Members · Support. Right side: search (⌘K), notifications bell, direct messages,
  bookmarks, avatar menu (View profile, Edit profile, Notification settings, Dark mode,
  Keyboard shortcuts, Sign out).
- **Left sidebar:** "Feed" pinned at top, then collapsible space groups, then a small
  "Links" block (admin-managed external links such as clientpro.ai and reiboss.io).
- **Floating assistant button** bottom-right: Scout (§2.4).
- **Mobile:** sidebar becomes a drawer; top-bar icons collapse into the avatar menu; a bottom
  tab bar shows Home, Classroom, Events, Messages, Me.
- No multi-community switcher dock (single community).

### 2.2 Sidebar: space groups and spaces

This table is seeded exactly by Appendix B. "Visibility" is the stored value.

| Group | Space | Slug | Type / layout | Notes | Visibility |
|---|---|---|---|---|---|
| (top) | Feed | `/feed` | aggregated feed | Posts from all spaces the member can read; composer; right rail with Upcoming events and Trending posts | any tier |
| WELCOME | 📍 Start Here | `start-here` | post / `single` | One featured welcome post: our intro video embed, short welcome text, link to the Onboarding Checklist, three image cards (Start your first week · Get a quick win · What your membership includes) | `members` |
| WELCOME | 👋 Introduce Yourself | `introduce-yourself` | post / `list` | Pinned prompt post with intro questions; members post intros | `members` |
| WELCOME | ☑️ Onboarding Checklist | `onboarding-checklist` | course | 1 section, 6 steps, progress bar, Continue button | `tier` {member} |
| CLASSROOM | 🧭 AI Starter Kit | `ai-starter-kit` | course | Sections and video lessons with durations; first lessons are `free_preview` | `tier` {member} |
| CLASSROOM | 🎓 Client Pro Modules | `client-pro-modules` | course (certification) | Modules as sections, each ending in a quiz; certificate on completion | `tier` {member} |
| CLASSROOM | ⚡ Quick Wins | `quick-wins` | post / `cards` | Intro post plus image cards, each a short task post | `tier` {member} |
| CLASSROOM | 🗄️ Client Pro Modules: Archive | `client-pro-archive` | course | Retired module versions; `is_hidden` until it has content | `tier` {member} |
| COMMUNITY | 📣 Announcements | `announcements` | post / `feed` | Admin-only posting; members like and comment | `tier` {member} |
| COMMUNITY | 💬 Member Discussions | `discussions` | post / `feed` | Main discussion; right rail "Pinned posts"; author badges | `tier` {member} |
| COMMUNITY | 📰 Monthly Member Brief | `monthly-brief` | post / `feed` | Admin newsletter; likes on, comments off | `tier` {member} |
| COMMUNITY | 🎩 Show & Tell | `show-and-tell` | post / `feed` | Members share bots, automations and workflows for feedback | `tier` {member} |
| EVENTS | 🗓️ Call Schedule | `call-schedule` | events | Date-grouped list, Upcoming/All tabs, tag filters, RSVP | `tier` {member} |
| EVENTS | 🎥 Call Replays | `call-replays` | post / `cards` | Tag filters by series; replay detail page | `tier` {member} |
| EVENTS | 🎟️ Live Events | `live-events` | events | Summits, workshops, in-person events, closures | `tier` {member} |
| EVENTS | 📼 Event Replays | `event-replays` | post / `cards` | Tag filters by month/event | `tier` {member} |
| RESOURCES | 🧩 Templates | `templates` | post / `cards` | Bot templates, prompt packs, docs, funnel templates; tag filters | `tier` {member} |
| RESOURCES | 📚 Guides & Resources | `guides-and-resources` | post / `list` | Pinned "Start here: member guides" | `tier` {member} |
| RESOURCES | 💡 Prompts | `prompts` | post / `list` | Pinned prompt series; numbered prompt posts; members share prompts | `tier` {member} |
| RESOURCES | 🧰 Tool Directory | `tool-directory` | post / `cards` | Pinned "Read this first" plus category cards | `tier` {member} |
| RESOURCES | 🚀 Quick Start Guide | `quick-start-guide` | course | Short 5-step jumpstart | `members` |
| GROK BOT FOR REAL ESTATE | 📘 Grok Bot for Real Estate Training | `grok-bot-training` | course | The program's core training: modules and video lessons; outline in §6.8 | `tier` {agents} |
| GROK BOT FOR REAL ESTATE | 📣 Agents Announcements | `agents-announcements` | post / `feed` | Admin-only | `tier` {agents} |
| GROK BOT FOR REAL ESTATE | 🤖 Grok Bot for Real Estate Agents Chatroom | `agents-chatroom` | chat (join-gated) | Threads, reactions, attachments, mentions, pinned link chips, online/offline panel | `tier` {agents} |
| GROK BOT FOR REAL ESTATE | 🗓️ Agents Calendar | `agents-calendar` | events | Weekly agents call; RSVP | `tier` {agents} |
| GROK BOT FOR REAL ESTATE | 🎥 Agents Replays | `agents-replays` | post / `list` | Numbered weekly call replays plus bonus sessions | `tier` {agents} |
| GROK BOT FOR REAL ESTATE | 📚 Agents Guides | `agents-guides` | post / `list` | Pinned guides; member-shared docs | `tier` {agents} |
| GROK BOT FOR REAL ESTATE | 🧩 Agents Templates | `agents-templates` | post / `cards` | One post per template pack | `tier` {agents} |
| GROK BOT FOR REAL ESTATE | 🛠️ Templates Staging | `agents-templates-staging` | post / `list` | Draft area for the team | `secret` |
| GROK BOT FOR REAL ESTATE | 📣 Grok Bot Updates | `grok-bot-updates` | post / `feed` | Weekly product roundup (Scout can draft; an admin publishes) | `tier` {agents} |
| GROK BOT FOR REAL ESTATE | 💬 Share Templates & Tips | `agents-share` | chat | Members swap templates and tips | `tier` {agents} |
| SUPPORT | 🐛 Report Issues & Bugs | `report-issues` | post / `list` | Light ticketing with status tag | `tier` {member} |
| SUPPORT | 🛟 Need Help? | `need-help` | post / `single` | Hub post: account help, team support, guidelines | `members` |

Top-nav pages that are not spaces: `/courses`, `/events`, `/leaderboard`, `/members`,
`/support` (redirects to `/c/need-help`), `/bookmarks`, `/messages`, `/notifications`, `/settings/*`.

Emoji in the table are the default space icons stored in `spaces.emoji`. In the UI they
render through `SpaceIcon` (§3.6), which maps each slug to a Lucide icon so the sidebar
stays visually consistent; admins can switch a space to its emoji in settings.

### 2.3 Reference areas: included, deferred, dropped

| Reference area | Decision | Why |
|---|---|---|
| Welcome, Classroom, Events, Community | Include | Core onboarding, training and community spine. |
| Summit / live event spaces | Include as Live Events + Event Replays | Same event and card engines; content later. |
| Agents program group | Include as GROK BOT FOR REAL ESTATE (the paid training program), with its training course added at the top | Grok Bot for Real Estate is the training inside Client Pro AI; the chat room and program spaces come with it. |
| Templates, Guides, Prompts, Tool Directory, Quick Start Guide | Include | Same post-space engine. |
| Show & Tell, Report Issues, Support hub | Include | Asked for / needed. |
| Leaderboard, directory, profiles, notifications, DMs, bookmarks, search, AI assistant | Include | Core member layer. |
| Affiliate Hub | Defer to v3 | Only if Ben runs an affiliate program; it becomes a new space group with no schema change. |
| Perks / bonus tools hub | Defer, folded into Tool Directory | Duplicate for now. |
| Gender-based network chats | Drop | Not relevant; topic rooms can be added later. |
| Second program group | Drop | One program; useful spaces live in COMMUNITY/SUPPORT. |
| Multi-community switcher dock | Drop | Single community. |
| Sidebar external links | Include, admin-managed | Our links (clientpro.ai, reiboss.io). |
| Review banner on the feed | Defer | Not needed for launch. The feed banner slot is used for "finish your profile" instead (§3.6). |

### 2.4 Scout, the AI community guide

- Floating button opens a chat panel with suggested questions.
- Answers "where do I find…" and "how do I…" questions from an index of our own published
  spaces, lessons, replays, guides and templates (retrieval-augmented), with links to sources.
- Retrieves only content the asking member's tiers can see (`match_assistant_documents()`
  filters by `can_read_space()` and tiers).
- Can be @mentioned in the Agents chatroom (optional, v3).
- Gives no legal, tax or investment advice; points members to professionals.
- Knowledge sources are admin-managed; never index third-party course content.

---

## 3. UI design system (the clean UI)

The approved mockup is in `ui-mockup/` (`feed-and-course.png`, `profile.png`). Build to its
**look**: dark navy chrome, a white content area on a light grey canvas, rounded white cards,
one blue accent, Inter type, generous spacing. Build to §2.2 for **labels and structure**
(the mockup used placeholder sidebar names, "PRO" in place of tier names, and "Librarian"
in place of Scout).

### 3.1 Principles

1. **Calm and content-first.** Chrome is dark and quiet; content sits on white cards. One
   accent colour, used for the active item and the primary action only.
2. **Consistency over decoration.** Every card has the same radius, border and padding. No
   gradients, no left-border accent cards, no drop shadows on cards (border only). Shadow
   is reserved for floating things (Scout button, menus, dialogs).
3. **Locks are inviting, not hostile.** A locked space shows what's inside and one clear
   upgrade action, never an error.
4. **Every state is designed:** loading (skeletons), empty (a one-line prompt plus an action),
   locked, error (plain language plus retry).
5. **Accessible by default:** real buttons and links, visible focus rings, 4.5:1 text
   contrast, 44px touch targets, keyboard paths through menus and dialogs.

### 3.2 Design tokens

Define these in `src/app/globals.css` (Tailwind v4 `@theme inline` + shadcn variables).
Branding colours come from `site_settings` at runtime (admin → Branding) and override
`--brand` / `--chrome` via a `<style>` tag in the root layout.

```css
@import "tailwindcss";

:root {
  /* brand */
  --brand: #1F8BE0;            /* active nav pill, active sidebar row, primary button, links */
  --brand-hover: #1877C4;
  --brand-foreground: #FFFFFF;
  --chrome: #191B3A;           /* top bar + sidebar */
  --chrome-foreground: #FFFFFF;
  --chrome-muted: #C9CBE0;     /* sidebar icons, secondary text on chrome */
  --chrome-locked: #B9BBD3;    /* locked space names */
  --chrome-border: rgba(255,255,255,.08);
  --chrome-hover: rgba(255,255,255,.07);

  /* surfaces */
  --background: #F7F7F8;       /* page canvas */
  --card: #FFFFFF;
  --border: #E4E5E9;
  --muted: #F2F3F5;            /* input fills, segmented controls, icon buttons */
  --foreground: #191B1F;       /* titles + body */
  --muted-foreground: #6B6F76; /* meta text (passes 4.5:1 on white) */

  /* semantic */
  --success: #0B8A5A;  --success-soft: #E6F6EE;  --success-ink: #0B6B47;
  --warning-soft: #FFF6DD;  --warning-ink: #8A6300;
  --danger: #D93838;   --danger-soft: #FDECEC;
  --tier-badge: #F5C451;  --tier-badge-ink: #2A2000;   /* tier pill (Grok Bot, VIP) */
  --admin-badge: #111111; --admin-badge-ink: #FFFFFF;  /* "Team" author badge */

  --radius-card: 16px;  --radius-control: 8px;  --radius-chip: 6px;
  --shadow-float: 0 6px 20px rgba(25,27,58,.14);
  --focus-ring: 0 0 0 3px color-mix(in oklab, var(--brand) 35%, transparent);
}

.dark {                         /* v3 dark mode */
  --background: #0F1020; --card: #181A33; --border: #2A2D4A; --muted: #22253F;
  --foreground: #F2F3F8; --muted-foreground: #A3A6BD;
  --chrome: #0B0C1A; --success-soft: #0E2E22; --warning-soft: #33290A; --danger-soft: #3A1414;
}

@theme inline {
  --color-brand: var(--brand);  --color-chrome: var(--chrome);
  --color-background: var(--background);  --color-card: var(--card);
  --color-border: var(--border);  --color-muted: var(--muted);
  --color-foreground: var(--foreground);  --color-muted-foreground: var(--muted-foreground);
  --font-sans: "Inter", ui-sans-serif, system-ui, sans-serif;
  --radius-lg: var(--radius-card);  --radius-md: var(--radius-control);  --radius-sm: var(--radius-chip);
}
```

### 3.3 Typography (Inter, loaded with `next/font/google`, weights 400/500/600/700)

| Role | Size / line height | Weight | Notes |
|---|---|---|---|
| Page / space title (`h1`) | 24/32 | 700 | "Feed", space names, course title 30/36 on course hero |
| Post title (`h2` in cards) | 22/29 | 700 | letter-spacing −0.01em |
| Card section heading | 15/20 or 18/24 | 600 / 700 | "Upcoming events" 15; "Course outline" 18 |
| Body | 16/26 | 400 | posts, lessons, About page |
| UI text | 15/20 | 500 | nav links, sidebar items, buttons |
| Meta | 13/18 | 400 | timestamps, "Posted in", durations, muted colour |
| Group label (sidebar) | 13/16 | 600 | UPPERCASE, letter-spacing .04em |
| Chip / badge | 12/16 | 500–600 | tags, counts, tier pills |

### 3.4 Layout grid and breakpoints

```
┌──────────────────────────────────────────────────────────────────────────────┐
│ TOP BAR  h=70  bg=chrome  px=24   [logo 300w] [nav, centred] [icons][avatar] │
├───────────────┬──────────────────────────────────────────────────────────────┤
│ SIDEBAR       │ MAIN  bg=background  px=24  pb=48                            │
│ w=320 (288 at │  max-w=1024, centred                                         │
│ lg) bg=chrome │  ┌ space header card (cover optional) ─────────────────────┐ │
│ px=12 py=18   │  └─────────────────────────────────────────────────────────┘ │
│ scrolls       │  ┌ content column  flex 1, min 480 ┐ ┌ right rail 300–340 ┐  │
│ independently │  │ cards, gap 20                   │ │ widgets, gap 20     │  │
│               │  └─────────────────────────────────┘ └─────────────────────┘  │
└───────────────┴──────────────────────────────────────────────────────────────┘
                                                        [Scout button, fixed 24/24]
```

| Breakpoint | Behaviour |
|---|---|
| ≥ 1280 (`xl`) | Full layout: sidebar 320, content + right rail. |
| 1024–1279 (`lg`) | Sidebar 288; right rail drops below the content column. |
| 768–1023 (`md`) | Sidebar becomes a slide-over drawer (hamburger at left of top bar); nav links collapse to icons + "More". |
| < 768 | Top bar: hamburger, logo mark, search, bell, avatar. Bottom tab bar (Home, Classroom, Events, Messages, Me). Cards go full-width with 16px side padding; card grids become 1 column. |

Spacing scale: 4, 8, 12, 16, 20, 24, 32, 48. Card padding 24 (18–22 for compact rows and
widgets). Gap between cards 20; between columns 24.

### 3.5 Iconography and imagery

- **Icons:** `lucide-react`, stroke 1.8, 16px in the sidebar, 18–20px in the top bar and
  actions. Icon-only buttons are 36–44px squares with an `aria-label`.
- **Avatars:** circles; initials on a deterministic colour when no photo. 34px top bar,
  40px post author, 26px trending/attendee stacks, 112px profile header.
- **Covers:** space covers 1024×300 (aspect 1024/300); course thumbnails 16:9; event covers
  16:9; profile cover 200px tall. Fallback is a flat chrome-tinted block with the space icon,
  never a stock photo.
- **Video:** privacy-enhanced embeds (youtube-nocookie, Vimeo `dnt=1`, Mux player) inside a
  16:9 frame with 12px radius.

### 3.6 Components (shared, in `src/components/`)

Each spec lists structure → style → states. Use shadcn primitives underneath (Button,
DropdownMenu, Dialog, Sheet, Tabs, Tooltip, Avatar, Badge, Skeleton, Command, Popover).

**AppShell** (`shell/AppShell.tsx`): TopNav + Sidebar + main + ScoutWidget. Server component
that loads the session, profile, tier keys, sidebar tree and unread counts (`sidebar_unread()`).

**TopNav:** logo (mark + "Client Pro AI", 19/700) left; nav links centred, 15/500,
8×14 padding, 8px radius; the active link is a filled `--brand` pill, the others get
`--chrome-hover` on hover. Right: Search (opens ⌘K palette), Bell (badge with unread count,
opens `NotificationPanel` popover), Messages (opens DM drawer), Bookmarks, Avatar (menu).

**Sidebar / SpaceGroup / SidebarItem:**
- "Feed" row on top (active = brand fill).
- Group label row: UPPERCASE label, chevron to collapse (state saved per user in localStorage,
  read after mount), and for admins a `⋯` menu (Add space, Reorder, Group settings).
- Item row: `SpaceIcon` 16px + name (15/500) + right slot. Right slot shows, in priority order:
  lock icon (14px, `--chrome-muted`, `aria-label="Locked: <tier> tier"`) if the member lacks
  the tier; else an unread badge (12px text, 1×7 padding, 7px radius, 1px
  `rgba(255,255,255,.22)` border, "99+" cap); else nothing. Locked names use `--chrome-locked`.
- Active item: brand-filled row, 8px radius. Hover: `--chrome-hover`.
- "Links" block at the bottom with external-link icons.

**SpaceHeader:** white card, top corners square when a cover sits above it. Optional cover
(aspect 1024/300). Row: title (24/700), member avatar stack (optional), Follow/notify toggle
(36px square, bell icon), primary action (brand button: "New post", "New event", "Add lesson"
depending on type and permission), `⋯` menu (Space details, Notification level, Leave space,
admin Settings).

**PostCard** (`feed` layout): white card, 24 padding.
- Row 1: title (22/700) + Bookmark + `⋯`.
- Row 2: avatar 40 + name (15/500) + up to 3 `BadgeChip`s then `+N` + relative time (13,
  muted, `suppressHydrationWarning`) / second line "Posted in {space}" (13, muted, link).
- Body: rich-text preview clamped to 4 lines, then "See more". Media: first image or video at 16:9.
- Footer: right-aligned counts "12 likes · 4 comments" above a hairline; then Like and Comment
  ghost buttons (Lucide ThumbsUp / MessageCircle, 18px). Liked state = brand-coloured icon + text.
- States: pinned (pin icon before the title + "Pinned" chip); hidden (staff only, dimmed with a
  "Hidden" chip); issue status chip for Report Issues (`open` grey, `in_progress` warning,
  `resolved` success).

**PostListRow** (`list` layout): 16×20 padding, hairline between rows inside one card. Title
(15/600), like count, comment count, last replier avatar + relative time on the right.

**MediaCard** (`cards` layout): 3 columns ≥1024, 2 at md, 1 on mobile; gap 20. 16:9 cover
(12px top radius), title (16/600, 2-line clamp), optional one-line description, footer with
tag chip and counts. Whole card is one link.

**BadgeChip:** 12px text, 2×7 padding, 6px radius, 1px `--border`, white. Variants: `team`
(black fill, white text), `tier` (gold fill `--tier-badge`), `level` ("Level 3 · Closer").

**Composer:** collapsed card "Start a post" (avatar + fake input + "+" button). Opens a
Dialog: space picker (only spaces where `can_post_in_space`), title, Tiptap editor (headings,
lists, bold/italic, link, code, image, file, video embed, @mention), tag picker, cover image,
Post button (brand). Draft autosaves locally.

**CommentThread:** comments with one reply level; each has avatar 32, name + badges + time,
body, Like, Reply, `⋯` (edit/delete own; staff: hide, mark best answer). Best answer shows
a success-tinted "Best answer" chip and sorts first. Deleted shows "Comment removed".

**TagFilterChips:** "All" + space tags; pill buttons 32px tall; selected = foreground fill,
white text. Sort dropdown on the right: Latest activity · Newest · Most liked.

**PinnedPostsRail** (right rail on feed layouts): card listing pinned post titles.

**UpcomingEventsWidget:** card "Upcoming events" (15/600); up to 5 rows: `EventDateTile`
(44×46, 1px border, 8px radius, day 15/600 over month 11 muted) + title (15/500) + time range
in the viewer's timezone with zone label (13 muted).

**TrendingPostsWidget:** card "Trending posts"; rows with author avatar 26 + title (15/500,
2-line clamp) + author (13 muted).

**ProfileNudgeBanner** (feed banner slot): white card, icon in a soft-brand circle, one line
"Your profile is 60% done. Add an About section so members know who you are.", outline
button "Finish profile", dismiss ×. Shown until the profile has photo + bio + About, or dismissed.

**LockedSpaceCard / UpgradePanel:** white card; 44px soft-warning square with a lock icon;
title "This space is part of {Tier name}"; one-sentence description of what the tier
includes (admin-editable); bullet list of perks with success check icons; primary button
"Upgrade to {Tier name}" → tier `upgrade_url` (new tab); muted footnote "Secure checkout ·
Cancel anytime". On course spaces it sits in the right rail beside the outline. In the sidebar
the right-rail "Unlock" promo card (chrome background, tier pill, one line, brand button)
is shown to members missing any tier that has spaces.

**CourseHero:** chrome-coloured card, 32 padding: 16:9 thumbnail (280w) + tier/group label
+ title (30/700) + one-line promise + meta ("4 modules · 18 lessons") + progress bar + primary
"Start course" / "Continue" button (or the lock line for locked members).

**CourseOutline:** white card "Course outline" (18/700) with collapsible sections (title
15/600 + "N lessons · M min"). `LessonRow`: 30px status circle (completed = success check;
not started = empty ring; locked = lock in muted grey; preview = green play) + title (15) +
"Free preview" success chip when applicable + duration (13 muted). Locked rows are muted
and show the unlock reason on hover/focus ("Unlocks Jan 3", "Complete the previous lesson",
"Members only").

**LessonPlayer page:** left `CourseOutline` (collapsible on mobile) with progress counter;
main: back link, title, `ReplayPlayer`/video frame, `LessonBody` blocks (What you'll learn,
body, Key takeaways, Exercises, Downloads list, What's next), previous/next arrows, and
"Complete lesson" (brand) that toggles to "Completed ✓" (success outline).

**QuizForm:** one card per question (prompt 16/600, radio or checkbox options as 48px rows
with 1px border, selected = brand border + soft-brand fill). Submit disabled until every
question is answered (show "3 of 5 answered"). Results: score ring + "Passed" / "Try again",
per-question correct/incorrect marks and correct answers if `show_answers_after`, Retake button.

**EventRow:** time column (13/600 + zone), title (15/600), "Virtual" or location, host,
attendee avatar stack + "N people are going", 16:9 thumbnail (120w), `RsvpButton`.
**RsvpButton:** "RSVP" (brand outline) → "Going ✓" (brand fill); for `accept_decline`
series shows Accept / Decline. **MonthCalendar:** 7-column grid, today ringed in brand,
event chips coloured by tag, prev/next/today, calendar/list toggle.

**ReplayPlayer + TranscriptPanel:** 16:9 player with chapters list; "Show transcript" toggles
a scrollable panel (current cue highlighted); downloads (Transcript .vtt, Chat log .txt);
summary card; "Shared links" list.

**ChatStream / ChatThread / MemberPresenceList:** day separators; message = avatar 32 + name +
badges + time + body + reactions row (emoji pills with counts; hover shows who) + "N replies"
link that opens the thread panel on the right. Composer pinned to the bottom with attachment,
formatting, emoji, mention. Header: room name, member count, avatar stack, pinned link chips,
"Details" opens a Sheet with Online / Offline lists (green dot for online). Join gate: blurred
preview of the last 3 messages + "Join space" button.

**ProfileHeader + ProfileCard:** see the profile mockup: 200px cover, 112px avatar overlapping
by 48px with a 4px white ring, name (26/700), "@handle · headline" (15 muted), chips (member
type, level, location), Edit profile (own) or Message + Follow (others), tabs About · Posts ·
Comments · Spaces (selected = foreground text + 2px brand underline). Right rail: Level card
(progress bar to next level), Details (Joined, Location, Time zone, Membership), Links.
`ProfileCard` is the compact directory/hover version.

**NotificationPanel:** popover 380w from the bell with tabs Inbox · Mentions · Following;
rows with actor avatar, one-line text, relative time, unread dot; "Mark all read"; footer
link to `/notifications`.

**SearchPalette:** shadcn `Command` dialog; groups Posts, Lessons, Replays, Members, Spaces;
recent searches; ↑↓ Enter navigation.

**ScoutWidget:** fixed bottom-right pill (white, 1px border, float shadow): 34px brand circle
with a sparkle icon + "Ask Scout". Opens a 400×600 panel (full screen on mobile): header,
suggested questions as chips, messages with cited links as small cards, input. Says when it
is unsure.

**LevelBadge:** small pill "L3" next to names; full "Level 3 · Closer" on profiles.

**EmptyState / ErrorState / Skeletons:** centred in the card: muted line + one action. Every
list has a matching skeleton (grey `--muted` blocks with the real layout's geometry).

### 3.7 Motion

Only short, functional transitions: 150ms colour/background on hover, 200ms drawer/sheet
slide, 120ms dialog fade/scale. Respect `prefers-reduced-motion` (no slides; instant).

---

## 4. Space types and their features

Every space row has `type`, `layout` and a `settings` JSON for toggles.

### 4.1 Post spaces (`type = post`)

Layouts: `feed` (PostCard stack; Discussions, Show & Tell, Announcements), `list`
(PostListRow; Introduce Yourself, Guides, Prompts, Report Issues, Agents Replays), `cards`
(MediaCard grid; Call Replays, Event Replays, Templates, Quick Wins, Tool Directory),
`single` (one featured post, no composer for members; Start Here, Need Help?).

Features:
- Pinned posts (admin pin; pinned first, and listed in the Pinned posts rail on feed layouts).
- Tags per space (`space_tags`) as filter chips above the list ("All" plus tags).
- Sorting: Latest activity (default), Newest, Most liked.
- Posting permission: `everyone`, `moderators_and_up`, `admins_only`.
- Comments on/off and likes on/off per space; per-post comment override and comment lock.
- Rich text body, image and file attachments, video embeds, link previews.
- Optional cover banner per space. Unread badge in the sidebar (posts since last visit).
- Emoji reactions beyond Like (v2). Report Issues status: `open`, `in_progress`, `resolved`.

Comments: threaded one level (enforced by trigger); likes on comments; @mentions;
attachments; edit/delete own (soft delete shows "Comment removed"); staff mark best answer.

### 4.2 Chat spaces (`type = chat`)

Real-time stream grouped by day; threads; emoji reactions with counts and who reacted;
image/file attachments, embeds, link previews; @mentions of members, @team and (v3)
@Scout; header with member count, avatar stack, pinned link chips, details drawer with
Online/Offline lists; composer with attachment, formatting, embed, emoji, hashtag, mention;
join gate; unread indicator and last-read marker (`chat_reads`); soft delete and mute in space.

### 4.3 Course spaces (`type = course`)

- Overview: CourseHero with Start/Continue and progress ("Completed X of Y lessons", %),
  CourseOutline with collapsible sections, "N sections · M lessons".
- Lesson page: outline sidebar (items labelled Lesson or Quiz, check when done), progress
  counter, previous/next, Complete lesson toggle.
- Lesson body blocks: video, rich text, What you'll learn, Key takeaways, Exercises/Action
  items, Downloads (files or "make a copy" Google Doc links), What's next.
- Lesson kinds: `lesson`, `quiz`, `action_items`, `bonus`.
- Quizzes: single or multi answer, default 5 questions; Submit disabled until all are
  answered; score and (optionally) correct answers after submit; pass threshold default 80%;
  retakes allowed (`max_attempts` null); passing completes the quiz lesson; optional
  "required to finish module". **Grading runs only in `submit_quiz()`**; members can never
  select `quiz_options.is_correct`.
- Progress: per lesson `not_started` / `completed`; course % = completed ÷ published lessons.
  Written only through `complete_lesson()` / `uncomplete_lesson()`.
- Drip (off by default): by days since join, by date, or sequential. Locked lessons show a
  lock and the unlock reason. `section_unlocked()` enforces days/date in the database;
  sequential order is enforced in `complete_lesson()` callers and the UI.
- Certificate on completing Client Pro Modules (row created by `complete_lesson()`; the PDF is
  generated by a server job in v2).
- `/courses`: tabs All courses / My courses, tag filters, cards with cover, progress %, title, group.

### 4.4 Event spaces (`type = events`) and the global calendar

- Space view: cover, tabs Upcoming / All, tag filters, events grouped by date header
  ("Monday, December 21").
- EventRow and event detail as in §3.6; detail shows recurrence text ("Repeats every
  Tuesday"), "Show all events", "Join virtual event", RSVP, attendee count, like, bookmark,
  Add to calendar (Google, Outlook, .ics).
- Recurrence: weekly, biweekly, monthly as an RRULE on `event_series`; a job generates
  occurrences 90 days ahead so each has its own RSVPs and replay.
- Times stored in UTC plus the event's IANA zone (default America/New_York); displayed in the
  member's profile timezone with a zone label.
- **Join link visibility:** `all`, or `rsvp_only` (only RSVP'd members, from 15 minutes before
  start). The `join_url` column is not selectable by members; the app calls `event_join_url()`.
- Replay linking: admin attaches a replay post; past occurrences show "Watch replay".
- `/events`: month grid, prev/next/today, tag filters (All, Live Calls, Grok Bot for Real Estate,
  Workshops), calendar/list toggle. Optional Accept/Decline labels for program calls.

### 4.5 Card-gallery hubs

A post space in `cards` layout whose cards open posts (a category, a template pack, a quick
win). Optional pinned intro post renders above the grid as a banner card.

### 4.6 Replay detail page

Back link; player with chapters; "Show transcript"; downloads (Transcript .vtt, Chat log
.txt); meeting summary; shared links; like, comment, bookmark; metadata (series tag, call
date, host, duration, linked event occurrence).

---

## 5. Screens and routes

Next.js App Router. `(public)` routes need no session; `(member)` routes require a session
and `has_access()` (else redirect to `/no-access`); `(admin)` routes require `admin`
(moderators get `/admin/moderation` only).

| Route | Page | Main components |
|---|---|---|
| `/` | Redirect | `/feed` if signed in with access, else `/login`. |
| `/login` | Sign in | Email field, "Email me a sign-in link", Google button, "Use the email you purchased with", help link. |
| `/auth/callback` | Auth callback | Session exchange, redirect to `next` or `/feed` (or `/welcome` if `onboarded_at` is null). |
| `/welcome` | First-run profile setup | 3 steps: photo + name + member type → headline, city/state, timezone (auto-detected) → short bio + About + links. Sets `onboarded_at`. Skippable. |
| `/no-access` | No membership | Message, support link, offer link. |
| `/feed` | Home feed | ProfileNudgeBanner, Composer, PostCards, right rail: Upcoming events, Trending posts, Unlock promo (if any tier missing). |
| `/c/[spaceSlug]` | Space dispatcher | Renders post / chat / course / events view by `spaces.type`; LockedSpaceCard if not readable. |
| `/c/start-here` | Start Here | Single featured post: video, text, checklist link, three image cards. |
| `/c/[courseSlug]` | Course overview | CourseHero, CourseOutline, UpgradePanel if locked. |
| `/c/[courseSlug]/lessons/[lessonSlug]` | Lesson or quiz | Outline sidebar, LessonPlayer or QuizForm. |
| `/courses` | Courses index | Tabs, tag filters, course cards with progress. |
| `/c/[spaceSlug]/p/[postId]` | Post detail | Full post + CommentThread; replay posts add player, transcript, downloads, summary, links. |
| `/events` | Calendar | MonthCalendar, filters, list toggle. |
| `/events/[eventId]` | Event detail | Cover, host, description, date/time card, recurrence, join link, RSVP, attendees, add to calendar, replay link. |
| `/leaderboard` | Leaderboard | Own-level card, ladder, period tabs, "How points work", ranked list. |
| `/members` | Directory | Own card, count, search, filters (Online, Recently joined, Location, Tag, Member type), member cards with Message; map view (v3). |
| `/members/[userId]` | Profile | ProfileHeader, tabs About · Posts · Comments · Spaces. |
| `/settings/profile` | Edit profile | Photo, cover, name, headline, member type, city/state, timezone, short bio, **About editor** (Tiptap), social links, DM opt-in. |
| `/settings/notifications` | Notifications | Matrix of types × in-app/email, digest choice. |
| `/settings/account` | Account | Email, sign out, membership status (read-only; managed in GHL) with upgrade links. |
| `/notifications` | Notifications | Tabs Inbox, Mentions, Following, All, Archived; mark all read. |
| `/messages`, `/messages/[threadId]` | Direct messages | Thread list, conversation, composer, new message. |
| `/bookmarks` | Bookmarks | Tabs Posts, Comments, Events, Lessons, Messages. |
| `/support` | Support | Redirect to `/c/need-help`. |
| `/admin/*` | Admin | See §10. |

### 5.1 Key screen wireframes

**Home feed** (matches `ui-mockup/feed-and-course.png`, left):

```
TOP BAR  [■ Client Pro AI]   (Home) Classroom Events Leaderboard Members Support   ⌕ 🔔 💬 🔖 (JR)
SIDEBAR                         │ ┌──────────────── cover image (optional) ────────────────┐
[≡ Feed]  ← active              │ │                                                        │
WELCOME                         │ ├────────────────────────────────────────────────────────┤
  ◎ Start Here                  │ │ Feed                               [🔔] [New post] [⋯] │
  ◎ Introduce Yourself    99+   │ └────────────────────────────────────────────────────────┘
  ◎ Onboarding Checklist        │ ┌ ProfileNudgeBanner ───────────┐ ┌ Upcoming events ─────┐
CLASSROOM                       │ └───────────────────────────────┘ │ [21|Dec] Welcome call│
  ◎ AI Starter Kit         6    │ ┌ (JR) Start a post         [+] ┐ │ [22|Dec] Training    │
  ◎ Client Pro Modules     🔒   │ └───────────────────────────────┘ ├──────────────────────┤
  …                             │ ┌ PostCard ─────────────────────┐ │ Trending posts       │
GROK BOT FOR REAL ESTATE        │ │ Title                 🔖  ⋯   │ ├──────────────────────┤
  ◎ Agents Chatroom        🔒   │ │ (AV) Name [Team][Grok Bot] 1h │ │ [Grok Bot] Unlock the│
LINKS                           │ │ Posted in Announcements       │ │ Grok Bot program [→] │
  ↗ ClientPro AI                │ │ Body… See more                │ └──────────────────────┘
  ↗ REI BOSS                    │ │            12 likes · 4 comm. │
                                │ │ 👍 Like   💬 Comment          │          ( ✦ Ask Scout )
```

**Start Here** (`single` layout): space header (title + member avatar stack + notify + ⋯);
one featured post card: title with wave emoji, 16:9 video, welcome paragraph, "Your first
step: complete the **Onboarding Checklist**" (link), short line, reactions + Like; below,
three image cards in a row (Start your first week · Get a quick win · What your membership
includes), each linking to its space.

**Locked course** (matches `ui-mockup/feed-and-course.png`, right): CourseHero (chrome card)
→ two columns: CourseOutline (lessons with lock circles; preview lessons with green play +
"Free preview") and UpgradePanel (lock tile, "This course is part of Member", perks, Upgrade
button, footnote).

**Course overview (unlocked):** CourseHero with progress bar "Completed 4 of 18 lessons ·
22%" and Continue → CourseOutline with completion circles.

**Lesson:**

```
← Client Pro Modules                                      Lesson 3 of 8 · Module 2
┌ outline 300 ─────────┐ ┌ main ──────────────────────────────────────────────────┐
│ Module 2             │ │ Briefing formula: role, goal, context, format, limits  │
│ ✓ Welcome            │ │ ┌──────────────── 16:9 video ─────────────────────────┐ │
│ ✓ Why vague…         │ │ └────────────────────────────────────────────────────┘ │
│ ● A simple briefing  │ │ What you'll learn • … • …                              │
│ ○ Back-and-forth     │ │ Body text…                                             │
│ ○ Module 2 Quiz      │ │ Key takeaways · Exercise · Downloads (↓ Brief template) │
└──────────────────────┘ │ [← Previous]          [Complete lesson]       [Next →] │
                         └────────────────────────────────────────────────────────┘
```

**Event space:** header with cover → tabs Upcoming | All → tag chips → "Monday, December 21"
→ EventRows → next date group…

**Chat room:**

```
┌ 🤖 Agents Chatroom · 128 members (av)(av)(av)  [Setup guide][Templates]  [Details] ┐
├────────────────────────────────────────────────────────────────┬───────────────────┤
│ ──── Today ────                                                 │ Thread            │
│ (AV) Name [Grok Bot] 10:42  message text                        │ original message  │
│      👍 3  🔥 1      2 replies →                                │ reply…            │
│ (AV) Name 10:45  message with attachment [file.pdf]             │ reply…            │
├────────────────────────────────────────────────────────────────┤ [reply composer]  │
│ [📎] [B] [☺] [@]  Message #agents-chatroom              [Send] │                   │
└────────────────────────────────────────────────────────────────┴───────────────────┘
```

**Profile, About tab** (matches `ui-mockup/profile.png`): cover → avatar + name + handle ·
headline + Edit profile → chips → tabs → About card (rich text) + "Get to know me" card
(member type, market, goals) → right rail: Level, Details, Links.

**Leaderboard:** own-level card (avatar, "Level 3 · Closer", points, progress to next level,
ladder of 9 levels) → tabs 7 days · 30 days · All time + "How points work" → ranked rows
(rank, avatar, name, LevelBadge, points in period).

**Members:** own card + "1,240 members" + search + filter chips (Online, Recently joined,
Member type, Location, Tag) → 3-column ProfileCard grid with Message buttons; infinite scroll.

---

## 6. Content outlines (seed placeholders)

Our own wording; placeholders until Ben records. `scripts/seed-content.ts` creates these as
posts, courses, sections, lessons and quizzes (quiz questions are placeholders with one
correct option each, marked `[Draft question]`).

### 6.1 Start Here (single featured post)

Our own welcome video (placeholder embed) · short welcome paragraph in Ben's voice · "Step
one: work through the Onboarding Checklist" link · three cards: Your first week · Get a
quick win today · What's included in your membership.

### 6.2 Onboarding Checklist (course, 1 section, 6 steps)

Section: **Get set up in six quick steps**

1. **Complete your profile and notification settings.** Add your photo, name, market/city,
   role (investor, agent, team lead, other), a short bio and your About page. Choose which
   notifications arrive in-app and by email.
2. **Save a seat on the live calls.** RSVP on the Call Schedule for the weekly welcome call,
   the weekly training call and office hours. Show where the full calendar lives.
3. **Read the community guidelines.** Be respectful, keep member information private, no
   unsolicited pitching, report problems to moderators, and how moderation works.
4. **Set up your Grok Bot workspace.** Sign in to Grok Bot, confirm you can open a chat, and
   bookmark the setup guide in Guides & Resources. (Exact steps written by Ben's team.)
5. **Introduce yourself to the group.** Post in Introduce Yourself using the pinned prompt:
   who you are, your market, what you invest in or sell, and one thing you want Grok Bot to
   take off your plate.
6. **Pick your next step.** New to AI: start the AI Starter Kit. Ready to build: start Client
   Pro Modules. Short on time: try one Quick Win.

Each step: short instructions, a button to the relevant place, "Mark step complete".
Auto-complete hooks (server, v2): step 1 when the profile has photo + bio + About; step 2 on
first RSVP; step 5 on first post in Introduce Yourself.

### 6.3 Quick Start Guide (course, 1 section, 5 lessons)

Section **Your first hour with Grok Bot**: 1. Before you start: what you'll need · 2. Your
first conversation with Grok Bot · 3. Teach it your voice and business basics · 4. Your first
useful result for your business · 5. Where to go next.

### 6.4 AI Starter Kit (course)

| Section | Lesson | Format | Duration (placeholder) |
|---|---|---|---|
| Welcome | Welcome to the AI Starter Kit (`free_preview`) | Text + short video | 1–2 min |
| Lesson 1: AI basics for real estate pros | What AI can and can't do for investors and agents (`free_preview`) | Video | ~7 min |
| Lesson 2: Asking better questions | How to brief an AI assistant so the answer is actually useful | Video | ~6 min |
| Lesson 3: AI inside a real estate business | Everyday jobs AI can take on: follow-up, listings, deal notes, content | Video | ~6 min |
| Lesson 4: Meet Grok Bot | From chat assistant to AI teammate: what a bot desk is | Video | ~5 min |
| Wrap-up | You did it: share feedback and choose your next course | Text + feedback prompt | 1 min |
| Archive (hidden) | Earlier Starter Kit recordings | Video list | n/a |

### 6.5 Client Pro Modules (certification track)

15 sections (Welcome + 14 modules), 98 items (84 lessons + 14 quizzes). Every module ends with
a 5-question quiz. `is_certification = true`.

- **Welcome to Client Pro Modules:** Start here: welcome from Ben · How to use this course
  (order, pace, exercises) · The finish line: a real estate business run with AI teammates
- **Module 1: AI Foundations for Real Estate:** Welcome to Module 1 · AI in plain terms ·
  Kinds of AI you'll run into (chat, generative, predictive, agents) · How large language
  models work, without the jargon · Choosing tools by job, not by hype · Using AI responsibly
  with client and seller data · Where are you on the AI adoption ladder? · Module 1 Quiz
- **Module 2: Build Your Business Brain:** Welcome to Module 2 · Why a trained assistant beats
  a blank one · What your assistant needs to know about you and your business · The business
  brain interview: markets, buy box, services, voice · Loading your business brain into Grok
  Bot and testing it · Keeping your business brain current · Module 2 Quiz
- **Module 3: Briefing Grok Bot Like a Pro:** Welcome to Module 3 · Why vague requests get
  vague results · A simple briefing formula: role, goal, context, format, limits · Working in
  back-and-forth instead of one-shot prompts · Write your first three reusable briefs ·
  Module 3 Quiz
- **Module 4: Design Your AI Team:** Welcome to Module 4 · From one assistant to a team of
  desks · Common desks for investors: acquisitions, underwriting, transactions, rehab,
  disposition · Common desks for agents: lead follow-up, listing prep, client care,
  marketing · Mapping your own desk chart · Module 4 Quiz
- **Module 5: Your AI Growth Plan:** Welcome to Module 5 · Where AI saves time, makes money,
  and improves client experience · Auditing your current week · Choosing your first
  high-value use case · Writing a 90-day AI focus plan · Module 5 Quiz
- **Module 6: Know Your Sellers and Clients:** Welcome to Module 6 · Why generic messaging
  fails · What to learn about motivated sellers, buyers, and clients · Researching your
  market with AI · Building seller and client profiles · Your phrase bank: words your market
  actually uses · Module 6 Quiz
- **Module 7: Your Offer and Message:** Welcome to Module 7 · The messaging gap · Stating your
  value in one clear sentence · Benefits, proof, and your unique angle · Building a message
  kit with AI (scripts, emails, texts) · Module 7 Quiz
- **Module 8: Consistent Content Without the Grind:** Welcome to Module 8 · Content types that
  bring in real estate leads · Content pillars and a 30-day calendar · Turning one idea into
  many posts · Your weekly content routine with Grok Bot · Module 8 Quiz
- **Module 9: Listing, Property, and Video Content:** Welcome to Module 9 · Why visuals move
  buyers and sellers · Creating images and graphics with AI · Short-form video workflow from
  script to post · Repurposing a listing or deal story into visual content · Module 9 Quiz
- **Module 10: A Simple Lead Funnel in ClientPro AI:** Welcome to Module 10 · What a funnel
  does · Creating a lead magnet for sellers or buyers · Landing page copy that earns the
  click · Welcome and follow-up email sequence · Thank-you pages and connecting the pieces ·
  Your funnel blueprint · Module 10 Quiz
- **Module 11: Finding and Attracting Leads:** Welcome to Module 11 · Being visible in your
  market · Posts that invite conversations · Showing up where sellers and clients spend time
  · AI-assisted outreach that stays personal · Your 30-day lead plan · Module 11 Quiz
- **Module 12: Speed-to-Lead and Follow-Up:** Welcome to Module 12 · Why response time decides
  deals · Nurture sequences that sound like you · The seller and client conversation · AI text
  and voice assistants for first response · Mapping your follow-up pipeline · Module 12 Quiz
- **Module 13: Deals, Transactions, and Handoffs:** Welcome to Module 13 · From signed contract
  to closing: the stages · Keeping documents and deadlines in one place · Handing work between
  desks without dropping details · Weekly deal review with your AI team · Module 13 Quiz
- **Module 14: Systems, Automation, and Your Operating Rhythm:** Welcome to Module 14 ·
  Checking that your pieces connect · The automation mindset · Automations worth building
  first · Your automation audit · Running your week with BOSS: Scoreboard, Weekly Momentum
  Meeting, Quarterly Goals · Your AI business blueprint · You made it: certificate and next
  steps · Module 14 Quiz

### 6.6 Libraries

- **Quick Wins** (cards; each a 5–10 minute task): Turn one deal story into a week of posts ·
  Rewrite a listing description in your voice · Draft a seller follow-up text in two minutes ·
  Turn a rambling voice memo into a clean email · Build a buyer FAQ from real questions ·
  Summarize a call recording into next steps · Prep questions for a seller appointment.
- **Templates** (cards; tags Bot Setups, Prompt Packs, Seller Scripts, Agent Follow-Up,
  Listing Marketing, Funnels & Pages, Deal Tracking Sheets, SOPs & Checklists): Investor Desk
  Starter Setup · Listing Agent Follow-Up Pack · Seller Call Notes Template · Weekly Scoreboard
  Sheet · Lead Intake Form Template · Closing Checklist Template.
- **Guides & Resources** (list; pinned "Start here: your member guides"): Grok Bot basics guide
  · Glossary of AI and real estate terms · Desk setup checklist · Community guidelines ·
  Recording and privacy checklist · Member-shared resources.
- **Prompts** (list; pinned Prompt of the Day announcement): numbered posts #1–#30, one real
  estate prompt each; members share their own.
- **Tool Directory** (card hub; pinned "Read this first" with affiliate disclosure if any):
  AI Assistants & Bots · CRM & Follow-Up · Real Estate Data & Comps · Lead Generation ·
  Marketing & Content · Design & Images · Video & Audio · Documents & E-Signature · Project &
  Task Management · Automation & Integrations · Websites & Funnels · Bookkeeping & Finance.

### 6.7 Replay categories and live calls

- Call Replays tags: Welcome Call, Weekly Training, Office Hours, GHL Workshop, Grok Bot
  for Real Estate, Member Spotlight, Bonus. Event Replays: by month and event. Agents Replays:
  Week 1…N, Bonus, Daily Training.
- Placeholder series (no days/times until Ben confirms): weekly welcome call; weekly training
  call (rotating: growth, member spotlight, office hours); weekly workshop (GoHighLevel /
  ClientPro AI build session); weekly Grok Bot for Real Estate call (`agents` tier); office hours / Q&A.

### 6.8 Grok Bot for Real Estate Training (course, `grok-bot-training`)

The paid program's core training. Outline is **[Ben decides]**; seed this placeholder so the
course page, locks and progress work end to end:

- **Welcome to Grok Bot for Real Estate:** Start here: welcome from Ben (`free_preview`) · How the
  program works: training, weekly calls, chat room, templates · Joining the chat room and
  your first weekly call
- **Module 1: [Module title]:** Welcome to Module 1 · [Lesson title] · [Lesson title] · Module 1 Quiz
- **Module 2: [Module title]:** Welcome to Module 2 · [Lesson title] · [Lesson title] · Module 2 Quiz
- **Module 3: [Module title]:** Welcome to Module 3 · [Lesson title] · [Lesson title] · Module 3 Quiz

Members without the tier see the outline with locks and the upgrade card ("This training is
part of Grok Bot for Real Estate"); the welcome lesson plays as a free preview.

---

## 7. Data model and access rules

Full DDL is Appendix A (`schema.sql`). Postgres on a **new, dedicated Supabase project**.
Every table has RLS. Content uses soft delete (`deleted_at`) or archive flags.

### 7.1 Tables by area

| Area | Tables |
|---|---|
| Identity & access | `profiles` (PK `user_id` = `auth.users.id`; includes `about` rich text, `cover_url`, `social_links`), `tiers` (with `implies`), `user_entitlements`, `member_tags`, `profile_tags`, `ghl_webhook_events`, `ghl_product_map`, `site_settings`, `levels` |
| Spaces | `space_groups`, `spaces`, `space_memberships`, `space_links`, `tags`, `space_tags` |
| Posts | `posts`, `post_tags`, `attachments` (polymorphic), `comments`, `reactions` (polymorphic) |
| Chat & DMs | `chat_messages`, `chat_reads`, `dm_threads`, `dm_participants`, `dm_messages` |
| Courses | `courses`, `course_sections`, `lessons` (with `free_preview`), `lesson_resources`, `lesson_progress`, `quizzes`, `quiz_questions`, `quiz_options`, `quiz_attempts`, `certificates` |
| Events | `event_series`, `events`, `event_tags`, `event_rsvps`, `replays` |
| Resources | `resources` |
| Member layer | `notifications`, `notification_preferences`, `bookmarks`, `follows`, `point_rules`, `points_ledger`, `reports`, `moderation_actions`, `audit_log`, `assistant_documents`, `assistant_threads`, `assistant_messages`; view `leaderboard` |

Key relations: auth.users 1–1 profiles; profiles 1–N user_entitlements; space_groups 1–N
spaces; spaces 1–N posts / chat_messages / events; a course space 1–1 courses; courses 1–N
sections 1–N lessons; lessons 0..1 quizzes; posts 1–N comments (one reply level); event_series
1–N events 1–N event_rsvps; events 0..1 replay post; points_ledger N–1 profiles
(`profiles.points_total` and `level_id` are maintained by trigger).

### 7.2 Deliberate refinements to the original data model

| Change | Why |
|---|---|
| `profiles.user_id` is the primary key (no separate `id`) | Every policy compares to `auth.uid()`; one key avoids a join in every check. |
| `profiles.about`, `cover_url`, `social_links` added | The profile About page and cover in the approved UI. |
| `tiers.implies` added | `agents` includes `member`, `vip` includes both, without granting two entitlements. |
| `lessons.free_preview` added | Free members watch the first Starter Kit lessons. |
| `posts.comments_locked`, `events.rsvp_style` added | Moderator "lock thread"; per-occurrence Accept/Decline. |
| `point_rules.once` (`none`/`per_source`/`per_user`) added | Encodes "once", "once per lesson", etc. from §8.1. |
| `site_settings` table added | Admin branding, links, file limits, flags (§10). |

### 7.3 Access functions (all `security definer`, in Appendix A)

| Function | Meaning |
|---|---|
| `my_role()`, `is_staff()`, `is_admin()` | Role checks from `profiles.role`. |
| `my_tier_keys()` | Active tier keys plus implied ones. |
| `has_access()` | Signed in, account active or muted, holds any tier (or staff). |
| `can_see_space(id)` | Listed in the sidebar (locked spaces included; secret/hidden excluded). |
| `can_read_space(id)` | May read content: visibility + tiers + secret membership + join gate. |
| `can_join_space(id)` | May click Join on a join-gated room. |
| `can_post_in_space(id)` | Readable + account `active` + posting permission. |
| `section_unlocked(id)` | Drip by days-after-join or date. |
| `event_join_url(id)` | Returns the join link only when allowed (§4.4). |
| `quiz_for_lesson(id)` / `submit_quiz(id, answers)` | Questions without answers / server-side grading. |
| `complete_lesson(id)` / `uncomplete_lesson(id)` | Progress, points, course completion, certificate. |
| `start_dm(user)` | Find or create a 1:1 thread; respects `dm_opt_in`. |
| `sidebar_unread()` | Unread counts per readable space. |
| `search_all(q)` | Full-text across posts, lessons, members the caller can read. |
| `match_assistant_documents(vec)` | Scout retrieval, tier-filtered. |
| `grant_entitlement()` / `revoke_entitlement()` | Called only by the GHL webhook (service role). |
| `award_points()` / `reverse_points()` | Called only by triggers and the functions above. |

### 7.4 RLS principles (all enforced and tested)

- Content is readable only through `can_read_space()`. Drafts are visible to their author and staff.
- Posts insert only through `can_post_in_space()`; members cannot pin or hide. Members edit
  their own content; moderators/admins edit anything.
- `quiz_options.is_correct` is column-revoked from members; grading is server-side.
- `events.join_url` and `event_series.join_url` are column-revoked; use `event_join_url()`.
  (Admin screens read events through the server with the service role.)
- `points_ledger` has no member write policy; only security-definer functions write it.
- Members cannot change their own `role`, `status`, `points_total` or `level_id` (trigger guard),
  and cannot mark their own attendance.
- Admin tables (GHL logs, product map, audit log) are admin-only. `assistant_documents` has no
  policies (service role only).
- Appendix C proves the above for guest, free, member, agents, moderator, lapsed accounts.

---

## 8. Gamification

### 8.1 Point rules (defaults in `point_rules`, admin-editable)

| Action key | Event | Points | Limit |
|---|---|---|---|
| `like_received` | Like on your post or comment | +1 | 20 points/day (posts and comments share it); none for self-likes; unliking reverses |
| `intro_post` | Publish an introduction post | +5 | Once |
| `onboarding_step` | Complete an onboarding step | +2 | Once per step |
| `lesson_completed` | Complete a lesson | +1 | Once per lesson |
| `quiz_passed` | Pass a module quiz | +5 | Once per quiz |
| `course_completed` | Complete a course | +20 | Once per course |
| `event_attended` | Host marks you attended | +3 | Once per event |
| `show_and_tell_post` | Post in Show & Tell | +3 | 1/day |
| `best_answer` | Admin marks your comment best answer | +10 | Per answer; unmarking reverses |

No points for DMs. Ledger is append-only; reversals are negative entries.

### 8.2 Levels

| Level | Name | Points |
|---|---|---|
| 1 | Rookie | 0 |
| 2 | Scout | 15 |
| 3 | Closer | 35 |
| 4 | Dealmaker | 75 |
| 5 | Rainmaker | 150 |
| 6 | Market Leader | 300 |
| 7 | Mogul | 600 |
| 8 | Tycoon | 1,200 |
| 9 | Legend | 2,500 |

Level comes from lifetime points (trigger keeps `profiles.level_id` current and sends a
`level_up` notification). See §14: level 2 and the assistant are both called "Scout".

### 8.3 Leaderboard page

Own-level card, period tabs (7 days · 30 days · All time) from the `leaderboard` view,
"How points work" modal generated from `point_rules`, ranked list.

---

## 9. Tech stack and system architecture

### 9.1 Stack

| Layer | Choice | Notes |
|---|---|---|
| Framework | Next.js (current stable, App Router) + React 19 + TypeScript strict | Server Components for reads, Server Actions for writes. No Pages Router. |
| UI | Tailwind CSS v4 + shadcn/ui + lucide-react | Tokens in §3.2. |
| Rich text | Tiptap (JSON stored in `jsonb`, plain text in `body_text`) | Posts, comments, lessons, About page, chat composer. Render with a whitelist renderer; never `dangerouslySetInnerHTML` of user HTML. |
| Data fetching (client) | TanStack Query for interactive lists; Supabase Realtime for live updates | |
| Database / Auth / Storage / Realtime / Functions | Supabase (new dedicated project) | `@supabase/ssr` for cookie sessions. |
| Hosting | Vercel (preview per branch; production at training.clientpro.ai) | |
| Video | Embeds only: unlisted YouTube, Vimeo, or Mux | Only our own recordings. |
| Email | Resend (or GHL email via API) **[Ben decides]**; auth emails via Supabase custom SMTP | Sending domain on clientpro.ai. |
| Search | Postgres full-text + `pg_trgm` | `search_all()`. |
| AI (Scout) | Supabase Edge Function (or Next route) + pgvector (1024-dim) + an LLM API **[Ben decides]** | Default suggestion: Claude API with a current model. Keys server-side only. |
| Jobs | pg_cron / Supabase scheduled functions or Vercel Cron | Occurrences, reminders, digests, reindex. |
| Tests | Vitest (unit), psql RLS test (Appendix C), Playwright (e2e) | |
| Monitoring | Vercel logs + Sentry (optional) | |

Alternative path: scaffold UI in Lovable connected to the same Supabase project, export to
GitHub, continue in Claude Code. The schema, routes and UI spec here apply either way, but
pick one before Phase 1 (§14).

### 9.2 Auth flow

1. `/login`: email magic link (primary), Google (optional), password optional (off).
2. First sign-in → trigger creates `profiles` with level 1.
3. Middleware refreshes the Supabase session cookie on every request.
4. `(member)` layout calls `has_access()`; no tier → `/no-access` ("No active membership found",
   support link, GHL offer link).
5. `onboarded_at` null → `/welcome` (profile setup) once, skippable.
6. Optional: GHL sends a welcome email after purchase with a link to training.clientpro.ai/login.

### 9.3 GoHighLevel integration (membership and payments)

- GHL stays the checkout. GHL workflows POST to `/api/webhooks/ghl` (Next.js route handler,
  Node runtime).
- Security: verify the shared-secret header (`X-GHL-Signature` HMAC or a static secret
  header, whichever GHL workflow supports) with constant-time compare; reject anything
  unsigned with 401. Store every payload in `ghl_webhook_events` first.
- Idempotency: `event_id` from GHL, else a hash of email + product/tag + event type +
  timestamp. A duplicate returns 200 without re-processing.
- Handling (service role):
  - Purchase / order completed / subscription activated / tag added → find or create the auth
    user by email (`auth.admin.createUser` with `email_confirm: true`) → for each matching
    `ghl_product_map` row call `grant_entitlement(user, tier, 'ghl', ref)` → optionally send a
    magic-link invite.
  - Cancelled / refunded / chargeback / tag removed → `revoke_entitlement(user, tier)`. If no
    active tiers remain the account stays but content locks.
- Admin `/admin/integrations/ghl`: product/tag → tier map, webhook log with status and
  error, "Re-process" button.
- v3: nightly reconciliation pulling contacts/tags from the GHL API.
- Never store card data.

### 9.4 Realtime

Channels: `chat:{space_id}` (Postgres changes on `chat_messages`), `dm:{thread_id}`,
`notifications:{user_id}`, presence channel per chat room for Online/Offline. RLS applies to
Realtime, so members only receive rows they can read. Typing indicators v3.

### 9.5 Files and video

Buckets: `avatars` (public), `covers` (public), `post-media`, `chat-files`, `lesson-files`,
`replay-files` (private; signed URLs, 1 hour). Storage policies mirror table access: a member
may read an object only if they can read its owner row. Limits from `site_settings`
(images 10 MB, files 50 MB). Uploads go through a server action that checks size and MIME type.

### 9.6 Notifications and email

- In-app rows are created by triggers (comments, replies, likes, DMs, level-ups) and by server
  actions (mentions, announcements, moderation, event reminders).
- Email: instant for mentions, replies, DMs (if enabled), event reminders 24h and 1h before for
  RSVP'd members; daily digest option. Every email links to the item and to preferences, with
  one-click unsubscribe.
- An `email-dispatch` job reads unsent notifications against `notification_preferences`.

### 9.7 Scout (AI assistant)

- `scout-index` job: chunk published lessons, resource-space posts, replay summaries and
  transcripts, and guides (~800 tokens, 100 overlap) → embed → upsert `assistant_documents`
  with `space_id` and `required_tiers`. Re-index on publish/update via database webhook.
- `scout-chat`: verify the member's session → embed question → `match_assistant_documents()`
  (runs as the member, so tier filtering is automatic) → LLM with a system prompt: answer only
  from the provided excerpts, cite links, say when unsure, no legal/tax/investment advice →
  stream answer + citations → store in `assistant_threads/messages`.
- Rate limit per member (for example 30 questions/hour). Usage visible in `/admin/assistant`.

### 9.8 Environments and config

local (Supabase CLI) · preview (Vercel + a Supabase branch or staging project) · production.
Env vars (commit `.env.example` only): `NEXT_PUBLIC_SUPABASE_URL`,
`NEXT_PUBLIC_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` (server only), `GHL_WEBHOOK_SECRET`,
`RESEND_API_KEY`, `LLM_API_KEY`, `EMBEDDINGS_API_KEY`, `NEXT_PUBLIC_SITE_URL`.

---

## 10. Admin and moderation tools

| Route | Tools |
|---|---|
| `/admin` | Dashboard: member counts by tier, recent sign-ups, webhook failures, open reports. |
| `/admin/spaces` | Create/edit/reorder groups and spaces (drag); type, layout, visibility, required tiers, join gate, posting permission, comments/likes toggles, cover, tags, pinned link chips, icon; hide/archive (never hard-delete). |
| `/admin/courses`, `/admin/courses/[id]` | Section and lesson editor with drag reorder, video URL, downloads, free-preview flag, quiz builder (questions, options, correct answers, pass %), drip, publish/unpublish, member progress, export CSV. |
| `/admin/events`, `/admin/events/[id]` | Series with recurrence, edit one occurrence or the series, cancel occurrence, RSVPs, export attendees, mark attendance, attach replay. |
| `/admin/replays` | Create replay from an occurrence: embed, transcript and chat-log upload, summary, shared links, series tag. |
| `/admin/members`, `/admin/members/[id]` | Search, invite manually, grant/revoke tiers, roles, tags, mute/suspend/reactivate, adjust points with reason (writes a ledger entry via a server action using the service role), activity. |
| `/admin/moderation` | Reports queue with filters; actions hide, restore, warn, lock, mute in space, suspend; moderation log; strike count. |
| `/admin/gamification` | Point rules, caps, once-scope, level names and thresholds; recompute totals. |
| `/admin/integrations/ghl` | Product/tag → tier map, webhook log, re-process. |
| `/admin/assistant` | Scout sources, reindex, usage. |
| `/admin/settings` | Branding (logo, brand and chrome colours with live preview), sidebar links, email sender, file limits, feature flags, tier upgrade URLs and perk lists. |

Every admin and moderation action writes `audit_log` / `moderation_actions`. Content is soft-
deleted or archived; permanent deletion is admin-only, confirmed and logged.

---

## 11. Build phases, acceptance criteria and tests

Each phase ends with: `npm run lint && npm run typecheck && npm test` green, Appendix C
printing `ALL CHECKS PASSED`, Playwright e2e for the phase green, a Vercel preview with seed
data, and a short phase report (what's done, what's placeholder, any **[Ben decides]** items).

### Phase 0: Setup (half a day)

New private repo (for example `BenLovro/client-pro-ai-community`); Next.js + TS + Tailwind v4 +
shadcn; Supabase CLI linked to a **new** project; migrations from Appendix A, seed from
Appendix B; generated types; env vars; Vercel project; CI running lint, typecheck, unit, RLS
and e2e. Acceptance: empty app deploys; `supabase db reset` loads schema + seed; RLS test passes in CI.

### Phase 1: MVP (community core + classroom + events)

Scope: auth (magic link) + `/welcome` profile setup + profiles with About; AppShell (top nav,
sidebar with groups/locks/unread, mobile drawer) to §3; post spaces in all four layouts with
pins, tags/filters, sort, comments + replies, likes, bookmarks, admin-only posting; feed with
right rail; courses (overview, lesson, complete, progress, quizzes via `submit_quiz`), locked
course view with UpgradePanel; events (space list, detail, RSVP, occurrence generation 90 days
ahead, `/events` month calendar, timezone display, `event_join_url`); replays (card grid,
detail with embed, transcript download, summary, links); admin basics (spaces, courses,
events, replays, members); GHL webhook grant/revoke; seed content from §6.

Acceptance:
1. A seeded member signs in by magic link and sees the sidebar exactly as §2.2 (hidden excluded).
2. A member without the Grok Bot for Real Estate tier (`agents`) sees the GROK BOT FOR REAL ESTATE
   spaces, including its training course, locked and cannot read their
   content through the UI or the API.
3. Members post in member-posting spaces, comment, reply, like and bookmark; they cannot post
   in admin-only spaces.
4. Completing lessons updates "Completed X of Y" and the progress bar; a quiz cannot be
   submitted until all questions are answered; passing marks it complete.
5. RSVP toggles Going and updates the attendee count; recurring series show 90 days of
   occurrences; times show in the member's timezone with a zone label; `rsvp_only` join links
   appear only to RSVP'd members from 15 minutes before start.
6. A replay page plays an embedded video and offers transcript download and summary.
7. A signed GHL purchase webhook grants the mapped tier; a cancel revokes it; duplicates do
   not double-grant; unsigned calls get 401.
8. RLS tests (Appendix C) pass.
9. Screens match §3 and the mockup at 1440, 1024, 768 and 390 widths (Playwright screenshots
   attached to the phase report); no hydration warnings; axe check has no serious issues.
10. Deployed to a Vercel preview with seed data.

### Phase 2: Real-time community + member layer

Scope: chat spaces (realtime, threads, reactions, attachments, mentions, pinned chips,
presence, join gates; Agents chatroom live); notifications (panel, page, preferences) and
email notifications/reminders; DMs; directory and profile pages; leaderboard, points, levels;
search palette; bookmarks page; Show & Tell; Report Issues status workflow; moderation queue
and reports; certificates PDF; drip; onboarding auto-complete hooks.

Acceptance:
1. Chat messages appear for other members within about 1 second without refresh; threads,
   reactions and attachments work.
2. @mention creates a notification; unread counts show in the sidebar.
3. Members DM each other unless the recipient turned DMs off.
4. Points follow §8.1 with caps; levels change at thresholds; leaderboard tabs rank correctly.
5. Directory filters (search, online, recently joined, location, tag) work with pagination.
6. Search returns only content the member can access.
7. Moderators review reports and hide content; actions are logged.
8. Event reminder emails go to RSVP'd members 24h and 1h before (if enabled).

### Phase 3: Scout + growth + polish

Scope: Scout with tier-aware retrieval and citations (optional @Scout in chat); directory map
view; dark mode (§3.2 `.dark`); keyboard shortcuts; affiliate space group (if launched); GHL
reconciliation; analytics dashboard; content scheduling; emoji reactions on posts; weekly
Grok Bot Updates drafted by Scout for admin approval; CSV member import with tier mapping.

Acceptance:
1. Scout answers navigation and how-to questions with links and never cites content outside
   the member's tiers (tested with a free and an agents account).
2. Analytics show weekly active members, course completion and event attendance.
3. CSV import creates members and entitlements without duplicates.
4. Production launch on training.clientpro.ai with monitoring.

### Test plan

| Layer | What |
|---|---|
| Database | Appendix C on every CI run; extend it whenever a policy or function changes. |
| Unit (Vitest) | RRULE expansion + timezone display, GHL payload parsing + signature check, points display, Tiptap renderer whitelist. |
| E2E (Playwright, `--trace off`) | Sign in (magic link via Supabase local inbox), onboarding, post + comment + like, locked space upgrade card, course → quiz → complete, RSVP → join link timing, chat between two browsers, DM, admin creates a space. |
| Visual | Screenshots of §5.1 screens at 4 widths compared with the previous run. |

---

## 12. Repo structure

```
client-pro-ai-community/
├─ CLAUDE.md                     # §13
├─ README.md
├─ docs/
│  ├─ spec.md                    # this file
│  └─ ui-mockup/*.png
├─ supabase/
│  ├─ config.toml
│  ├─ migrations/0001_core.sql   # Appendix A
│  ├─ seed.sql                   # Appendix B
│  └─ functions/ (scout-index, scout-chat, event-occurrences, email-dispatch)
├─ src/
│  ├─ app/
│  │  ├─ (public)/login, auth/callback, no-access
│  │  ├─ (member)/feed, welcome, c/[spaceSlug]/…, courses, events, leaderboard, members,
│  │  │           messages, notifications, bookmarks, settings/…
│  │  ├─ (admin)/admin/…
│  │  ├─ api/webhooks/ghl/route.ts
│  │  ├─ layout.tsx, globals.css
│  ├─ components/
│  │  ├─ shell/ posts/ comments/ chat/ courses/ events/ members/ notifications/ scout/ admin/
│  │  └─ ui/                     # shadcn
│  ├─ lib/
│  │  ├─ supabase/ (browser, server, admin)
│  │  ├─ access/ (wrappers for can_read_space etc.; never re-implement the rules in TS)
│  │  ├─ events/ (rrule, timezone)  ├─ points/  ├─ search/  ├─ email/  └─ tiptap/
│  ├─ server/ (queries, server actions)
│  └─ types/database.ts          # generated
├─ tests/ (unit/, rls/rls-test.sql, e2e/)
└─ scripts/ (seed-content.ts, import-members.ts)
```

---

## 13. CLAUDE.md build brief

Paste this into the repo's `CLAUDE.md`:

```markdown
# Client Pro AI Community

Client Pro AI: freestanding members-only community + classroom + events app (Grok Bot
training for real estate). Production: training.clientpro.ai. Payments and funnels stay in GoHighLevel.

## Source of truth
- docs/spec.md (the architecture file). Follow its spaces (§2.2), UI (§3), routes (§5),
  data model and access rules (§7, migrations), and phases (§11).
- Build phase by phase. Do not start a phase until the previous one's acceptance criteria pass.

## Stack
- Next.js App Router + React 19 + TypeScript strict; Tailwind v4 + shadcn/ui + lucide-react; Tiptap.
- Supabase (dedicated project): Postgres, Auth (magic link), Storage, Realtime, Edge Functions.
- Vercel hosting. Video by embed only.

## Rules
- Never point at any other production database.
- RLS on every table. Access goes through can_read_space()/can_post_in_space()/has_access();
  never re-implement access rules in TypeScript, and never use the service role to read
  member-facing data.
- The service role, GHL secret and LLM keys never reach the client.
- After any migration change, run tests/rls/rls-test.sql; it must print ALL CHECKS PASSED.
- Soft-delete or archive; no hard deletes in app code.
- Store times in UTC; display in the member's timezone with a zone label.
- UI: follow spec §3 exactly (tokens, components, states). No gradients, no emoji as UI
  icons (lucide only), no third-party community branding. Every list has loading, empty and
  error states. Mobile at 390px must work.
- SSR: no window/document/localStorage during render; relative times use
  suppressHydrationWarning.
- Seed content is placeholder text written for Client Pro AI. Never copy text,
  videos or files from any third-party community.
- Operating-framework language uses REI BOSS terms (Opening, Quarterly Goals, Scoreboard,
  Weekly Momentum Meeting).
- Secrets in environment variables; commit .env.example only.

## Commands
- npm run dev
- npm run lint && npm run typecheck && npm test
- supabase db reset            # migrations + seed
- psql "$DB_URL" -f tests/rls/rls-test.sql
- npx playwright test --trace off

## Definition of done for a phase
- All acceptance criteria in docs/spec.md §11 pass, RLS test passes, e2e passes,
  preview deployment works with seed data, phase report written.
```

---

## 14. Open decisions for Ben

| # | Decision | Default until decided |
|---|---|---|
| 1 | Tier names and which GHL products/tags map to `member`, `agents`, `free`, `vip` | Names as in §1.3; map filled in admin |
| 2 | Upgrade URLs and perk lists for each tier's upgrade card | `[UPGRADE URL]`, perks from §1.3 |
| 3 | Live call schedule: days, times, hosts, series names | No series created |
| 4 | Branding: logo, brand colour, chrome colour | Name "Client Pro AI"; mockup colours (#1F8BE0 / #191B3A); text logo |
| 5 | **Naming clash:** the assistant and level 2 are both "Scout" | Keep the assistant "Scout"; rename level 2 (for example "Prospect") |
| 6 | Video host for our recordings (unlisted YouTube, Vimeo, Mux) | Accept all three as embeds |
| 7 | Email sender (Resend or GHL email) and sending domain | Resend on clientpro.ai |
| 8 | LLM provider for Scout | Claude API, current model |
| 9 | Next.js direct in Claude Code (this spec) or Lovable scaffold first | Next.js direct |
| 10 | Affiliate program later (decides the v3 Affiliate group) | Not built |
| 11 | Grok Bot for Real Estate training outline (§6.8) | Placeholder outline. **Decided:** the training is sold separately (own GHL product/tag → `agents` tier); core `member` access does not include it. |

---

## Appendix A: schema.sql

Copy to `supabase/migrations/0001_core.sql`. Identical to `schema.sql` in this folder.

```sql
-- =============================================================================
-- Client Pro AI Community: Supabase schema (Postgres 15+)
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
  site_name  text not null default 'Client Pro AI',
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
```

## Appendix B: seed.sql

Copy to `supabase/seed.sql`. Structure and rules only; placeholder content comes from `scripts/seed-content.ts` (§6).

```sql
-- =============================================================================
-- Seed: structure and rules (ARCHITECTURE.md §2.2, §5). Idempotent.
-- Placeholder course/lesson/post content from §6 is added by scripts/seed-content.ts.
-- =============================================================================

insert into site_settings (id) values (1) on conflict do nothing;

insert into tiers (key, name, rank, implies, badge_label) values
  ('free',   'Free',          0, '{}',               null),
  ('member', 'Member',        1, '{}',               'Member'),
  ('agents', 'Grok Bot for Real Estate', 2, '{member}', 'Grok Bot'),
  ('vip',    'VIP',           3, '{member,agents}',  'VIP')
on conflict (key) do update set name = excluded.name, rank = excluded.rank, implies = excluded.implies, badge_label = excluded.badge_label;

insert into levels (level_no, name, min_points) values
  (1,'Rookie',0),(2,'Scout',15),(3,'Closer',35),(4,'Dealmaker',75),(5,'Rainmaker',150),
  (6,'Market Leader',300),(7,'Mogul',600),(8,'Tycoon',1200),(9,'Legend',2500)
on conflict (level_no) do update set name = excluded.name, min_points = excluded.min_points;

insert into point_rules (action_key, points, daily_cap, once) values
  ('like_received',      1, 20,   'per_source'),  -- post or comment likes share the cap
  ('intro_post',         5, null, 'per_user'),
  ('onboarding_step',    2, null, 'per_source'),
  ('lesson_completed',   1, null, 'per_source'),
  ('quiz_passed',        5, null, 'per_source'),
  ('course_completed',  20, null, 'per_source'),
  ('event_attended',     3, null, 'per_source'),
  ('show_and_tell_post', 3, 3,    'none'),         -- max 1 per day
  ('best_answer',       10, null, 'per_source')
on conflict (action_key) do update set points = excluded.points, daily_cap = excluded.daily_cap, once = excluded.once;

insert into space_groups (name, slug, position, visibility) values
  ('WELCOME','welcome',1,'members'), ('CLASSROOM','classroom',2,'members'),
  ('COMMUNITY','community',3,'members'), ('EVENTS','events',4,'members'),
  ('RESOURCES','resources',5,'members'), ('GROK BOT FOR REAL ESTATE','grok-bot-for-real-estate',6,'members'),
  ('SUPPORT','support',7,'members')
on conflict (slug) do nothing;

with g as (select slug, id from space_groups)
insert into spaces (group_id, name, slug, emoji, type, layout, visibility, required_tiers, posting_permission,
                    comments_enabled, likes_enabled, join_gated, is_hidden, position)
select g.id, s.name, s.slug, s.emoji, s.type::space_type, s.layout::space_layout, s.vis::space_visibility, s.tiers,
       s.posting::posting_permission, s.comments, s.likes, s.gated, s.hidden, s.pos
from (values
  ('welcome','Start Here','start-here','📍','post','single','members','{}'::text[],'admins_only',false,true,false,false,1),
  ('welcome','Introduce Yourself','introduce-yourself','👋','post','list','members','{}','everyone',true,true,false,false,2),
  ('welcome','Onboarding Checklist','onboarding-checklist','☑️','course',null,'tier','{member}','admins_only',false,false,false,false,3),
  ('classroom','AI Starter Kit','ai-starter-kit','🧭','course',null,'tier','{member}','admins_only',true,true,false,false,1),
  ('classroom','Client Pro Modules','client-pro-modules','🎓','course',null,'tier','{member}','admins_only',true,true,false,false,2),
  ('classroom','Quick Wins','quick-wins','⚡','post','cards','tier','{member}','admins_only',true,true,false,false,3),
  ('classroom','Client Pro Modules: Archive','client-pro-archive','🗄️','course',null,'tier','{member}','admins_only',true,true,false,true,4),
  ('community','Announcements','announcements','📣','post','feed','tier','{member}','admins_only',true,true,false,false,1),
  ('community','Member Discussions','discussions','💬','post','feed','tier','{member}','everyone',true,true,false,false,2),
  ('community','Monthly Member Brief','monthly-brief','📰','post','feed','tier','{member}','admins_only',false,true,false,false,3),
  ('community','Show & Tell','show-and-tell','🎩','post','feed','tier','{member}','everyone',true,true,false,false,4),
  ('events','Call Schedule','call-schedule','🗓️','events',null,'tier','{member}','admins_only',true,true,false,false,1),
  ('events','Call Replays','call-replays','🎥','post','cards','tier','{member}','admins_only',true,true,false,false,2),
  ('events','Live Events','live-events','🎟️','events',null,'tier','{member}','admins_only',true,true,false,false,3),
  ('events','Event Replays','event-replays','📼','post','cards','tier','{member}','admins_only',true,true,false,false,4),
  ('resources','Templates','templates','🧩','post','cards','tier','{member}','admins_only',true,true,false,false,1),
  ('resources','Guides & Resources','guides-and-resources','📚','post','list','tier','{member}','admins_only',true,true,false,false,2),
  ('resources','Prompts','prompts','💡','post','list','tier','{member}','everyone',true,true,false,false,3),
  ('resources','Tool Directory','tool-directory','🧰','post','cards','tier','{member}','admins_only',true,true,false,false,4),
  ('resources','Quick Start Guide','quick-start-guide','🚀','course',null,'members','{}','admins_only',true,true,false,false,5),
  ('grok-bot-for-real-estate','Grok Bot for Real Estate Training','grok-bot-training','📘','course',null,'tier','{agents}','admins_only',true,true,false,false,0),
  ('grok-bot-for-real-estate','Agents Announcements','agents-announcements','📣','post','feed','tier','{agents}','admins_only',true,true,false,false,1),
  ('grok-bot-for-real-estate','Grok Bot for Real Estate Agents Chatroom','agents-chatroom','🤖','chat',null,'tier','{agents}','everyone',true,true,true,false,2),
  ('grok-bot-for-real-estate','Agents Calendar','agents-calendar','🗓️','events',null,'tier','{agents}','admins_only',true,true,false,false,3),
  ('grok-bot-for-real-estate','Agents Replays','agents-replays','🎥','post','list','tier','{agents}','admins_only',true,true,false,false,4),
  ('grok-bot-for-real-estate','Agents Guides','agents-guides','📚','post','list','tier','{agents}','everyone',true,true,false,false,5),
  ('grok-bot-for-real-estate','Agents Templates','agents-templates','🧩','post','cards','tier','{agents}','admins_only',true,true,false,false,6),
  ('grok-bot-for-real-estate','Templates Staging','agents-templates-staging','🛠️','post','list','secret','{}','moderators_and_up',true,true,false,false,7),
  ('grok-bot-for-real-estate','Grok Bot Updates','grok-bot-updates','📣','post','feed','tier','{agents}','admins_only',true,true,false,false,8),
  ('grok-bot-for-real-estate','Share Templates & Tips','agents-share','💬','chat',null,'tier','{agents}','everyone',true,true,false,false,9),
  ('support','Report Issues & Bugs','report-issues','🐛','post','list','tier','{member}','everyone',true,true,false,false,1),
  ('support','Need Help?','need-help','🛟','post','single','members','{}','admins_only',false,true,false,false,2)
) as s(grp, name, slug, emoji, type, layout, vis, tiers, posting, comments, likes, gated, hidden, pos)
join g on g.slug = s.grp
on conflict (slug) do nothing;

insert into space_links (space_id, label, url, position) values
  (null, 'ClientPro AI', 'https://clientpro.ai', 1),
  (null, 'REI BOSS', 'https://reiboss.io', 2);
```

## Appendix C: rls-test.sql

Copy to `tests/rls/rls-test.sql`. Run after `supabase db reset`; must print `ALL CHECKS PASSED`.

```sql
-- =============================================================================
-- RLS + rules test. Run on a LOCAL or branch database after schema.sql + seed.sql:
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f rls-test.sql
-- Everything runs in one transaction and rolls back. Prints "ALL CHECKS PASSED".
-- =============================================================================
begin;

create function pg_temp.expect(label text, got bigint, want bigint) returns void language plpgsql as $$
begin if got is distinct from want then raise exception 'FAIL: % (got %, want %)', label, got, want; end if; end $$;
create function pg_temp.as_user(u text) returns void language plpgsql as $$
begin
  if u is null then perform set_config('role','anon',true); perform set_config('request.jwt.claims','',true);
  else perform set_config('role','authenticated',true); perform set_config('request.jwt.claims', json_build_object('sub',u)::text, true); end if;
end $$;
create function pg_temp.denied(sql text) returns boolean language plpgsql as $$
begin execute sql; return false;
exception when insufficient_privilege or check_violation or raise_exception then return true;
end $$;

-- ---------- fixtures (as table owner) ----------------------------------------
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000f1','free@test.local'),
  ('00000000-0000-0000-0000-0000000000a2','member@test.local'),
  ('00000000-0000-0000-0000-0000000000b3','agent@test.local'),
  ('00000000-0000-0000-0000-0000000000c4','mod@test.local'),
  ('00000000-0000-0000-0000-0000000000d5','admin@test.local'),
  ('00000000-0000-0000-0000-0000000000e6','lapsed@test.local');
update profiles set role = 'moderator' where user_id = '00000000-0000-0000-0000-0000000000c4';
update profiles set role = 'admin'     where user_id = '00000000-0000-0000-0000-0000000000d5';
select grant_entitlement('00000000-0000-0000-0000-0000000000f1','free','manual',null);
select grant_entitlement('00000000-0000-0000-0000-0000000000a2','member','ghl','order-1');
select grant_entitlement('00000000-0000-0000-0000-0000000000b3','agents','ghl','order-2');
select grant_entitlement('00000000-0000-0000-0000-0000000000e6','member','ghl','order-3');
select revoke_entitlement('00000000-0000-0000-0000-0000000000e6','member');

insert into posts (id, space_id, author_id, title, body_text) values
  ('10000000-0000-0000-0000-000000000001', (select id from spaces where slug='start-here'),  '00000000-0000-0000-0000-0000000000d5','Welcome','w'),
  ('10000000-0000-0000-0000-000000000002', (select id from spaces where slug='discussions'), '00000000-0000-0000-0000-0000000000d5','Discussion','d'),
  ('10000000-0000-0000-0000-000000000003', (select id from spaces where slug='agents-announcements'), '00000000-0000-0000-0000-0000000000d5','Agents only','a'),
  ('10000000-0000-0000-0000-000000000004', (select id from spaces where slug='agents-templates-staging'), '00000000-0000-0000-0000-0000000000d5','Draft pack','s');
insert into chat_messages (space_id, author_id, body_text) values
  ((select id from spaces where slug='agents-chatroom'), '00000000-0000-0000-0000-0000000000d5', 'hello agents');

insert into courses (id, space_id, title, published) values
  ('20000000-0000-0000-0000-000000000001', (select id from spaces where slug='ai-starter-kit'), 'AI Starter Kit', true);
insert into course_sections (id, course_id, title) values ('21000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','Welcome');
insert into lessons (id, section_id, course_id, title, slug, kind, published, free_preview) values
  ('22000000-0000-0000-0000-000000000001','21000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','Welcome','welcome','lesson',true,true),
  ('22000000-0000-0000-0000-000000000002','21000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','Lesson 1','lesson-1','lesson',true,false),
  ('22000000-0000-0000-0000-000000000003','21000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','Quiz','quiz','quiz',true,false);
insert into quizzes (id, lesson_id, pass_percent) values ('23000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000003',80);
insert into quiz_questions (id, quiz_id, prompt) values ('24000000-0000-0000-0000-000000000001','23000000-0000-0000-0000-000000000001','Pick A');
insert into quiz_options (id, question_id, label, is_correct) values
  ('25000000-0000-0000-0000-00000000000a','24000000-0000-0000-0000-000000000001','A',true),
  ('25000000-0000-0000-0000-00000000000b','24000000-0000-0000-0000-000000000001','B',false);

insert into events (id, space_id, title, starts_at, ends_at, join_url, join_url_visibility) values
  ('30000000-0000-0000-0000-000000000001', (select id from spaces where slug='call-schedule'), 'Weekly call',
   now() + interval '2 days', now() + interval '2 days 1 hour', 'https://meet.example/secret', 'rsvp_only');

-- ---------- guest -------------------------------------------------------------
select pg_temp.as_user(null);
select pg_temp.expect('guest spaces', (select count(*) from spaces), 0);
select pg_temp.expect('guest posts',  (select count(*) from posts), 0);

-- ---------- lapsed (revoked) member: account kept, content locked -------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e6');
select pg_temp.expect('lapsed has_access', (select has_access()::int), 0);
select pg_temp.expect('lapsed posts', (select count(*) from posts), 0);

-- ---------- free --------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select pg_temp.expect('free sees listed spaces (not hidden/secret)', (select count(*) from spaces), 30);
select pg_temp.expect('free reads only members-visibility posts', (select count(*) from posts), 1);
select pg_temp.expect('free sees starter kit preview lesson only', (select count(*) from lessons), 1);
select pg_temp.expect('free cannot post in discussions', pg_temp.denied($$insert into posts (space_id, author_id, title)
  values ((select id from spaces where slug='discussions'), '00000000-0000-0000-0000-0000000000f1', 'x')$$)::int, 1);
select pg_temp.expect('free can post an intro', pg_temp.denied($$insert into posts (space_id, author_id, title)
  values ((select id from spaces where slug='introduce-yourself'), '00000000-0000-0000-0000-0000000000f1', 'Hi')$$)::int, 0);

-- ---------- member ------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
select pg_temp.expect('member posts (start, discussion, free intro)', (select count(*) from posts), 3);
select pg_temp.expect('member cannot read agents chat', (select count(*) from chat_messages), 0);
select pg_temp.expect('member cannot join agents chat', pg_temp.denied($$insert into space_memberships (space_id, user_id)
  values ((select id from spaces where slug='agents-chatroom'), '00000000-0000-0000-0000-0000000000a2')$$)::int, 1);
select pg_temp.expect('member cannot post announcements', pg_temp.denied($$insert into posts (space_id, author_id, title)
  values ((select id from spaces where slug='announcements'), '00000000-0000-0000-0000-0000000000a2', 'x')$$)::int, 1);
select pg_temp.expect('member can post discussion', pg_temp.denied($$insert into posts (id, space_id, author_id, title)
  values ('10000000-0000-0000-0000-0000000000aa', (select id from spaces where slug='discussions'), '00000000-0000-0000-0000-0000000000a2', 'Mine')$$)::int, 0);
select pg_temp.expect('member sees all 3 lessons', (select count(*) from lessons), 3);
select pg_temp.expect('member cannot read quiz answers', pg_temp.denied($$select is_correct from quiz_options$$)::int, 1);
select pg_temp.expect('quiz_for_lesson returns options', (select count(*) from quiz_for_lesson('22000000-0000-0000-0000-000000000003')), 2);
select pg_temp.expect('member cannot write points', pg_temp.denied($$insert into points_ledger (user_id, action_key, points)
  values ('00000000-0000-0000-0000-0000000000a2','hack',1000)$$)::int, 1);
select pg_temp.expect('member cannot make self admin', pg_temp.denied($$update profiles set role='admin'
  where user_id='00000000-0000-0000-0000-0000000000a2'$$)::int, 1);
select pg_temp.expect('member cannot read join_url column', pg_temp.denied($$select join_url from events$$)::int, 1);
select pg_temp.expect('join link hidden before RSVP', (select count(event_join_url('30000000-0000-0000-0000-000000000001'))), 0);
insert into event_rsvps (event_id, user_id, status) values ('30000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-0000000000a2','going');
select pg_temp.expect('join link still hidden until 15 min before', (select count(event_join_url('30000000-0000-0000-0000-000000000001'))), 0);
select pg_temp.expect('member cannot mark own attendance', pg_temp.denied($$update event_rsvps set attended = true
  where user_id='00000000-0000-0000-0000-0000000000a2'$$)::int, 1);
-- quiz: unanswered rejected, wrong fails, right passes and completes the lesson
select pg_temp.expect('quiz requires all answers', pg_temp.denied($$select submit_quiz('23000000-0000-0000-0000-000000000001','{}'::jsonb)$$)::int, 1);
select pg_temp.expect('wrong answer fails', (select (submit_quiz('23000000-0000-0000-0000-000000000001',
  '{"24000000-0000-0000-0000-000000000001":["25000000-0000-0000-0000-00000000000b"]}')->>'passed')::boolean::int), 0);
select pg_temp.expect('right answer passes', (select (submit_quiz('23000000-0000-0000-0000-000000000001',
  '{"24000000-0000-0000-0000-000000000001":["25000000-0000-0000-0000-00000000000a"]}')->>'passed')::boolean::int), 1);
select pg_temp.expect('quiz lesson completed', (select count(*) from lesson_progress where status='completed'), 1);
select pg_temp.expect('cannot complete quiz lesson directly', pg_temp.denied($$select complete_lesson('22000000-0000-0000-0000-000000000003')$$)::int, 1);
select complete_lesson('22000000-0000-0000-0000-000000000001');
select complete_lesson('22000000-0000-0000-0000-000000000002');
-- quiz 5 + lessons 1+1+1 + course 20 = 28
select pg_temp.expect('member points after course', (select points_total from profiles where user_id='00000000-0000-0000-0000-0000000000a2'), 28);
select complete_lesson('22000000-0000-0000-0000-000000000002');
select pg_temp.expect('no double points', (select points_total from profiles where user_id='00000000-0000-0000-0000-0000000000a2'), 28);
select pg_temp.expect('level is Scout (15+)', (select level_no from levels l join profiles p on p.level_id = l.id
  where p.user_id='00000000-0000-0000-0000-0000000000a2'), 2);
-- likes: self-like gives nothing; free member's like gives +1; unlike reverses
insert into reactions (user_id, target_type, target_id) values ('00000000-0000-0000-0000-0000000000a2','post','10000000-0000-0000-0000-0000000000aa');
select pg_temp.expect('self-like no points', (select points_total from profiles where user_id='00000000-0000-0000-0000-0000000000a2'), 28);

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select pg_temp.expect('free cannot see member post to like it', pg_temp.denied($$insert into reactions (user_id, target_type, target_id)
  values ('00000000-0000-0000-0000-0000000000f1','post','10000000-0000-0000-0000-0000000000aa')$$)::int, 1);

-- ---------- agents ------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000b3');
select pg_temp.expect('agents read agents posts too', (select count(*) from posts), 5);
insert into reactions (user_id, target_type, target_id) values ('00000000-0000-0000-0000-0000000000b3','post','10000000-0000-0000-0000-0000000000aa');
select pg_temp.expect('like gives +1', (select points_total from profiles where user_id='00000000-0000-0000-0000-0000000000a2'), 29);
delete from reactions where user_id='00000000-0000-0000-0000-0000000000b3';
select pg_temp.expect('unlike reverses', (select points_total from profiles where user_id='00000000-0000-0000-0000-0000000000a2'), 28);
select pg_temp.expect('join-gated chat hidden before join', (select count(*) from chat_messages), 0);
insert into space_memberships (space_id, user_id) values ((select id from spaces where slug='agents-chatroom'), '00000000-0000-0000-0000-0000000000b3');
select pg_temp.expect('chat visible after join', (select count(*) from chat_messages), 1);
select pg_temp.expect('agents do not see staging', (select count(*) from spaces where slug='agents-templates-staging'), 0);

-- ---------- moderator ---------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000c4');
select pg_temp.expect('moderator sees staging', (select count(*) from spaces where slug='agents-templates-staging'), 1);
select pg_temp.expect('moderator cannot edit tiers', pg_temp.denied($$update tiers set name='x' where key='member'$$)::int, 0);
select pg_temp.expect('tiers unchanged (RLS filtered the update)', (select count(*) from tiers where name='x'), 0);

select 'ALL CHECKS PASSED';
rollback;
```
