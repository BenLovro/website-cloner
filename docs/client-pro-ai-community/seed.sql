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
