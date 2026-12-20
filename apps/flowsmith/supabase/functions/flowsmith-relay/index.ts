// FLOWSMITH relay on Supabase: the same relay-core.js the tests run (filer/relay-core.js; tests/relay.test.mjs checks
// this copy is identical), with records in public.relay_records and sealed songs in the private "deliveries" bucket.
// It does its own sign-in (device, owner and viewer tokens, stored only as SHA-256 hashes), so verify_jwt is off.
import { createClient } from "npm:@supabase/supabase-js@2";
import { createRelay } from "./relay-core.js";

const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const BUCKET = "deliveries";
const T = "relay_records";
const fail = (e: unknown) => { throw new Error((e as { message?: string })?.message || String(e)); };

const store = {
  async get(kind: string, id: string) {
    const { data, error } = await sb.from(T).select("data").eq("kind", kind).eq("id", id).maybeSingle();
    if (error) fail(error);
    return data ? { ...data.data, _id: id } : null;
  },
  async put(kind: string, id: string, obj: Record<string, unknown>) {
    const { _id, ...o } = obj;
    const { error } = await sb.from(T).upsert({ kind, id, data: o, updated_at: new Date().toISOString() });
    if (error) fail(error);
  },
  async del(kind: string, id: string) {
    const { error } = await sb.from(T).delete().eq("kind", kind).eq("id", id);
    if (error) fail(error);
  },
  async list(kind: string) {
    const out: Record<string, unknown>[] = [];
    for (let from = 0; from < 20000; from += 1000) {
      const { data, error } = await sb.from(T).select("id, data").eq("kind", kind).order("id").range(from, from + 999);
      if (error) fail(error);
      for (const r of data || []) out.push({ ...r.data, _id: r.id });
      if (!data || data.length < 1000) break;
    }
    return out;
  },
  async signUpload(id: string) {
    const { data, error } = await sb.storage.from(BUCKET).createSignedUploadUrl(id);
    if (error) fail(error);
    return { url: data!.signedUrl, method: "PUT", headers: { "content-type": "application/octet-stream" } };
  },
  async signDownload(id: string) {
    const { data, error } = await sb.storage.from(BUCKET).createSignedUrl(id, 3600);
    if (error) fail(error);
    return { url: data!.signedUrl, method: "GET" };
  },
  async hasBlob(id: string) {
    const { data, error } = await sb.storage.from(BUCKET).list("", { search: id, limit: 10 });
    if (error) fail(error);
    return (data || []).some((f) => f.name === id);
  },
  async delBlob(id: string) {
    await sb.storage.from(BUCKET).remove([id]);
  },
};

const relay = createRelay({ store, origins: ["https://namastegeitz.github.io"] });

Deno.serve(async (req: Request) => {
  const u = new URL(req.url);
  let json = null;
  if (req.method === "POST") {
    const text = await req.text();
    if (text.length > 1024 * 1024) return new Response(JSON.stringify({ error: "Too large." }), { status: 413 });
    if (text) { try { json = JSON.parse(text); } catch { return new Response(JSON.stringify({ error: "Not JSON." }), { status: 400 }); } }
  }
  const out = await relay.handle({ method: req.method, path: u.pathname, query: Object.fromEntries(u.searchParams), headers: Object.fromEntries(req.headers), json });
  return new Response(out.body, { status: out.status, headers: out.headers });
});
