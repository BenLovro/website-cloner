# Community Platform — build package

A complete, freestanding Circle-style community app spec, ready for Claude Code.

| File | What it is |
|---|---|
| `BUILD_SCRIPT.md` | **Start here.** Phase-by-phase instructions + checks for whoever runs the build in Claude Code. Includes the kickoff prompt to paste. |
| `ARCHITECTURE.md` | Stack, screen anatomy, design tokens, access levels, data model, routes, server side. |
| `schema.sql` | Full Supabase/Postgres schema with row-level security. Load-tested on Postgres 16. |
| `rls-test.sql` | Automated check that public / free-member / paid-tier / admin access is enforced by the database. Must print `RLS OK`. |
| `mockup/` | Approved UI mockup screenshots: home feed, locked PRO course with upgrade panel, member profile About tab. Build to these. |
| `reference-feed.webp` | Layout reference (Feed page). Layout only — don't copy its branding or content. |
