-- workspaces.daily_minutes: the study plan of a language pair, a daily new-word goal in minutes
-- (5/10/20/30). A goal, never a cap; null = no plan. Additive and nullable: older app versions
-- upsert without the column (inserts get null, updates keep the stored value).
--
-- Security model unchanged: RLS and grants are table-level, so the new column is covered by the
-- existing owner-scoped policies. Adding a nullable column fires no UPDATE trigger, so existing
-- rows keep their updated_at (no sync churn). No SECURITY DEFINER functions.

begin;

alter table public.workspaces
    add column daily_minutes integer
    constraint workspaces_daily_minutes_allowed
        check (daily_minutes is null or daily_minutes in (5, 10, 20, 30));

comment on column public.workspaces.daily_minutes is
    'Study plan: daily new-word goal in minutes (5/10/20/30); a goal, never a cap; null = no plan.';

commit;
