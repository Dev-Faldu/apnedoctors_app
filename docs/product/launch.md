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

- **Google sign-in (fastest).** In Google Cloud → APIs & Services → Credentials, make an OAuth **Web client** and an
  **Android client** (package `app.apnedoctors`, the SHA-1 of the upload key from step 2, and later the SHA-1 Play shows
  under App signing). Put the Web client's ID and secret in Supabase → Authentication → Providers → Google yourself (the
  secret never goes in chat). Send the two client IDs (they aren't secret). Then the app's Google button is built and
  tested. Note: team invites (partners, hospitals) work by phone number, so staff still need a phone sign-in.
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
Play asks for: a **privacy policy URL**, a **web page to ask for account deletion** (the app deletes accounts in Profile
already; Play also needs a page), the **data safety form**, the **health apps declaration**, content rating and target
audience (the app is for 13+; teens need a parent's yes in the app).

## 4. Doctors (blocker for booking)

0 verified doctors are live, so booking says "No doctors here yet". Add yourself (and a second person) as reviewers in
the Supabase SQL editor:

```sql
insert into private.reviewers (user_id) select id from auth.users where phone = '91XXXXXXXXXX';
```

Doctors apply in the app (Join here → I'm a doctor); you approve them in Profile → For the team → Review partners.

## 5. The assistant

It runs on NVIDIA's free trial, which isn't for real people's health questions. For launch either switch it off
(remove the `AI_API_KEY` secret in Supabase → Edge Functions; the crisis screen still answers with 14416 and 112) or move
it to a paid private endpoint.

## 6. Legal blanks

The privacy notice still needs the company name, its city and state, and the grievance officer's name and email (DPDP).
Send them and the notice gets its next version; everyone agrees to it again on their next open.
