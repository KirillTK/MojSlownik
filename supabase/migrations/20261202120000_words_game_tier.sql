-- words.game_tier_quarters / game_tier_base: the word-game knowledge accumulator. A finished game
-- round moves a word's knowledge tier in quarter steps; the net steps (-3..3) since the last full tier
-- change live in game_tier_quarters, and game_tier_base is the tier they were collected on (a mismatch
-- with knowledge_tier means stale steps). Client-maintained, last-write-wins like every word column.
-- Additive and defaulted: older app versions upsert without the columns (inserts get 0 / null,
-- updates keep the stored values).
--
-- Security model unchanged: RLS and grants on public.words are table-level (words_select_own,
-- words_insert_own, words_update_own and words_delete_own are scoped by (select auth.uid()) = user_id
-- with WITH CHECK on insert and update; no column-level grants exist for words), so the new columns
-- are covered by the existing owner-scoped policies and no anon grant appears. Adding a defaulted
-- column fires no UPDATE trigger, so existing rows keep their updated_at (no sync churn).
-- No SECURITY DEFINER functions.

begin;

alter table public.words
    add column game_tier_quarters integer not null default 0
        constraint words_game_tier_quarters_range check (game_tier_quarters between -3 and 3),
    add column game_tier_base integer
        constraint words_game_tier_base_range check (game_tier_base is null or game_tier_base between 0 and 3);

comment on column public.words.game_tier_quarters is
    'Net word-game quarter steps since the last full knowledge-tier change (-3..3); client-maintained.';
comment on column public.words.game_tier_base is
    'Knowledge tier the quarter steps were collected on; null = none. A mismatch with knowledge_tier means stale steps.';

commit;
