-- Checks for migration catalog_topics_more: the new topic ids are accepted, unknown ones are still
-- rejected. One transaction that is rolled back: no data is left behind.
--
--   psql -v ON_ERROR_STOP=1 -f supabase/tests/catalog_topics_more.sql

begin;

insert into auth.users (id, aud, role, is_anonymous) values
    ('00000000-0000-4000-8000-00000000000a', 'authenticated', 'authenticated', false);

select set_config('request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated","is_anonymous":false}', true);
set local role authenticated;

insert into public.workspaces (id, term_language, translation_language, created_at)
values ('0db61f29-e285-5e06-84f5-d85acfa1b5cc', 'pl', 'ru', now());

do $$
declare
    ws constant uuid := '0db61f29-e285-5e06-84f5-d85acfa1b5cc';
    bad text;
begin
    update public.workspaces set catalog_topics = '{basics,time,shopping,leisure}' where id = ws;
    assert (select catalog_topics from public.workspaces where id = ws) = '{basics,time,shopping,leisure}',
           'new topics accepted';
    update public.workspaces
        set catalog_topics = '{basics,time,food,home,travel,nature,people,shopping,leisure,work,health,other}'
        where id = ws;
    assert (select cardinality(catalog_topics) from public.workspaces where id = ws) = 12, 'all topics accepted';

    foreach bad in array array['{sport}', '{Basics}', '{basics,NULL}', '{times}'] loop
        begin
            update public.workspaces set catalog_topics = bad::text[] where id = ws;
            raise exception 'FAIL: topics % accepted', bad;
        exception when check_violation then null;
        end;
    end loop;
end $$;

rollback;
