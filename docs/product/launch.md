# Launch: what's left, and who does it (2026-12-27)

The app's core runs on the live server: getting in, Today, finding and booking a doctor, the visit day, the
prescription, medicines, records, fam and her space. About 303 of 477 screens are live; about 174 are not (80 can be
connected in code, 40 of them Pro's specialty tools; about 95 wait on payments, video, push, ABHA, the private AI, maps,
Health Connect, a lawyer or a decision). **None of those 174 blocks a first test launch. These do, and only the founder
can do them.**

The realistic launch today: **Android, Play Console internal testing** (up to 100 testers by email, no review wait).
A personal developer account made after 13 Nov 2023 must run a closed test with 12 testers for 14 days before
production; a company account doesn't. iPhone needs an Apple Developer account.

## 1. People must be able to sign in (blocker)

Today only the three Supabase test numbers sign in: SMS to Indian numbers needs DLT registration (entity, sender ID,
template), which takes days. Choose one:

- **Google sign-in (fastest; the app is ready for it).** In Google Cloud → APIs & Services:
  1. OAuth consent screen: External, app name ApneDoctors, the scopes `email`, `profile`, `openid` only (they need no
     Google review), then Publish.
  2. Credentials → Create OAuth client ID, three times: **Web application** (no redirect needed for the app);
     **Android** (package `app.apnedoctors`, the SHA-1 of the upload key from step 2, and later a second Android client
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

Create the app (package `app.apnedoctors`), then Testing → Internal testing → upload the .aab, add testers' emails.
Play asks for: a **privacy policy URL**, a **web page to ask for account deletion**, the **data safety form**, the
**health apps declaration**, content rating and target audience (the app is for 13+; teens need a parent's yes in the
app).

**The two pages are written** (`docs/legal/privacy.html` and `docs/legal/delete-account.html`, from the app's own notice;
a test fails if they ever differ from it). To put them online for free: GitHub → the repository's Settings → Pages →
Deploy from a branch → `flutter-v1`, folder `/docs`. They are then
`https://dev-faldu.github.io/apnedoctors_app/legal/privacy.html` and
`https://dev-faldu.github.io/apnedoctors_app/legal/delete-account.html`. Fill the blanks first (step 6): Play turns
down a policy with "[NAME]" in it.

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

## 6. Legal blanks

The privacy notice still needs the company name, its city and state, and the grievance officer's name and email (DPDP).
Send them and the notice gets its next version (with Google on, it also says that a Google account's email is kept);
everyone agrees to it again on their next open, and the web pages are written again from it.
