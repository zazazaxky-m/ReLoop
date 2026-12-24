import 'package:flutter_secure_storage/flutter_secure_storage.dart';

extension SecureRead on FlutterSecureStorage {
  /// The value of [key], or null when it cannot be decrypted. That happens for
  /// good when Android restores the app's files on a phone without the key they
  /// were encrypted with, so the useless value is removed.
  Future<String?> readOrDrop(String key) async {
    try {
      return await read(key: key);
    } catch (_) {
      try {
        await delete(key: key);
      } catch (_) {}
      return null;
    }
  }
}
