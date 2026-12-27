/// Which door someone came in by: Get started, Sign in, or For doctors (a partner's number: after the code comes the
/// application, PR2). Every door sends a code to any number, and a number with no account gets one (G6, founder
/// 2026-12-27): Sign in then offers setup once the code proves the number is theirs, never before (G6-01).
enum Door {
  getStarted,
  signIn,
  partner;

  String get wire => switch (this) {
    Door.signIn => 'sign_in',
    Door.partner => 'partner',
    Door.getStarted => 'get_started',
  };
  static Door fromWire(Object? raw) => switch (raw) {
    'sign_in' => Door.signIn,
    'partner' => Door.partner,
    _ => Door.getStarted,
  };
}
