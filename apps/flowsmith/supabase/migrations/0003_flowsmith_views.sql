-- FLOWSMITH backend database: readable views over public.relay_records (the relay's one table).
-- What the filer on Ed's computer reports (album manifests, the song list, album packs, Unsorted, zips read, settings),
-- what cloud sessions asked of it (instructions), the operations log and the hash-chained audit log.
-- Read-only views with security_invoker: the table's row-level security still applies, so only the service role
-- (the Edge Function, and Ed's own Supabase connector) sees rows. The public keys see nothing.

create or replace view public.flowsmith_devices with (security_invoker = on) as
select r.id as device_id, r.data->>'name' as name, r.data->>'status' as status,
       (r.data->>'lastSeen')::timestamptz as last_seen, r.data->'summary'->>'version' as filer_version,
       r.data->'summary'->'counts' as counts, (r.data->>'approvedAt')::timestamptz as approved_at
from public.relay_records r where r.kind = 'device';

create or replace view public.flowsmith_albums with (security_invoker = on) as
select r.data->>'deviceId' as device_id, (r.data->'data'->'album'->>'no')::int as album_no,
       r.data->'data'->'album'->>'title' as album, r.data->>'id' as folder,
       jsonb_array_length(coalesce(r.data->'data'->'tracks', '[]'::jsonb)) as song_folders,
       (select count(*) from jsonb_array_elements(coalesce(r.data->'data'->'tracks', '[]'::jsonb)) t, jsonb_array_elements(coalesce(t->'takes', '[]'::jsonb)) k) as takes,
       (select count(*) from jsonb_array_elements(coalesce(r.data->'data'->'tracks', '[]'::jsonb)) t where t->>'status' = 'kept') as kept_songs,
       (select round(sum((k->>'seconds')::numeric)) from jsonb_array_elements(coalesce(r.data->'data'->'tracks', '[]'::jsonb)) t, jsonb_array_elements(coalesce(t->'takes', '[]'::jsonb)) k where k->>'seconds' is not null) as total_seconds,
       (r.data->>'updatedAt')::timestamptz as reported_at
from public.relay_records r where r.kind = 'record' and r.data->>'kind' = 'manifest';

create or replace view public.flowsmith_takes with (security_invoker = on) as
select r.data->>'deviceId' as device_id, (r.data->'data'->'album'->>'no')::int as album_no, r.data->>'id' as album_folder,
       (t->>'no')::int as track_no, t->>'title' as title, t->>'folder' as song_folder, t->>'status' as song_status,
       (k->>'k')::int as take, k->>'review' as review, k->>'flowTitle' as flow_title, k->>'path' as path,
       (k->>'seconds')::numeric as seconds, k->>'duration' as duration, (k->>'bytes')::bigint as bytes, k->>'sha256' as sha256,
       (k->>'verified')::boolean as verified, k->>'source' as source, k->>'how' as how, (k->>'filedAt')::timestamptz as filed_at
from public.relay_records r, jsonb_array_elements(coalesce(r.data->'data'->'tracks', '[]'::jsonb)) t, jsonb_array_elements(coalesce(t->'takes', '[]'::jsonb)) k
where r.kind = 'record' and r.data->>'kind' = 'manifest';

create or replace view public.flowsmith_song_list with (security_invoker = on) as
select r.data->>'deviceId' as device_id, (a->>'no')::int as album_no, a->>'title' as album, a->>'folder' as album_folder,
       (s->>'no')::int as track_no, s->>'title' as title, s->'aliases' as aliases, (r.data->>'updatedAt')::timestamptz as reported_at
from public.relay_records r, jsonb_array_elements(coalesce(r.data->'data'->'albums', '[]'::jsonb)) a, jsonb_array_elements(coalesce(a->'songs', '[]'::jsonb)) s
where r.kind = 'record' and r.data->>'kind' = 'routes';

create or replace view public.flowsmith_packs with (security_invoker = on) as
select r.data->>'deviceId' as device_id, (r.data->'data'->'album'->>'no')::int as album_no, r.data->'data'->'album'->>'title' as album,
       jsonb_array_length(coalesce(r.data->'data'->'tracks', '[]'::jsonb)) as tracks, r.data->'data'->'tracks' as track_list,
       r.data->'data'->>'text' as pack_text, (r.data->>'updatedAt')::timestamptz as reported_at
from public.relay_records r where r.kind = 'record' and r.data->>'kind' = 'pack';

create or replace view public.flowsmith_intake with (security_invoker = on) as
select r.data->>'deviceId' as device_id,
       jsonb_array_length(coalesce(r.data->'data'->'unsorted', '[]'::jsonb)) as unsorted_count, r.data->'data'->'unsorted' as unsorted,
       jsonb_array_length(coalesce(r.data->'data'->'maybe', '[]'::jsonb)) as asking_count, r.data->'data'->'zips' as zips_read,
       (r.data->>'updatedAt')::timestamptz as reported_at
from public.relay_records r where r.kind = 'record' and r.data->>'kind' = 'intake';

create or replace view public.flowsmith_messages with (security_invoker = on) as
select r.id, r.data->>'deviceId' as device_id, r.data->>'kind' as kind, r.data->>'state' as state, r.data->>'from' as sent_by,
       (r.data->>'createdAt')::timestamptz as created_at, (r.data->>'doneAt')::timestamptz as done_at, r.data->>'note' as note, r.data->'body' as body
from public.relay_records r where r.kind = 'message';

create or replace view public.flowsmith_deliveries with (security_invoker = on) as
select r.id, r.data->>'deviceId' as device_id, r.data->>'state' as state, r.data->'meta'->>'fileName' as file,
       r.data->'meta'->'album'->>'title' as album, (r.data->'meta'->'track'->>'no')::int as track_no, (r.data->>'size')::bigint as sealed_bytes,
       r.data->'result'->>'path' as path, r.data->'result'->>'sha256' as sha256, (r.data->>'createdAt')::timestamptz as created_at
from public.relay_records r where r.kind = 'delivery';

create or replace view public.flowsmith_events with (security_invoker = on) as
select r.id, r.data->>'deviceId' as device_id, r.data->>'type' as type, (r.data->>'at')::timestamptz as at,
       (r.data->'album'->>'no')::int as album_no, r.data->'album'->>'title' as album, (r.data->'track'->>'no')::int as track_no,
       r.data->'track'->>'title' as title, r.data->>'path' as path, r.data->>'note' as note, r.data as event
from public.relay_records r where r.kind = 'event';

create or replace view public.flowsmith_audit with (security_invoker = on) as
select (r.data->>'n')::int as n, (r.data->>'at')::timestamptz as at, r.data->>'actor' as actor, r.data->>'action' as action,
       r.data - array['n','at','actor','action','prev','hash'] as detail, r.data->>'hash' as hash
from public.relay_records r where r.kind = 'audit';

revoke all on public.flowsmith_devices, public.flowsmith_albums, public.flowsmith_takes, public.flowsmith_song_list,
  public.flowsmith_packs, public.flowsmith_intake, public.flowsmith_messages, public.flowsmith_deliveries,
  public.flowsmith_events, public.flowsmith_audit from anon, authenticated;

-- reading the backend by kind and device stays quick as records grow
create index if not exists relay_records_record_kind on public.relay_records ((data->>'kind')) where kind = 'record';
