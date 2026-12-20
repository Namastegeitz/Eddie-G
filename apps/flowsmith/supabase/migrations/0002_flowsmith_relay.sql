-- FLOWSMITH relay (the remote connector's meeting point). One table of records (devices, token hashes, deliveries,
-- events, the audit chain) and one private bucket of sealed songs. Row-level security is on with NO policies:
-- only the Edge Function (service role) can read or write; the public keys can't see anything.
create table if not exists public.relay_records (
  kind text not null,
  id text not null,
  data jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (kind, id)
);
alter table public.relay_records enable row level security;
revoke all on table public.relay_records from anon, authenticated;

insert into storage.buckets (id, name, public, file_size_limit)
values ('deliveries', 'deliveries', false, 52428800)
on conflict (id) do nothing;
