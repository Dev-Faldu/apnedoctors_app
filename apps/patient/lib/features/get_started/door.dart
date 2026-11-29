/// Which door someone came in by: Get started (a new account may be made) or Sign in (never; GI-34).
enum Door {
  getStarted,
  signIn;

  /// Whether asking for a code may create an account.
  bool get creates => this == Door.getStarted;

  String get wire => this == Door.signIn ? 'sign_in' : 'get_started';
  static Door fromWire(Object? raw) => raw == 'sign_in' ? Door.signIn : Door.getStarted;
}
