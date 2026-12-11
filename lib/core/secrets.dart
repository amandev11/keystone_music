/// Secure configuration loader.
/// Secrets are loaded from environment variables (via --dart-define at compile time).
class Secrets {
  Secrets._();

  /// Google API key for BotGuard PO token service.
  static const poTokenApiKey = String.fromEnvironment('PO_TOKEN_API_KEY');

  /// BotGuard request key for PO token generation.
  static const poTokenRequestKey = String.fromEnvironment(
    'PO_TOKEN_REQUEST_KEY',
  );

  /// 3DES key for JioSaavn URL decryption (8 bytes, repeated 3x for 3DES).
  static const jiosaavnDesKey = String.fromEnvironment('JIOSAAVN_DES_KEY');

  static List<String> get missingPoTokenKeys => [
    if (poTokenApiKey.isEmpty) 'PO_TOKEN_API_KEY',
    if (poTokenRequestKey.isEmpty) 'PO_TOKEN_REQUEST_KEY',
  ];
}