// POST with the signed-in person's token:
//   {mode: "chat", messages: [{role, content}]}  → {kind: "reply", reply} | {kind: "screen", screen, reply, call}
//   {mode: "card", text}                         → {kind: "card", card} | {kind: "screen", ...}
//   {mode: "act", messages: [{role, content}]}   → {kind: "plan", plan} | {kind: "screen", ...}
// Other answers: {kind: "not_ready" | "sign_in" | "consent_needed" | "needs_parent" | "slow_down" | "failed"}.
// The crisis screen runs first, even before the model is set up: a match never reaches the model, and help is never
// withheld for a missing key, the consent or the hourly cap. Replies are checked for diagnosis, condition and
// medicine words before anyone sees them. The model is any OpenAI-compatible endpoint (NVIDIA's free one today), set by
// AI_BASE_URL / AI_MODEL; its key is the AI_API_KEY (or NVIDIA_API_KEY) secret, never in the app.
import { createClient } from 'npm:@supabase/supabase-js@2.49.4';
import {
  actPrompt,
  cardPrompt,
  chatPrompt,
  checkReply,
  DEFAULT_BASE_URL,
  DEFAULT_MODEL,
  earlyAnswer,
  readCard,
  readPlan,
  type Turn,
} from './assistant.ts';

const PER_HOUR = 40;

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

async function complete(system: string, turns: Turn[], json: boolean): Promise<string> {
  const base = Deno.env.get('AI_BASE_URL') || DEFAULT_BASE_URL;
  const model = Deno.env.get('AI_MODEL') || DEFAULT_MODEL;
  const key = Deno.env.get('AI_API_KEY') || Deno.env.get('NVIDIA_API_KEY') || '';
  const r = await fetch(`${base.replace(/\/$/, '')}/chat/completions`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${key}` },
    body: JSON.stringify({
      model,
      messages: [{ role: 'system', content: system }, ...turns],
      temperature: json ? 0 : 0.5,
      max_tokens: json ? 600 : 300,
      stream: false,
      // NVIDIA's Nemotron models think before answering unless told not to: off, for quick, complete replies
      ...(base.includes('nvidia.com') ? { chat_template_kwargs: { enable_thinking: false } } : {}),
    }),
    signal: AbortSignal.timeout(25_000),
  });
  if (!r.ok) throw new Error(`model ${r.status}`);
  const data = await r.json();
  return String(data?.choices?.[0]?.message?.content ?? '');
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ kind: 'failed' }, 405);
  const url = Deno.env.get('SUPABASE_URL') ?? '';
  const anon = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  const service = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const key = Deno.env.get('AI_API_KEY') || Deno.env.get('NVIDIA_API_KEY') || '';
  if (!url || !anon) return json({ kind: 'not_ready' }, 503);

  const asUser = createClient(url, anon, { global: { headers: { Authorization: req.headers.get('Authorization') ?? '' } } });
  const { data: who } = await asUser.auth.getUser();
  const user = who?.user;
  if (!user) return json({ kind: 'sign_in' }, 401);

  let body: { mode?: unknown; messages?: unknown; text?: unknown };
  try {
    body = await req.json();
  } catch {
    return json({ kind: 'failed' }, 400);
  }
  const mode = body.mode === 'card' ? 'card' : body.mode === 'act' ? 'act' : 'chat';
  const turns: Turn[] =
    mode === 'card'
      ? [{ role: 'user', content: String(body.text ?? '').slice(0, 1200) }]
      : (Array.isArray(body.messages) ? body.messages : [])
          .filter((t): t is Turn => !!t && (t.role === 'user' || t.role === 'assistant') && typeof t.content === 'string')
          .slice(-12)
          .map((t) => ({ role: t.role, content: t.content.slice(0, 1200) }));
  const last = [...turns].reverse().find((t) => t.role === 'user')?.content ?? '';
  if (!last.trim()) return json({ kind: 'failed' }, 400);

  const admin = service ? createClient(url, service, { auth: { persistSession: false } }) : null;
  const log = async (outcome: string) => {
    if (admin) await admin.from('assistant_log').insert({ person_id: user.id, mode, outcome });
  };

  // the crisis screen, before anything else: before the model is even set up, before the consent and the cap (AI-15)
  const early = earlyAnswer(last, !!key && !!admin);
  if (early?.kind === 'screen') {
    await log('screened');
    return json(early);
  }
  if (early?.kind === 'not_ready' || !admin) return json({ kind: 'not_ready' }, 503);

  const { data: p } = await admin
    .from('profiles')
    .select('first_name, age_band, parent_consent')
    .eq('id', user.id)
    .single();
  const { count: agreed } = await admin
    .from('consents')
    .select('*', { count: 'exact', head: true })
    .eq('user_id', user.id)
    .eq('purpose', 'care')
    .is('withdrawn_at', null);
  if (!agreed) return json({ kind: 'consent_needed' }, 403);
  const teen = p?.age_band !== '18+';
  // a teen chats only after a parent's yes; the emergency card works from day one
  if (mode !== 'card' && teen && p?.parent_consent !== 'granted') return json({ kind: 'needs_parent' }, 403);

  const since = new Date(Date.now() - 3600_000).toISOString();
  const { count: recent } = await admin
    .from('assistant_log')
    .select('*', { count: 'exact', head: true })
    .eq('person_id', user.id)
    .gte('at', since);
  if ((recent ?? 0) >= PER_HOUR) {
    await log('slow_down');
    return json({ kind: 'slow_down' }, 429);
  }

  try {
    if (mode === 'card') {
      const card = readCard(await complete(cardPrompt(), turns, true), last);
      await log('card');
      return json({ kind: 'card', card });
    }
    if (mode === 'act') {
      // the facts they saved go with what they ask, only while they let it (AI-02); nothing else from their account
      const { data: s } = await admin.from('ai_settings').select('use_memory').eq('user_id', user.id).maybeSingle();
      const { data: mem } = s?.use_memory === false
        ? { data: [] }
        : await admin.from('ai_memory').select('text').eq('user_id', user.id).order('created_at').limit(50);
      const now = new Date(Date.now() + 5.5 * 3600_000); // India time, as a UTC date
      const todayIst = now.toISOString().slice(0, 10);
      const todayLine = `${now.toLocaleDateString('en-IN', { weekday: 'long', timeZone: 'UTC' })} ${todayIst}`;
      const plan = readPlan(
        await complete(actPrompt({ first: p?.first_name ?? '', teen }, (mem ?? []).map((r) => String(r.text)), todayLine), turns, true),
        last,
        todayIst,
      );
      if (!plan) {
        await log('failed');
        return json({ kind: 'failed' }, 502);
      }
      await log('plan');
      return json({ kind: 'plan', plan });
    }
    const { reply, replaced } = checkReply(
      await complete(chatPrompt({ first: p?.first_name ?? '', teen }), turns, false),
    );
    await log(replaced ? 'replaced' : 'reply');
    return json({ kind: 'reply', reply });
  } catch {
    await log('failed');
    return json({ kind: 'failed' }, 502);
  }
});
