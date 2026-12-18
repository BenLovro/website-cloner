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
