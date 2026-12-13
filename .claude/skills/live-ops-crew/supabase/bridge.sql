-- OPTIONAL. The crew's memory lives in git (live-ops/ folders). Apply this only if Eddie wants a
-- cross-app dashboard of live ops in Supabase (his Bridge DB). Not applied anywhere yet.
-- Mirrors: incidents/*.md -> live_incidents, hand-offs -> receipts, lessons.md -> skills_ledger.

create table if not exists live_incidents (
  id text primary key,              -- same as the incident file id
  app text not null,
  severity text not null check (severity in ('P0','P1','P2','P3')),
  status text not null check (status in ('open','mitigated','fixing','verified','released','closed','wont_fix')),
  title text not null,
  opened date not null,
  closed date
);

create table if not exists receipts (           -- append-only, hash-chained hand-offs
  id bigint generated always as identity primary key,
  incident_id text references live_incidents(id),
  agent text not null,
  body jsonb not null,
  hash text not null,
  prev_hash text not null,
  approved_by text,
  ts timestamptz not null default now()
);

create table if not exists skills_ledger (      -- verified lessons, append-only
  id bigint generated always as identity primary key,
  app text,                                     -- null = all apps
  lesson text not null,
  evidence text not null,
  approved_by text,
  created_at timestamptz not null default now()
);

create table if not exists quarantine (         -- proposed lessons waiting for proof
  id bigint generated always as identity primary key,
  proposed_by text not null,
  content text not null,
  source text,
  reason text,
  status text not null default 'pending' check (status in ('pending','promoted','rejected'))
);

-- Append-only: block updates and deletes on receipts and skills_ledger.
create or replace function forbid_change() returns trigger language plpgsql as
$$ begin raise exception 'append-only table'; end $$;
drop trigger if exists receipts_append_only on receipts;
create trigger receipts_append_only before update or delete on receipts for each row execute function forbid_change();
drop trigger if exists ledger_append_only on skills_ledger;
create trigger ledger_append_only before update or delete on skills_ledger for each row execute function forbid_change();

alter table live_incidents enable row level security;
alter table receipts enable row level security;
alter table skills_ledger enable row level security;
alter table quarantine enable row level security;
-- No policies: only the service role (the crew's sync script) can read or write.
