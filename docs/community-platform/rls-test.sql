-- RLS smoke test: free vs member-only vs paid (PRO) areas.
-- Run against a LOCAL / branch database only (it inserts and then rolls back):
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f rls-test.sql
-- Every check raises an exception on failure; success prints "RLS OK".
begin;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1','admin@test.local'),
  ('00000000-0000-0000-0000-0000000000b2','free@test.local'),
  ('00000000-0000-0000-0000-0000000000c3','pro@test.local');

insert into communities (id, slug, name, is_public, created_by) values
  ('10000000-0000-0000-0000-000000000001','test-community','Test Community', true,
   '00000000-0000-0000-0000-0000000000a1');
insert into community_members (community_id, user_id, role) values
  ('10000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-0000000000a1','owner'),
  ('10000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-0000000000b2','member'),
  ('10000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-0000000000c3','member');
insert into access_groups (id, community_id, name) values
  ('20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','PRO');
insert into access_group_members (access_group_id, user_id, source) values
  ('20000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-0000000000c3','stripe');

insert into spaces (id, community_id, slug, name, type, public_preview) values
  ('30000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','start-here','Start Here','posts', true),
  ('30000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000001','free-training','Free Training','course', false),
  ('30000000-0000-0000-0000-000000000003','10000000-0000-0000-0000-000000000001','pro-course','PRO Course','course', false);
insert into space_access values ('30000000-0000-0000-0000-000000000003','20000000-0000-0000-0000-000000000001');

insert into posts (space_id, community_id, author_id, title) values
  ('30000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-0000000000a1','Welcome'),
  ('30000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-0000000000a1','Free lesson notes'),
  ('30000000-0000-0000-0000-000000000003','10000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-0000000000a1','PRO lesson notes');
insert into course_sections (id, space_id, title) values
  ('40000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000003','Module 1');
insert into lessons (section_id, space_id, title, is_published, is_preview) values
  ('40000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000003','Preview lesson', true, true),
  ('40000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000003','Paid lesson',    true, false);

create function pg_temp.expect(label text, got bigint, want bigint) returns void language plpgsql as $$
begin
  if got <> want then raise exception 'RLS FAIL: % (got %, want %)', label, got, want; end if;
end $$;

-- anonymous visitor: only the public-preview space
set local role anon;
select set_config('request.jwt.claims', '', true);
select pg_temp.expect('anon posts',   (select count(*) from posts), 1);
select pg_temp.expect('anon lessons', (select count(*) from lessons), 0);

-- free member: public + free training, PRO course listed but locked (preview lesson only)
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b2"}', true);
select pg_temp.expect('free posts',          (select count(*) from posts), 2);
select pg_temp.expect('free sees PRO listed',(select count(*) from spaces where slug = 'pro-course'), 1);
select pg_temp.expect('free lessons',        (select count(*) from lessons), 1);
select pg_temp.expect('free can post in PRO',(select count(*) from (select can_post_in_space('30000000-0000-0000-0000-000000000003') where can_post_in_space('30000000-0000-0000-0000-000000000003')) x), 0);

-- PRO member: everything
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c3"}', true);
select pg_temp.expect('pro posts',   (select count(*) from posts), 3);
select pg_temp.expect('pro lessons', (select count(*) from lessons), 2);

-- owner: everything, including admin tables
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1"}', true);
select pg_temp.expect('owner posts', (select count(*) from posts), 3);

select 'RLS OK';
rollback;
