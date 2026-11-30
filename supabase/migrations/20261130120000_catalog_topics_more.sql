-- Four more catalog topics: basics, time, shopping, leisure (WordCategory stable ids, added with
-- the app). Replaces the catalog_topics allowlist from 20261129120000_word_catalog; the other checks
-- are unchanged. words.category already accepts any stable-id shaped value, so only its comment
-- changes.
--
-- Existing rows only hold old ids, which stay valid, so the constraint validates without a rewrite.
-- Security model unchanged: no new columns, policies, grants or SECURITY DEFINER functions.

begin;

alter table public.workspaces
    drop constraint workspaces_catalog_topics_valid,
    add constraint workspaces_catalog_topics_valid
        check (cardinality(catalog_topics) <= 16
               and array_position(catalog_topics, null) is null
               and catalog_topics <@ array['basics','time','food','home','travel','nature','people',
                                           'shopping','leisure','work','health','other']::text[]);

comment on column public.words.category is
  'Stable category id from the app''s WordCategory.stableID (explicit ids: basics, time, food, home, travel, nature, people, shopping, leisure, work, health, other). Never a localized name; ids are never renamed, new ones are only added.';

commit;
