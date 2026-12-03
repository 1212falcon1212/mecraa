/// Build-time configuration, supplied with `--dart-define`.
abstract final class Env {
  /// Base URL of the Mecraa API.
  ///
  /// The default targets the API on the development machine, which the iOS
  /// simulator reaches via localhost. On the Android emulator pass
  /// `--dart-define=API_BASE_URL=http://10.0.2.2:3100`.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3100',
  );
}
