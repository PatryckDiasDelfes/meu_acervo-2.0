abstract final class AppConfig {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  static const String authRecoveryRedirect = String.fromEnvironment(
    'AUTH_RECOVERY_REDIRECT',
  );
  static const String authGoogleRedirect = String.fromEnvironment(
    'AUTH_GOOGLE_REDIRECT',
    defaultValue: 'app.meuacervo://auth/callback',
  );

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty &&
      supabasePublishableKey.isNotEmpty &&
      apiBaseUrl.isNotEmpty;
}
