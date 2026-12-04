-- Minimal stand-in for Supabase Storage's tables so storage.objects policies can be tested on a plain
-- Postgres in CI. The real Storage API adds owner, size and MIME checks on top; those are bucket config.
-- Never apply this to Supabase.

create schema storage;
grant usage on schema storage to anon, authenticated;

create table storage.buckets (
    id text primary key,
    name text not null,
    public boolean not null default false,
    file_size_limit bigint,
    allowed_mime_types text[]
);

create table storage.objects (
    id uuid primary key default gen_random_uuid(),
    bucket_id text references storage.buckets (id),
    name text,
    owner uuid default auth.uid(),
    created_at timestamptz default now(),
    metadata jsonb,
    unique (bucket_id, name)
);

alter table storage.objects enable row level security;

-- Supabase's real grants; policies are what restrict access.
grant select, insert, update, delete on storage.objects to authenticated, anon;

create function storage.foldername(name text) returns text[]
language sql immutable
as $$
    select (string_to_array(name, '/'))[1:greatest(cardinality(string_to_array(name, '/')) - 1, 0)]
$$;
grant execute on function storage.foldername(text) to anon, authenticated;
