-- Canopy Mind shared memory (the Bridge DB), per the Eddie Agent Kernel.
-- NOT APPLIED. Phase 7 applies it to a Supabase project Eddie chooses, after
-- his yes. Agents only ever store content proposals, made-up saves and bot
-- runs here, never a player's data. One owner (Eddie), so no tenant_id; row-
-- level security is on and only the service role (on Eddie's computer) reaches
-- these tables.

create table if not exists directives (
  id bigint generated always as identity primary key,
  target_agent text not null,
  body text not null,
  version int not null default 1,
  expires_at timestamptz,
  issued_by text not null,
  status text not null default 'active' check (status in ('active', 'superseded', 'expired')),
  created_at timestamptz not null default now()
);
-- a newer directive for the same agent supersedes the older one
create or replace function supersede_directives() returns trigger language plpgsql as $$
begin
  update directives set status = 'superseded'
   where target_agent = new.target_agent and id <> new.id and status = 'active';
  return new;
end $$;
drop trigger if exists directives_supersede on directives;
create trigger directives_supersede after insert on directives
  for each row execute function supersede_directives();

create table if not exists skills_ledger (           -- append-only
  id bigint generated always as identity primary key,
  agent text not null,
  skill text not null,
  evidence text not null,
  approved_by text not null,
  created_at timestamptz not null default now()
);

create table if not exists quarantine (              -- every new idea, skill or fact lands here first
  id bigint generated always as identity primary key,
  proposed_by text not null,
  kind text not null,                                 -- 'moment', 'level', 'balance', 'wonder', 'fact', 'skill'
  content jsonb not null,
  source text,
  reason text,
  status text not null default 'pending' check (status in ('pending', 'critic_passed', 'approved', 'rejected', 'filed')),
  created_at timestamptz not null default now()
);

create table if not exists receipts (                -- append-only, hash-chained
  id bigint generated always as identity primary key,
  run_id text not null,
  agent text not null,
  action text not null,
  input_hash text not null,
  output_hash text not null,
  prev_hash text not null,
  signature text not null,                            -- sha256(prev_hash || input_hash || output_hash || action)
  approved_by text,
  ts timestamptz not null default now()
);

create table if not exists traces (
  run_id text not null,
  agent text not null,
  step int not null,
  tokens_in int not null default 0,
  tokens_out int not null default 0,
  cost_usd numeric(10, 4) not null default 0,
  latency_ms int not null default 0,
  error text,
  ts timestamptz not null default now(),
  primary key (run_id, agent, step)
);

-- append-only: no updates or deletes on the ledger and receipts
create or replace function forbid_change() returns trigger language plpgsql as $$
begin
  raise exception '% is append-only', tg_table_name;
end $$;
drop trigger if exists skills_ledger_append_only on skills_ledger;
create trigger skills_ledger_append_only before update or delete on skills_ledger
  for each row execute function forbid_change();
drop trigger if exists receipts_append_only on receipts;
create trigger receipts_append_only before update or delete on receipts
  for each row execute function forbid_change();

alter table directives enable row level security;
alter table skills_ledger enable row level security;
alter table quarantine enable row level security;
alter table receipts enable row level security;
alter table traces enable row level security;
-- no policies: only the service role (which bypasses RLS) can read or write
