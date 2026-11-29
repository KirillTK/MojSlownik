-- Word catalog: three additive columns.
--   workspaces.catalog_topics  preferred catalog topics of a language pair (WordCategory stable ids);
--                              empty = all topics.
--   words.catalog_entry_id     concept id of the catalog entry a word came from; null = a user word.
--   folders.catalog_set        '<level>.<topic>' of an auto "Sets" folder; null = a user folder.
--
-- catalog_topics is an allowlist: Postgres does not allow subqueries in CHECK, so containment in
-- the known topic ids validates every element ('{NULL}' and '{"a,b"}' are rejected) without a
-- function. A new topic needs a new migration that replaces the constraint, together with the app.
--
-- Security model unchanged: RLS and grants are table-level, so the new columns are covered by the
-- existing owner-scoped policies. Adding columns fires no UPDATE trigger, so existing rows keep
-- their updated_at (no sync churn). No SECURITY DEFINER functions.

begin;

alter table public.workspaces
    add column catalog_topics text[] not null default '{}'
    constraint workspaces_catalog_topics_valid
        check (cardinality(catalog_topics) <= 16
               and array_position(catalog_topics, null) is null
               and catalog_topics <@ array['food','home','travel','nature','people','work','health','other']::text[]);

alter table public.words
    add column catalog_entry_id text
    constraint words_catalog_entry_id_valid
        check (catalog_entry_id is null
               or (char_length(catalog_entry_id) <= 64
                   and catalog_entry_id ~ '^[a-z][a-z0-9_]*(\.[a-z0-9_]+){0,3}$'));

alter table public.folders
    add column catalog_set text
    constraint folders_catalog_set_valid
        check (catalog_set is null or catalog_set ~ '^[a-z][a-z0-9]{0,3}\.[a-z][a-z0-9_]{0,31}$');

comment on column public.workspaces.catalog_topics is
    'Preferred word-catalog topics (WordCategory stable ids, allowlist); empty = all topics.';
comment on column public.words.catalog_entry_id is
    'Concept id of the catalog entry the word came from; null = a user word.';
comment on column public.folders.catalog_set is
    'Auto set folder key <level>.<topic>; null = a user folder.';

commit;
