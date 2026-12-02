-- Checks for migration words_game_tier: defaults 0 / null, both columns updatable, CHECK ranges,
-- owner scoping and no anon access. One transaction that is rolled back: no data is left behind.
--
--   psql -v ON_ERROR_STOP=1 -f supabase/tests/words_game_tier.sql

begin;

insert into auth.users (id, aud, role, is_anonymous) values
    ('00000000-0000-4000-8000-00000000000a', 'authenticated', 'authenticated', false),
    ('00000000-0000-4000-8000-00000000000b', 'authenticated', 'authenticated', false);

-- ---------------------------------------------------------------- user A
select set_config('request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated","is_anonymous":false}', true);
set local role authenticated;

insert into public.workspaces (id, term_language, translation_language, created_at)
values ('0db61f29-e285-5e06-84f5-d85acfa1b5cc', 'pl', 'ru', now());
-- Inserted without the game columns, as an older app version does.
insert into public.words (id, workspace_id, term, translation, entered_side, created_at, due_date)
values ('00000000-0000-4000-8000-0000000000d1', '0db61f29-e285-5e06-84f5-d85acfa1b5cc', 'kot', 'кот',
        'translation', now(), now());

do $$
begin
    assert (select game_tier_quarters from public.words where id = '00000000-0000-4000-8000-0000000000d1') = 0,
           'game_tier_quarters must default to 0';
    assert (select game_tier_base from public.words where id = '00000000-0000-4000-8000-0000000000d1') is null,
           'game_tier_base must default to null';

    update public.words set game_tier_quarters = 3, game_tier_base = 2
    where id = '00000000-0000-4000-8000-0000000000d1';
    assert (select game_tier_quarters from public.words where id = '00000000-0000-4000-8000-0000000000d1') = 3,
           'game_tier_quarters must be updatable';
    assert (select game_tier_base from public.words where id = '00000000-0000-4000-8000-0000000000d1') = 2,
           'game_tier_base must be updatable';

    -- An update that does not name the columns keeps the values (older app versions).
    update public.words set term = 'kot2' where id = '00000000-0000-4000-8000-0000000000d1';
    assert (select game_tier_quarters from public.words where id = '00000000-0000-4000-8000-0000000000d1') = 3
           and (select game_tier_base from public.words where id = '00000000-0000-4000-8000-0000000000d1') = 2,
           'an update without the game columns must keep them';

    begin
        update public.words set game_tier_quarters = 4 where id = '00000000-0000-4000-8000-0000000000d1';
        raise exception 'FAIL: game_tier_quarters 4 accepted';
    exception when check_violation then null;
    end;
    begin
        update public.words set game_tier_quarters = -4 where id = '00000000-0000-4000-8000-0000000000d1';
        raise exception 'FAIL: game_tier_quarters -4 accepted';
    exception when check_violation then null;
    end;
    begin
        update public.words set game_tier_base = 4 where id = '00000000-0000-4000-8000-0000000000d1';
        raise exception 'FAIL: game_tier_base 4 accepted';
    exception when check_violation then null;
    end;
    begin
        update public.words set game_tier_base = -1 where id = '00000000-0000-4000-8000-0000000000d1';
        raise exception 'FAIL: game_tier_base -1 accepted';
    exception when check_violation then null;
    end;

    -- A null base is accepted with any quarters (the client treats such a row as stale).
    update public.words set game_tier_base = null, game_tier_quarters = -2
    where id = '00000000-0000-4000-8000-0000000000d1';
    assert (select game_tier_base from public.words where id = '00000000-0000-4000-8000-0000000000d1') is null
           and (select game_tier_quarters from public.words where id = '00000000-0000-4000-8000-0000000000d1') = -2,
           'a null base must be accepted with quarters';
end $$;

-- ---------------------------------------------------------------- user B
reset role;
select set_config('request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-00000000000b","role":"authenticated","is_anonymous":false}', true);
set local role authenticated;

do $$
begin
    assert (select count(*) from public.words where game_tier_quarters = -2) = 0, 'B must not see A''s word';
end $$;

-- ---------------------------------------------------------------- anon
reset role;
do $$
begin
    assert not has_column_privilege('anon', 'public.words', 'game_tier_quarters', 'select'),
           'anon must not read game_tier_quarters';
    assert not has_column_privilege('anon', 'public.words', 'game_tier_base', 'select'),
           'anon must not read game_tier_base';
    assert not has_column_privilege('anon', 'public.words', 'game_tier_quarters', 'update'),
           'anon must not write game_tier_quarters';
    assert not has_column_privilege('anon', 'public.words', 'game_tier_base', 'update'),
           'anon must not write game_tier_base';
end $$;

select 'words_game_tier: all assertions passed' as result;

rollback;
