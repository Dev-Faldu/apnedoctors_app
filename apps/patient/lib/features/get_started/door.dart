/// Which door someone came in by: Get started (a new account may be made), Sign in (never; GI-34), or For doctors
/// (a partner's number: a new account may be made, and after the code comes the application, PR2).
enum Door {
  getStarted,
  signIn,
  partner;

  /// Whether asking for a code may create an account.
  bool get creates => this != Door.signIn;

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
