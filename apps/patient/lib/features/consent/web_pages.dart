import '../../shared/legal.dart';
import 'consent.dart';
import 'terms.dart';

/// The website's pages (apnedoctors.in: the front page, the privacy policy and the page to ask for an account's
/// deletion that Google Play links to), written from the app's own words so the web and the app never say different
/// things. `test/legal/legal_pages_test.dart` fails when `site/` differs from what's here; `UPDATE_LEGAL=true` writes it
/// again. Who runs it and who to write to come from `Legal`; a blank in [square brackets] would show marked.
abstract final class WebPages {
  static String privacy() {
    final b = StringBuffer()
      ..writeln(
        _head(
          'Privacy notice · ApneDoctors',
          'How ApneDoctors keeps, uses and protects your information, and how to use your rights.',
        ),
      )
      ..writeln('<h1>Privacy notice</h1>')
      ..writeln('<p class="meta">${_esc(Notice.meta)} · ${_esc(Notice.version)}</p>')
      ..writeln('<p>This is the notice people read and agree to in the ApneDoctors app, word for word.</p>');
    for (final s in Notice.sections) {
      b.writeln('<h2>${_esc(s.heading)}</h2>');
      if (s.text.isNotEmpty) b.writeln('<p>${_blanks(s.text)}</p>');
      if (s.points.isNotEmpty) {
        b.writeln('<ul>');
        for (final p in s.points) {
          b.writeln('  <li>${_blanks(p)}</li>');
        }
        b.writeln('</ul>');
      }
    }
    b
      ..writeln('<h2>Deleting your account</h2>')
      ..writeln('<p><a href="delete-account.html">How to delete your account and what is erased</a>.</p>')
      ..writeln(_foot);
    return b.toString();
  }

  static String terms() {
    final b = StringBuffer()
      ..writeln(
        _head('Terms of use · ApneDoctors', 'The terms for using ApneDoctors, for patients, doctors and partners.'),
      )
      ..writeln('<h1>Terms of use</h1>')
      ..writeln('<p class="meta">${_esc(Terms.meta)} · ${_esc(Terms.version)}</p>')
      ..writeln('<p>These are the terms people see in the ApneDoctors app, word for word.</p>');
    for (final s in Terms.sections) {
      b.writeln('<h2>${_esc(s.heading)}</h2>');
      if (s.text.isNotEmpty) b.writeln('<p>${_blanks(s.text)}</p>');
      if (s.points.isNotEmpty) {
        b.writeln('<ul>');
        for (final p in s.points) {
          b.writeln('  <li>${_blanks(p)}</li>');
        }
        b.writeln('</ul>');
      }
    }
    b
      ..writeln('<p><a href="privacy.html">Read the privacy notice</a>.</p>')
      ..writeln(_foot);
    return b.toString();
  }

  static String deleteAccount() {
    final b = StringBuffer()
      ..writeln(
        _head(
          'Delete your ApneDoctors account',
          'How to delete your ApneDoctors account, and what happens to your information.',
        ),
      )
      ..writeln('<h1>Delete your ApneDoctors account</h1>')
      ..writeln('<p class="meta">ApneDoctors, run by ${_esc(Legal.runBy)}, ${_esc(Legal.place)}</p>')
      ..writeln('<h2>In the app</h2>')
      ..writeln('<ol>')
      ..writeln('  <li>Open ApneDoctors and tap your photo on Today.</li>')
      ..writeln('  <li>Tap <strong>Export and delete</strong>. You can download a copy of everything first.</li>')
      ..writeln('  <li>Tap <strong>Delete my account</strong> and type DELETE to confirm.</li>')
      ..writeln('</ol>')
      ..writeln('<h2>Without the app</h2>')
      ..writeln(
        '<p>Write to our grievance officer, ${_esc(Legal.grievanceOfficer)}, at ${_mail(Legal.grievanceEmail)}, from the email or with the '
        'phone number your account uses, and say you want it deleted. We reply to check it’s your account before '
        'anything is deleted, and answer within 90 days, as the law asks.</p>',
      )
      ..writeln('<h2>What happens</h2>')
      ..writeln('<ul>')
      ..writeln('  <li>From the moment you ask, your account is locked and nothing about you is used.</li>')
      ..writeln(
        '  <li>Everything in your account is erased 30 days later: your details, visits, prescriptions and '
        'medicines, your records and their photos, your space, your family links and messages. Sign in before then '
        'to keep it.</li>',
      )
      ..writeln(
        '  <li>Kept only where a law makes a hospital, pharmacy or scan centre keep its own record (for example a '
        'pharmacy’s Schedule H1 register for 3 years, or a scan centre’s Form F for 2 years). Those stay with them, '
        'not in ApneDoctors.</li>',
      )
      ..writeln(
        '  <li>What you gave to sign up (your phone number, email and name) is kept for 180 days after your account '
        'goes, locked away and used for nothing else, because the IT Rules, 2021 ask for it; then it is erased.</li>',
      )
      ..writeln('</ul>')
      ..writeln('<p><a href="privacy.html">Read the privacy notice</a>.</p>')
      ..writeln(_foot);
    return b.toString();
  }

  /// The site's front page (apnedoctors.in): the store listing's own words, the two pages Play links to, and help in
  /// a crisis. Nothing on it is a claim the app doesn't keep.
  static String home() {
    final b = StringBuffer()
      ..writeln(
        _head(
          'ApneDoctors',
          'Find a verified doctor, book a token and keep your care in one place, for you and your family.',
        ),
      )
      ..writeln('<h1>ApneDoctors</h1>')
      ..writeln('<p class="meta">Health that feels like home.</p>')
      ..writeln('<p>ApneDoctors keeps your care in one place, for you and your family.</p>')
      ..writeln('<ul>')
      ..writeln('  <li>Find a doctor near you and book a token. Follow your place in the queue on the day.</li>')
      ..writeln(
        '  <li>Your prescription arrives in the app, in your doctor’s words, and becomes your day: each medicine at '
        'its time, with reminders that never name a medicine on the lock screen.</li>',
      )
      ..writeln('  <li>Keep your reports and papers as they’re printed, with your vaccines and readings.</li>')
      ..writeln('  <li>Fam: the people you choose see only what you allow, and you see who looked.</li>')
      ..writeln('  <li>SOS: 112 is always one tap away, with your medical ID.</li>')
      ..writeln('</ul>')
      ..writeln('<p>ApneDoctors never diagnoses or suggests medicines. Only verified doctors do.</p>')
      ..writeln('<h2>In a crisis</h2>')
      ..writeln('<p>Call 112. To talk to someone, Tele-MANAS on 14416, any time.</p>')
      ..writeln('<h2>Your data</h2>')
      ..writeln('<ul>')
      ..writeln('  <li><a href="terms.html">Terms of use</a></li>')
      ..writeln('  <li><a href="privacy.html">Privacy notice</a></li>')
      ..writeln('  <li><a href="delete-account.html">Delete your account</a></li>')
      ..writeln('</ul>')
      ..writeln('<h2>Contact</h2>')
      ..writeln('<p>ApneDoctors, run by ${_esc(Legal.runBy)}, ${_esc(Legal.place)}. ')
      ..writeln('Write to ${_mail(Legal.grievanceEmail)}.</p>')
      ..writeln(_foot);
    return b.toString();
  }

  static String _head(String title, String description) =>
      '''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${_esc(title)}</title>
<meta name="description" content="${_esc(description)}">
<style>
  body { margin: 0; background: #ffffff; color: #17161a; font: 17px/1.6 -apple-system, "Segoe UI", Roboto, sans-serif; }
  main { max-width: 640px; margin: 0 auto; padding: 32px 20px 64px; }
  h1 { font-size: 32px; line-height: 1.2; margin: 0 0 8px; }
  h2 { font-size: 20px; margin: 32px 0 8px; }
  .meta { color: #5c5a63; margin: 0 0 24px; }
  mark { background: #fde7d9; color: #17161a; padding: 0 4px; border-radius: 4px; }
  a { color: #17161a; }
  @media (prefers-color-scheme: dark) {
    body { background: #0e0e10; color: #f2f1f4; }
    .meta { color: #a9a7b0; }
    a { color: #f2f1f4; }
  }
</style>
</head>
<body>
<main>''';

  static const _foot = '</main>\n</body>\n</html>';

  static String _esc(String s) => s
      .replaceAll('\u200B', '')
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  static String _mail(String email) => '<a href="mailto:${_esc(email)}">${_esc(email)}</a>';

  /// A blank the founder fills is marked, never shown as if it were real.
  static String _blanks(String s) => _esc(s).replaceAllMapped(RegExp(r'\[[A-Z ,]+\]'), (m) => '<mark>${m[0]}</mark>');
}
