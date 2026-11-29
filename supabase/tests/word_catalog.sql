-- Checks for migration word_catalog: defaults, updatable columns, CHECK constraints, owner scoping
-- and no anon access. One transaction that is rolled back: no data is left behind.
--
--   psql -v ON_ERROR_STOP=1 -f supabase/tests/word_catalog.sql

begin;

insert into auth.users (id, aud, role, is_anonymous) values
    ('00000000-0000-4000-8000-00000000000a', 'authenticated', 'authenticated', false),
    ('00000000-0000-4000-8000-00000000000b', 'authenticated', 'authenticated', false);

-- ---------------------------------------------------------------- user A
select set_config('request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated","is_anonymous":false}', true);
set local role authenticated;

-- Inserted without the new columns, as an older app version does.
insert into public.workspaces (id, term_language, translation_language, created_at)
values ('0db61f29-e285-5e06-84f5-d85acfa1b5cc', 'pl', 'ru', now());
insert into public.words (id, workspace_id, term, translation, entered_side, created_at, due_date)
values ('00000000-0000-4000-8000-0000000000d1', '0db61f29-e285-5e06-84f5-d85acfa1b5cc', 'kot', 'кот',
        'translation', now(), now());
insert into public.folders (id, workspace_id, name, created_at)
values ('00000000-0000-4000-8000-0000000000f1', '0db61f29-e285-5e06-84f5-d85acfa1b5cc', 'Lesson', now());

do $$
declare
    ws constant uuid := '0db61f29-e285-5e06-84f5-d85acfa1b5cc';
    bad text[];
    bad_id text;
begin
    assert (select catalog_topics from public.workspaces where id = ws) = '{}', 'catalog_topics defaults to {}';
    assert (select catalog_entry_id from public.words where id = '00000000-0000-4000-8000-0000000000d1') is null,
           'catalog_entry_id defaults to null';
    assert (select catalog_set from public.folders where id = '00000000-0000-4000-8000-0000000000f1') is null,
           'catalog_set defaults to null';

    -- accepted values
    update public.workspaces set catalog_topics = '{food,home}' where id = ws;
    assert (select catalog_topics from public.workspaces where id = ws) = '{food,home}', 'topics updatable';
    update public.workspaces set catalog_topics = '{}' where id = ws;
    update public.workspaces set catalog_topics = '{food,home}' where id = ws;
    update public.words set catalog_entry_id = 'water.noun' where id = '00000000-0000-4000-8000-0000000000d1';
    update public.folders set catalog_set = 'a1.food' where id = '00000000-0000-4000-8000-0000000000f1';

    -- an update that does not name the columns keeps them
    update public.workspaces set sort_order = 3 where id = ws;
    update public.words set term = 'kot2' where id = '00000000-0000-4000-8000-0000000000d1';
    update public.folders set sort_order = 2 where id = '00000000-0000-4000-8000-0000000000f1';
    assert (select catalog_topics from public.workspaces where id = ws) = '{food,home}', 'topics kept';
    assert (select catalog_entry_id from public.words where id = '00000000-0000-4000-8000-0000000000d1') = 'water.noun',
           'entry id kept';
    assert (select catalog_set from public.folders where id = '00000000-0000-4000-8000-0000000000f1') = 'a1.food',
           'set kept';

    -- topics violations
    foreach bad slice 0 in array array[
        '{food,home,travel,nature,people,work,health,other,food,home,travel,nature,people,work,health,other,food}',
        '{Food}', '{"a,b"}', '{NULL}', '{food,NULL}', '{sport}'] loop
        begin
            update public.workspaces set catalog_topics = bad::text[] where id = ws;
            raise exception 'FAIL: topics % accepted', bad;
        exception when check_violation then null;
        end;
    end loop;

    -- entry id violations
    foreach bad_id in array array['has space', 'Upper.case', repeat('a', 65), '1abc', 'a..b'] loop
        begin
            update public.words set catalog_entry_id = bad_id where id = '00000000-0000-4000-8000-0000000000d1';
            raise exception 'FAIL: entry id % accepted', bad_id;
        exception when check_violation then null;
        end;
    end loop;

    -- set violations
    foreach bad_id in array array['food', 'A1.food', 'a1.', 'a1.Food', 'a1.food.x'] loop
        begin
            update public.folders set catalog_set = bad_id where id = '00000000-0000-4000-8000-0000000000f1';
            raise exception 'FAIL: set % accepted', bad_id;
        exception when check_violation then null;
        end;
    end loop;
end $$;

-- ---------------------------------------------------------------- user B
reset role;
select set_config('request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-00000000000b","role":"authenticated","is_anonymous":false}', true);
set local role authenticated;

do $$
begin
    assert (select count(*) from public.workspaces where catalog_topics = '{food,home}') = 0, 'B must not see A''s workspace';
    assert (select count(*) from public.words where catalog_entry_id is not null) = 0, 'B must not see A''s words';
    assert (select count(*) from public.folders where catalog_set is not null) = 0, 'B must not see A''s folders';
    update public.workspaces set catalog_topics = '{work}' where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc';
    update public.words set catalog_entry_id = 'x.y' where id = '00000000-0000-4000-8000-0000000000d1';
    update public.folders set catalog_set = 'a1.work' where id = '00000000-0000-4000-8000-0000000000f1';
end $$;

reset role;
do $$
begin
    assert (select catalog_topics from public.workspaces
            where id = '0db61f29-e285-5e06-84f5-d85acfa1b5cc'
              and user_id = '00000000-0000-4000-8000-00000000000a') = '{food,home}', 'B must not change A''s topics';
    assert (select catalog_entry_id from public.words where id = '00000000-0000-4000-8000-0000000000d1') = 'water.noun',
           'B must not change A''s entry id';
    assert (select catalog_set from public.folders where id = '00000000-0000-4000-8000-0000000000f1') = 'a1.food',
           'B must not change A''s set';
end $$;

-- ---------------------------------------------------------------- privileges
do $$
begin
    assert not has_column_privilege('anon', 'public.workspaces', 'catalog_topics', 'select'), 'anon reads topics';
    assert not has_column_privilege('anon', 'public.words', 'catalog_entry_id', 'select'), 'anon reads entry id';
    assert not has_column_privilege('anon', 'public.folders', 'catalog_set', 'update'), 'anon writes set';
    assert has_column_privilege('authenticated', 'public.workspaces', 'catalog_topics', 'select'), 'auth reads topics';
    assert has_column_privilege('authenticated', 'public.workspaces', 'catalog_topics', 'insert'), 'auth inserts topics';
    assert has_column_privilege('authenticated', 'public.words', 'catalog_entry_id', 'update'), 'auth updates entry id';
    assert has_column_privilege('authenticated', 'public.folders', 'catalog_set', 'update'), 'auth updates set';
end $$;

select 'word_catalog: all assertions passed' as result;

rollback;
