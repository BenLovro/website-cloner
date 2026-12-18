# Client Pro AI Community: build package

Client Pro AI is the community. Grok Bot for Real Estate is a paid training program inside it.

| File | What it is |
|---|---|
| `ARCHITECTURE.md` | **The file to give Claude Code.** Complete spec: product, spaces, UI design system, screens, content, data model, access rules, stack, admin, phases, CLAUDE.md brief, open decisions, plus the SQL below as appendices. |
| `schema.sql` | Supabase schema with row-level security (Appendix A). Load-tested on Postgres 16. |
| `seed.sql` | Tiers, levels, point rules, every space group and space (Appendix B). |
| `rls-test.sql` | Automated access and rules test (Appendix C). Prints `ALL CHECKS PASSED`. |
| `ui-mockup/` | Approved UI mockup screenshots (look and feel). |

Source: Ben's architecture spec (Google Doc, Dec 18 2026), merged with the approved UI mockup.
