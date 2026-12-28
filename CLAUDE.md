# ApneDoctors: engineering guide

ApneDoctors is a complete care app for India: feel unwell → find a doctor → book → pay → consult →
medicines, lab tests, admission → records → follow-up, for yourself and your family. Built on ABDM
(ABHA, HFR, HPR, consent). Always write the name as **ApneDoctors**. English only for now.

## Read first, every session

**The plan: [`docs/product/plan/every-screen.md`](docs/product/plan/every-screen.md)**, the founder's 412 screens across
five apps and the intelligence in each one. Build only what it says, in its order. Where anything built differs, the
plan wins.

@docs/product/memory.md

- Edge cases with IDs: [`docs/product/edge-cases.md`](docs/product/edge-cases.md). A feature is done only
  when its cases are handled and tested. Name case IDs in tests and commits (`EC-LAUNCH-07`).
- Screens and what's built: [`docs/product/screen-map.md`](docs/product/screen-map.md).
- When a decision changes, update `memory.md` in the same commit.

## Repo map

| Path | What lives there |
|---|---|
| `apps/patient/` | The patient app (Flutter, iOS + Android). How to run and test: [`apps/patient/CLAUDE.md`](apps/patient/CLAUDE.md). |
| `supabase/` | Database: `migrations/` (append-only), `deploy.py` (applies them to the live project), `tests/`; edge functions in `functions/` (Deno, tests beside the code: `deno test --allow-env --allow-read supabase/functions`): `verify-woman` (Aadhaar offline check), `ask` (the assistant: crisis screen first, replies checked; Claude through Anthropic's SDK only for a paid plan within its limits (`ai_allowance`, `ai_record_use`; the model per plan and the limits in `private.app_config` key `ai`), the key in the `ANTHROPIC_API_KEY` secret, refusals routed to fallbacks and never shown), `erase-accounts` (the daily erase: a due person's partner documents through the Storage API, then the account; called by pg_cron, verify_jwt off), `bridge-ingest` (a paired box's results, checked by its Ed25519 signature; verify_jwt off), shared screens in `_shared/`. |
| `bridge/` | The bridge (Python): the box beside a lab's or clinic's machines, ASTM, HL7 over MLLP and DICOM in, signed to `bridge-ingest`. Tests against simulators: `python3 -m unittest discover -s bridge/tests`. |
| `docs/design/porcelain/` | **Porcelain**, the look of every app: the design system (`system/`) and the drawn boards (`canvas/`, HTML that animates). The source of truth for look and motion. `docs/design/kalighat-pop/` is the old look, kept for history. |
| `docs/product/` | Memory, edge cases, screen map. |
| `site/` | The website, apnedoctors.in: the privacy notice, the Terms of use and the account-deletion page Google Play links to, and a front page, every file written by the app's own code (`WebPages`, checked by `test/legal`). apnedoctors.in itself is the Next.js website on Vercel (`Dev-Faldu/apnedoctors-website`); these pages go into its `public/`. |
| `docs/store/` | Google Play's graphics: the icon, the feature graphic and the phone screenshots. |
| `docs/legal/` | The law, checked: `india-compliance.md` (every Indian law and store policy that applies, what's met, what isn't, what a lawyer must read), `incident-response.md` (a breach, a government order, a child at risk). Not legal advice. |

The legacy Expo app and the old Supabase project live in `Dev-Faldu/apnedoctors-app`. Don't change them.

## Rules

**The whole app is one AI agent, like Claude Duet (founder, 2026-12-16: the most important rule).** It comes to you
first, keeps work moving while you're away, tells you what needs you and when, and waits for your yes before what
matters. Every screen gets its agent layer: before you ask, while you're away, your yes, you can see it, it remembers
([`deep/00-the-engine.md`](docs/product/plan/deep/00-the-engine.md) section 0, in full depth
[`deep/19-the-agent.md`](docs/product/plan/deep/19-the-agent.md): open loops, signals, skills, jobs, agents talking to
agents, care threads, risk tiers). It looks like an AI company in 2026, never a hospital portal.

**Design ("Porcelain", approved by the founder 2026-12-01; replaces Kalighat pop and the soft-white system)**
- The system: [`docs/design/porcelain/system/`](docs/design/porcelain/system/README.md) (README first, then roles,
  motion, icons, screens, Flutter, and 6a–6f: how each of the 412 screens looks and moves). The drawn boards:
  [`docs/design/porcelain/canvas/`](docs/design/porcelain/canvas/) (build those exactly). Live sources: the design
  system https://claude.ai/artifact/1hkKMzzKtRUsHKZhhjqurv and the canvas https://claude.ai/artifact/8ZUf4YVswqNfx47X3FdGLq.
- Colours, type, spacing, radii and shadows only from the tokens generated from `tokens.json` (day and night). No ad-hoc
  values.
- Pure white ground; floating cards with a hairline; ink capsule buttons (vermilion only for the a, the Now dot and the
  new dot); at most three pastel touches above the fold; Plus Jakarta Sans; riso icons (ink line, a pastel print offset);
  20 px side margins; body text 16 px or larger (tab labels 11 px are the one exception); WCAG AA by day and night;
  reduced motion stops everything.
- No plain emoji, no static screens, no Instagram or Snapchat patterns, one idea per screen.
- Check every screen at 360×640 and 390×844, text at 100% and 200%.

**Health and safety (non-negotiable)**
- The app never diagnoses, names conditions, or suggests or doses medicines to patients. Only verified doctors do.
- For verified doctors only (founder, 2026-12-23), the AI may suggest what to consider, each line with its source; the
  doctor decides and types any dose; never shown to patients; test accounts only until a lawyer and a doctors' panel
  sign it off ([`deep/20`](docs/product/plan/deep/20-network-machines-ai.md) section 4).
- Patients never talk to other patients, in any form. Nothing about a patient moves between people without the
  patient's yes.
- Crisis and emergency messages are screened before any reply and routed to Tele-MANAS 14416 and 112.
  Abuse goes to 1098 / 181, sextortion to 1930.
- No calorie counting, weight targets or restriction language. No made-up numbers or fake urgency.
- Ages 13+. 13–17 need verified parental consent (DPDP) before chat, public posts or medicines.

**Data and security**
- Deploys (founder, 2026-12-23): a migration or server function is deployed once its tests pass, and said in the update.
- Supabase: row-level security on every table; clients call security-definer functions that check the
  rules first. Internal functions are revoked from public/anon/authenticated, granted to service_role only.
- Migrations are append-only. Never edit one that has shipped.
- Never commit secrets or tokens. The Supabase URL and publishable key are public by design.

**Code**
- Every change comes with tests; `flutter analyze` clean; goldens for every screen at 360×640 and 390×844.
- Copy is short, friendly and accurate. Errors tell people what to do next.

## Database (Supabase project `yljfnbudjdijwjshqaba`, ap-south-1)

```bash
docker run -d --name adpg -e POSTGRES_PASSWORD=postgres -p 54322:5432 supabase/postgres:17.6.1.054
python3 -m unittest discover -s supabase/tests -v          # every migration, as the real roles
SUPABASE_ACCESS_TOKEN=<token> python3 supabase/deploy.py    # apply new migrations to the live project
SUPABASE_ACCESS_TOKEN=<token> python3 supabase/tests/live_check.py
```

In the "ApneDoctors" cloud environment the token is a network secret: use `SUPABASE_ACCESS_TOKEN=proxy-injected`.
Never edit a shipped migration; add a new one. Every new table: RLS on, explicit grants, tests in
`supabase/tests/test_database.py`, and a line in `live_check.py` when it changes what the public can do.

## Git
- This repo: `Dev-Faldu/apnedoctors_app`. Work happens on `flutter-v1` until the founder says otherwise.
- Before pushing, check `git remote -v` points at `https://github.com/Dev-Faldu/apnedoctors_app`.
