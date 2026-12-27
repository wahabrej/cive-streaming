abstract final class ApiConstants {
  // Android emulators reach the host Mac through 10.0.2.2. On a physical
  // device, pass the Mac's current LAN IPv4 address with --dart-define.
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8001/api/v1',
  );
  static const wsBaseUrl = String.fromEnvironment(
    'WS_BASE_URL',
    defaultValue: 'ws://10.0.2.2:8001',
  );
  static const liveKitUrl = String.fromEnvironment(
    'LIVEKIT_URL',
    defaultValue: 'ws://10.0.2.2:7880',
  );
}
