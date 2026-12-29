# Launch: what's left, and who does it (2026-12-28)

The app's core runs on the live server: getting in, Today, finding and booking a doctor, the visit day, the
prescription, medicines, records, fam and her space. About 303 of 477 screens are live; about 174 are not (80 can be
connected in code, 40 of them Pro's specialty tools; about 95 wait on payments, video, push, ABHA, the private AI, maps,
Health Connect, a lawyer or a decision). **None of those 174 blocks a first test launch. These do, and only the founder
can do them.**

The realistic launch today: **Android, Play Console internal testing** (up to 100 testers by email, no review wait).
A personal developer account made after 13 Nov 2023 must run a closed test with 12 testers for 14 days before
production; a company account doesn't. iPhone needs an Apple Developer account.

**Which Google account (founder, 2026-12-28: "Android Developer Console (Limited Distribution)", the free tier).** Said
honestly: a limited distribution account is free and needs no government ID, but **it can't publish on Google Play**; it
shares an app with a small number of devices whose owners authorise it (Google's pages say 20 in one place and 50 in
another), by a QR code or a link. Google says the plan can't be changed once the account exists, and that a package
name moves to another account only by transfer. So:

- **To be on Google Play** (anyone in India can install it): a Google Play Console account, US$25 once. Then steps 2
  and 3 below. Don't register `app.apnedoctors` on the limited account first if Play is the goal.
- **To release it to anyone, free (2026-12-29: "i dont have money"):** Android only, as a direct download.
  1. The upload key (step 2): made on your own computer, four secrets on GitHub. It must come first: a phone updates
     an app only from the same key, and Google sign-in on Android is tied to that key's SHA-1.
  2. Google sign-in (step 1), with that SHA-1: free, and without it nobody but the three test numbers can sign in.
  3. On GitHub: Actions → Android → Run workflow → Run. That one click builds the APK signed with the upload key and
     publishes it as a GitHub Release (v0.1.<run number>) at one link that always gives the newest:
     `https://github.com/Dev-Faldu/apnedoctors_app/releases/latest/download/ApneDoctors.apk`. A `v*` tag does the same.
     Without the key it publishes nothing and says why.
  4. Nothing else: **https://apnedoctors.in/download/** (live since 2026-12-29) shows the Download button by itself
     once a release exists, and says "opens soon" until then.
  5. Not blocking the first release, later (step 5): deploy `ask` and `erase-accounts`. The released app already
     sends nothing to the assistant without a paid plan (AIG), and nobody has a short to erase yet.

  Said honestly: people must allow "install unknown apps" for their browser, and Play Protect may warn about an app
  from outside Play. Google's page names Brazil, Indonesia, Singapore and Thailand as the first countries where an
  app's package must be registered to install; India isn't named there yet, so a direct install works here today.
  iPhone has no free route: the App Store needs an Apple Developer account (US$99 a year).

## 1. People must be able to sign in (blocker)

Today only the three Supabase test numbers sign in: SMS to Indian numbers needs DLT registration (entity, sender ID,
template), which takes days. Choose one:

- **Google sign-in (fastest; the app is ready for it).** In Google Cloud → APIs & Services:
  1. OAuth consent screen: External, app name ApneDoctors, the scopes `email`, `profile`, `openid` only (they need no
     Google review), then Publish.
  2. Credentials → Create OAuth client ID, three times: **Web application** (no redirect needed for the app);
     **Android** (package `app.apnedoctors`, the SHA-1 of the upload key from step 2, made 2026-12-29: `B8:E0:8C:59:C9:46:E5:EE:3F:76:64:1A:8B:A0:F9:3F:11:FB:09:12`, and later a second Android client
     with the SHA-1 Play shows under App integrity → App signing); **iOS** (bundle ID `app.apnedoctors`) only when the
     iPhone app comes.
  3. Supabase → Authentication → Sign In / Providers → Google: turn it on, paste the **Web** client's ID and secret
     yourself (the secret never goes in chat or the repo), and under Client IDs add the Web ID (and the iOS ID later,
     with "Skip nonce check" on for iPhone).
  4. GitHub → Settings → Secrets and variables → Actions → **Variables**: `GOOGLE_WEB_CLIENT_ID` (and later
     `GOOGLE_IOS_CLIENT_ID`). The next build's Continue with Google signs in; until then it says it switches on soon.
  - Said honestly: a Google account and a phone number are two accounts (Sign in says so). A parent answers a teen's
    request by signing in with the phone number the teen typed, partners' teams join by phone, and an ambulance crew
    can't call someone who has no number on their account. The iPhone also needs the iOS client's reversed ID as a URL
    type in `ios/Runner/Info.plist` (added once the ID exists).
- **SMS with a provider.** Supabase supports Twilio, MessageBird, Vonage and Textlocal. Check with the provider whether
  they send OTPs in India on their own registered templates (some say they do); otherwise DLT first. Paid per code.

## 2. The Play upload key (blocker for Play)

On your own computer (keep the file and the passwords safe; never send them in chat):

```bash
keytool -genkey -v -keystore apnedoctors-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

```bash
base64 -w0 apnedoctors-upload.jks > apnedoctors-upload.b64
```

Add four repository secrets (GitHub → Settings → Secrets and variables → Actions): `ANDROID_KEYSTORE_BASE64` (the
.b64 file's contents), `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS` (`upload`), `ANDROID_KEY_PASSWORD`. The next push
builds **ApneDoctors-play-….aab** (Actions → Android → the run → Artifacts). Turn on Play App Signing when asked.

## 3. Play Console (blocker for Play)

**First, the account type (checked 2026-12-28).** Google's own pages disagree: its policy summaries say developers of
health apps should register as an **organisation** (which needs a D-U-N-S number, and so a registered business: a sole
proprietorship with Udyam and GST, or a company), while its account-type page lists only government apps. Confirm with
Play Console help before paying the US$25, because an account's type can't be changed later. `docs/legal/
india-compliance.md` has the sources and everything else the law asks before publishing.

Create the app (package `app.apnedoctors`), then Testing → Internal testing → upload the .aab, add testers' emails.
Play asks for: a **privacy policy URL**, a **web page to ask for account deletion**, the **data safety form**, the
**health apps declaration**, content rating and target audience (the app is for 13+; teens need a parent's yes in the
app).

**The pages are live (2026-12-29).** `site/` holds a front page, the privacy notice, the Terms of use and the
deletion page, all from the app's own words (a test fails if they ever differ). apnedoctors.in is the website on Vercel
(the Next.js project "apnedoctors", from `Dev-Faldu/apnedoctors-website`, deployed from its `admin-dashboard` branch).
The three pages sit in that website's `public/` as they are, and Vercel serves them at:

- Privacy policy: `https://apnedoctors.in/privacy/`
- Account deletion: `https://apnedoctors.in/delete-account/`
- Terms of use: `https://apnedoctors.in/terms` (the IT Rules ask that the user agreement be published too)

Each `.html` address redirects to these (the website's `vercel.json`). When the notice changes, write `site/` again
(`flutter test --dart-define=UPDATE_LEGAL=true test/legal`), copy the three files into the website's `public/` and
deploy. When the website is rebuilt for the apps (founder, 2026-12-28: after the app), these paths stay, so Play's
links never change.

**The store graphics are made** (`docs/store/`): `icon-512.png` (512 × 512), `feature-graphic.png` (1024 × 500, drawn
by `apps/patient/tool/store/store_art.js`) and seven phone screenshots (1080 × 1920) in `docs/store/screenshots/`: the
app's own screens with its sample people, chosen so each shows something the real app does today (no real hospital,
lab or a feature still to come).

The store listing, data safety and health declaration answers are drafted in [`play-console.md`](play-console.md).

## 4. Doctors (blocker for booking)

0 verified doctors are live, so booking says "No doctors here yet". Add yourself (and a second person) as reviewers in
the Supabase SQL editor:

```sql
insert into private.reviewers (user_id) select id from auth.users where phone = '91XXXXXXXXXX';
```

Doctors apply in the app (Join here → I'm a doctor); you approve them in Profile → For the team → Review partners.

## 5. The assistant

It moves from NVIDIA's free trial to Claude through Anthropic's paid API (the code is written and tested; founder,
2026-12-27). Two steps are yours: create an API key in the Claude Console (platform.claude.com, a paid account) and save
it in Supabase → Edge Functions → Secrets as `ANTHROPIC_API_KEY`; then say yes to deploying `ask`. Until then the live
function still runs on NVIDIA's trial. Once Claude is live, remove the old `AI_API_KEY` secret. The default model,
Claude Opus 5.6, needs your Anthropic organization to keep data for 30 days (not zero retention). The assistant answers
only people with a paid plan, within limits like Anthropic's (a 5-hour window and a week), so it costs nothing until
someone pays; which model each plan gets and AI's share of each plan's money are set by SQL in `private.app_config` (key
`ai`; memory.md's newest section has the numbers).

**Deploy both functions from your computer** (auto mode blocks it from the cloud session). From the repo's folder, after
`npx supabase login`: `npx supabase functions deploy ask --use-api --remote=yljfnbudjdijwjshqaba`, then
`npx supabase functions deploy erase-accounts --use-api --no-verify-jwt --remote=yljfnbudjdijwjshqaba`. The plan-gated
`ask` is safe before the Anthropic key is saved: nobody has a plan, so nothing typed reaches any model.

## 6. Legal details (done, 2026-12-28)

The founder, as an individual: **Dev Faldu, Rajkot, Gujarat, India; grievance officer Dev Faldu,
dev.faldu@apnedoctors.in**. The notice is version 4 (`privacy-v4-2026-12-28`): who runs it, the Google account's
email and name when someone signs in with Google, his space gone. No real person had agreed to version 3, so nobody is
asked again; said honestly, the app doesn't yet ask again when the notice changes (build that before the next change
after launch). When the company is registered, its name comes in version 5.

**The legal pass (2026-12-28):** Terms of use (version 1) in the app and on the web; the notice says where data is kept,
who helps us, how to use your rights in the app and what happens after a breach; sign-up details kept 180 days after an
account goes (IT Rules 3(1)(h)); nothing typed reaches the assistant without a paid plan, checked on the phone first.
What the law still asks of you before publishing, and what a lawyer should read, is in
[`docs/legal/india-compliance.md`](../legal/india-compliance.md); what to do on a breach, a government order or a child at
risk is [`docs/legal/incident-response.md`](../legal/incident-response.md).
