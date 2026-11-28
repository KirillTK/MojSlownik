-- Checks for migration workspaces_daily_minutes: nullable, updatable, CHECK on 5/10/20/30, owner
-- scoping and no anon access. One transaction that is rolled back: no data is left behind.
--
--   psql -v ON_ERROR_STOP=1 -f supabase/tests/workspaces_daily_minutes.sql

begin;

insert into auth.users (id, aud, role, is_anonymous) values
    ('00000000-0000-4000-8000-00000000000a', 'authenticated', 'authenticated', false),
    ('00000000-0000-4000-8000-00000000000b', 'authenticated', 'authenticated', false);

-- ---------------------------------------------------------------- user A
select set_config('request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated","is_anonymous":false}', true);
set local role authenticated;

-- Inserted without daily_minutes, as an older app version does.
insert into public.workspaces (id, term_language, translation_language, created_at)
values ('0db61f29-e285-5e06-84f5-d85acfa1b5cc', 'pl', 'ru', now());

do $$
begin
    assert (select daily_minutes from public.workspaces where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc') is null,
           'daily_minutes must default to null';

    update public.workspaces set daily_minutes = 20 where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc';
    assert (select daily_minutes from public.workspaces where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc') = 20,
           'daily_minutes must be updatable';

    -- An update that does not name the column keeps the value (older app versions).
    update public.workspaces set sort_order = 3 where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc';
    assert (select daily_minutes from public.workspaces where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc') = 20,
           'an update without daily_minutes must keep it';

    update public.workspaces set daily_minutes = null where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc';
    assert (select daily_minutes from public.workspaces where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc') is null,
           'daily_minutes must accept null';

    update public.workspaces set daily_minutes = 20 where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc';

    begin
        update public.workspaces set daily_minutes = 15 where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc';
        raise exception 'FAIL: daily_minutes 15 accepted';
    exception when check_violation then null;
    end;
    begin
        update public.workspaces set daily_minutes = 0 where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc';
        raise exception 'FAIL: daily_minutes 0 accepted';
    exception when check_violation then null;
    end;
    begin
        update public.workspaces set daily_minutes = -5 where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc';
        raise exception 'FAIL: daily_minutes -5 accepted';
    exception when check_violation then null;
    end;
end $$;

-- ---------------------------------------------------------------- user B
reset role;
select set_config('request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-00000000000b","role":"authenticated","is_anonymous":false}', true);
set local role authenticated;

do $$
begin
    assert (select count(*) from public.workspaces where daily_minutes = 20) = 0, 'B must not see A''s workspace';
    update public.workspaces set daily_minutes = 5 where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc';
end $$;

-- Verify as the owner that B's update changed nothing.
reset role;
do $$
begin
    -- RLS is bypassed here and the pair id is deterministic, so scope to A's row.
    assert (select daily_minutes from public.workspaces
            where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc'
              and user_id = '00000000-0000-4000-8000-00000000000a') = 20,
           'B must not change A''s daily_minutes';
end $$;

-- ---------------------------------------------------------------- privileges
do $$
begin
    assert not has_column_privilege('anon', 'public.workspaces', 'daily_minutes', 'select'),
           'anon must not read daily_minutes';
    assert not has_column_privilege('anon', 'public.workspaces', 'daily_minutes', 'update'),
           'anon must not write daily_minutes';
    assert has_column_privilege('authenticated', 'public.workspaces', 'daily_minutes', 'select'),
           'authenticated must read daily_minutes';
    assert has_column_privilege('authenticated', 'public.workspaces', 'daily_minutes', 'update'),
           'authenticated must write daily_minutes';
end $$;

select 'workspaces_daily_minutes: all assertions passed' as result;

rollback;
