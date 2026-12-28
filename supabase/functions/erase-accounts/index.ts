// POST (from the daily job, 00:30 IST): erases the accounts whose day has come, their files first (a partner's documents
// in pro-docs, the photos of their records in records, a doctor's shorts in shorts).
// It takes no input and only ever acts on accounts the database itself says are due, so calling it early does nothing
// that wasn't already due. Answers counts only. Runs as the service role (Supabase sets SUPABASE_SERVICE_ROLE_KEY for
// every function); deploy with verify_jwt off, since the job calls it without a person's token.
import { createClient } from 'npm:@supabase/supabase-js@2.49.4';
import { eraseDue } from './erase.ts';

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ kind: 'post_only' }, 405);
  const url = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !key) return json({ kind: 'not_ready' }, 503);
  const db = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
  // each account's folder in each bucket, one bucket at a time: the next is read once the one before is empty
  const buckets = ['pro-docs', 'records', 'shorts'];
  let from = buckets[0];
  try {
    const r = await eraseDue({
      due: async () => {
        const { data, error } = await db.rpc('accounts_due_for_erasing');
        if (error) throw error;
        return ((data ?? []) as { id: string }[]).map((row) => row.id);
      },
      list: async (folder) => {
        for (const b of buckets) {
          const { data, error } = await db.storage.from(b).list(folder, { limit: 100 });
          if (error) throw error;
          // files have an id; a nested folder doesn't (there are none: files sit right in the person's folder)
          const paths = (data ?? []).filter((o) => o.id).map((o) => `${folder}/${o.name}`);
          if (paths.length > 0) {
            from = b;
            return paths;
          }
        }
        return [];
      },
      remove: async (paths) => {
        const { error } = await db.storage.from(from).remove(paths);
        if (error) throw error;
      },
      eraseAccounts: async () => {
        const { data, error } = await db.rpc('erase_due_accounts_now');
        if (error) throw error;
        return Number(data ?? 0);
      },
    });
    return json({ kind: 'done', ...r });
  } catch {
    return json({ kind: 'failed' }, 500);
  }
});
