-- In-app feedback: a text message with up to 5 screenshots and 1 short video.
-- Flow (Services/Feedback, Backend/SupabaseFeedbackBackend.swift): the app inserts a `pending` row
-- with a client-generated id, uploads the files to the private `feedback` bucket, then flips the row to
-- `complete`. Feedback is read in the Supabase dashboard / SQL editor.
--
-- Security model:
-- * `authenticated` may INSERT own rows (only id, category, message, context, attachment_count; user_id comes
--   from the default) and SELECT own rows. `anon` has no privileges.
-- * The only UPDATE a client can make is `status` pending -> complete on an own row, and only when the number
--   of stored objects under <user_id>/<id>/ equals attachment_count (BEFORE UPDATE trigger, SECURITY INVOKER).
-- * Nobody can delete through the API.
-- * Storage: private bucket, 5 MB per file. Object names are slots: 1.jpg ... 5.jpg (screenshots, re-encoded to
--   JPEG on device) and 6.mp4 / 6.mov (the single video). Names are unique per bucket and clients cannot update or
--   delete objects, so at most 5 screenshots and 1 video can exist per feedback by construction.
--   Uploads are allowed only into the caller's own folder, for the caller's own still-pending feedback row.
-- * Storage objects are not removed by the `auth.users` cascade; the delete-account Edge Function removes them.

create table public.feedback (
    id uuid primary key,
    user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
    category text not null check (category in ('bug', 'idea', 'translation', 'other')),
    message text not null check (char_length(btrim(message, E' \t\r\n')) between 1 and 2000),
    context jsonb not null default '{}'::jsonb
        check (jsonb_typeof(context) = 'object' and pg_column_size(context) <= 1024),
    attachment_count smallint not null default 0 check (attachment_count between 0 and 6),
    status text not null default 'pending' check (status in ('pending', 'complete')),
    created_at timestamptz not null default now(),
    completed_at timestamptz
);

create index feedback_user_id_created_at_idx on public.feedback (user_id, created_at);

alter table public.feedback enable row level security;

revoke all on table public.feedback from anon, authenticated;
grant select on table public.feedback to authenticated;
grant insert (id, category, message, context, attachment_count) on table public.feedback to authenticated;
grant update (status) on table public.feedback to authenticated;

create policy feedback_insert_own on public.feedback
    for insert to authenticated
    with check ((select auth.uid()) = user_id);

create policy feedback_select_own on public.feedback
    for select to authenticated
    using ((select auth.uid()) = user_id);

create policy feedback_complete_own on public.feedback
    for update to authenticated
    using ((select auth.uid()) = user_id and status = 'pending')
    with check ((select auth.uid()) = user_id and status = 'complete');

create schema if not exists private;

-- Runs as the caller (SECURITY INVOKER): the count reads storage.objects through the caller's select policy.
create function private.feedback_before_complete() returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
    stored integer;
begin
    if (new.id, new.user_id, new.category, new.message, new.context, new.attachment_count, new.created_at)
       is distinct from
       (old.id, old.user_id, old.category, old.message, old.context, old.attachment_count, old.created_at) then
        raise exception 'feedback is immutable except for completion' using errcode = 'check_violation';
    end if;
    if not (old.status = 'pending' and new.status = 'complete') then
        raise exception 'feedback can only move from pending to complete' using errcode = 'check_violation';
    end if;
    select count(*) into stored
    from storage.objects o
    where o.bucket_id = 'feedback'
      and o.name like old.user_id::text || '/' || old.id::text || '/%';
    if stored <> old.attachment_count then
        -- P0001 (not 23514): a transient mismatch the app retries, unlike a content rejection.
        raise exception 'stored attachments do not match attachment_count' using errcode = 'P0001';
    end if;
    new.completed_at := now();
    return new;
end;
$$;

revoke all on function private.feedback_before_complete() from public, anon, authenticated;

create trigger feedback_before_complete
    before update on public.feedback
    for each row execute function private.feedback_before_complete();

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('feedback', 'feedback', false, 5242880,
        array['image/jpeg', 'image/png', 'image/heic', 'video/mp4', 'video/quicktime'])
on conflict (id) do nothing;

create policy feedback_objects_insert_own on storage.objects
    for insert to authenticated
    with check (
        bucket_id = 'feedback'
        and (storage.foldername(name))[1] = (select auth.uid())::text
        and name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/([1-5]\.jpg|6\.(mp4|mov))$'
        and exists (
            select 1 from public.feedback f
            where f.id::text = (storage.foldername(name))[2]
              and f.user_id = (select auth.uid())
              and f.status = 'pending'
        )
    );

create policy feedback_objects_select_own on storage.objects
    for select to authenticated
    using (
        bucket_id = 'feedback'
        and (storage.foldername(name))[1] = (select auth.uid())::text
    );
