import 'package:flutter_dotenv/flutter_dotenv.dart';

enum BuildEnvironment { development, staging, production, test }

BuildEnvironment parseBuildEnvironment(String value) {
  return BuildEnvironment.values.firstWhere(
    (env) => env.name == value,
    orElse: () => throw ArgumentError.value(value, 'BUILD_ENV', 'Unknown build environment'),
  );
}

class Environment {
  static BuildEnvironment current = BuildEnvironment.development;

  static String get apiBaseUrl {
    return dotenv.env['API_BASE_URL'] ?? 'http://localhost:3000';
  }

  static bool get isProduction => current == BuildEnvironment.production;
  static bool get isDevelopment => current == BuildEnvironment.development;
  static bool get isTest => current == BuildEnvironment.test;

  static Future<void> load(BuildEnvironment env) async {
    current = env;
    switch (env) {
      case BuildEnvironment.development:
        await dotenv.load(fileName: '.env.development');
        break;
      case BuildEnvironment.staging:
        await dotenv.load(fileName: '.env.staging');
        break;
      case BuildEnvironment.production:
        await dotenv.load(fileName: '.env.production');
        break;
      case BuildEnvironment.test:
        // Not a file: every file listed as an asset also ends up in the release.
        dotenv.testLoad(fileInput: 'API_BASE_URL=http://127.0.0.1:3000');
        break;
    }
  }

  static Map<String, String> get envVars {
    return Map<String, String>.from(dotenv.env);
  }

  String? get(String key) => dotenv.env[key];
}
