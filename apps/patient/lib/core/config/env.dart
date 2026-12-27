/// Public configuration. The Supabase URL and publishable key are public by design (row-level
/// security protects the data); every secret lives in Supabase secrets, never in the app.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://yljfnbudjdijwjshqaba.supabase.co',
  );
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_pGrEpGT8AXMufKOXy9HunQ_en7KRst8',
  );

  /// Google sign-in's OAuth client IDs. Public by design (they name the app to Google; they aren't secrets), set at
  /// build time (`--dart-define`, or CI's repository variables). Empty until the founder makes them: the Google button
  /// then says it switches on soon. The web client's secret goes only in Supabase, never here.
  static const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
}
