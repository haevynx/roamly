enum AppFlavor { dev, staging, prod }

class EnvConfig {
  const EnvConfig({
    required this.flavor,
    required this.apiBaseUrl,
    required this.pmtilesBaseUrl,
    required this.enableDebugLogs,
  });

  final AppFlavor flavor;
  final String apiBaseUrl;
  final String pmtilesBaseUrl;
  final bool enableDebugLogs;

  static const dev = EnvConfig(
    flavor: AppFlavor.dev,
    apiBaseUrl: 'http://127.0.0.1:8000/v1',
    pmtilesBaseUrl: 'http://127.0.0.1:9000/roamly-maps',
    enableDebugLogs: true,
  );

  static const staging = EnvConfig(
    flavor: AppFlavor.staging,
    apiBaseUrl: 'https://staging-api.roamly.app/v1',
    pmtilesBaseUrl: 'https://maps-staging.roamly.app',
    enableDebugLogs: true,
  );

  static const prod = EnvConfig(
    flavor: AppFlavor.prod,
    apiBaseUrl: 'https://api.roamly.app/v1',
    pmtilesBaseUrl: 'https://maps.roamly.app',
    enableDebugLogs: false,
  );
}
