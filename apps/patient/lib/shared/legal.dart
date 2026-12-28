/// Who runs ApneDoctors and who answers for it (founder, 2026-12-28: as an individual, until the company is registered;
/// then the notice gets its next version with the company's name).
abstract final class Legal {
  static const runBy = 'Dev Faldu';
  static const place = 'Rajkot, Gujarat, India';
  static const grievanceOfficer = 'Dev Faldu';
  static const grievanceEmail = 'dev.faldu@apnedoctors.in';

  /// The email on screen: it may break only after the @ (a zero-width space), never inside a word at large text.
  static const grievanceEmailShown = 'dev.faldu@\u200Bapnedoctors.in';
}
