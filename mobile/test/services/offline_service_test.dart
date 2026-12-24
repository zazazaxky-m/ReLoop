import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:reloop_mobile/services/offline_service.dart';

void main() {
  group('OfflineService', () {
    late OfflineService offlineService;
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('hive_test');
      Hive.init(tempDir.path);
      offlineService = OfflineService();
      await offlineService.init(encrypted: false);
      await offlineService.clear();
    });

    tearDown(() async {
      await offlineService.clear();
      await Hive.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('isInitialized returns true after init', () {
      expect(offlineService.isInitialized, isTrue);
    });

    test('cache and get data', () async {
      final testData = {'id': 1, 'name': 'Test'};
      await offlineService.cache('test_key', testData);

      final result = offlineService.get('test_key');
      expect(result, equals(testData));
    });

    test('lastUpdated returns string timestamp', () async {
      await offlineService.cache('test_key', {'data': 'abc'});
      final timestamp = offlineService.lastUpdated('test_key');
      expect(timestamp, isNotNull);
      expect(DateTime.tryParse(timestamp!), isNotNull);
    });

    test('remove deletes the key', () async {
      await offlineService.cache('test_key', 'value');
      await offlineService.remove('test_key');
      final result = offlineService.get('test_key');
      expect(result, isNull);
    });

    test('get returns null for missing key', () {
      expect(offlineService.get('missing'), isNull);
      expect(offlineService.lastUpdated('missing'), isNull);
    });

    test('cache list and nested map', () async {
      await offlineService.cache('list', [1, 2, 3]);
      expect(offlineService.get('list'), [1, 2, 3]);

      await offlineService.cache('nested', {
        'a': {'b': true},
      });
      expect(offlineService.get('nested'), {
        'a': {'b': true},
      });
    });
  });

  // Android restores the app's files on a new phone, but not the key that they
  // were encrypted with: every read of a restored value fails.
  group('OfflineService after a restore from backup', () {
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    late Directory tempDir;

    setUp(() async {
      FlutterSecureStoragePlatform.instance = MethodChannelFlutterSecureStorage();
      tempDir = await Directory.systemTemp.createTemp('hive_restore_test');
      Hive.init(tempDir.path);
    });

    tearDown(() async {
      messenger.setMockMethodCallHandler(channel, null);
      FlutterSecureStorage.setMockInitialValues({});
      await Hive.close();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test('starts with a new key when the old one cannot be read', () async {
      final values = <String, String>{'offline_cache_key': 'unreadable'};
      messenger.setMockMethodCallHandler(channel, (call) async {
        final key = (call.arguments as Map)['key'] as String?;
        switch (call.method) {
          case 'read':
            if (values[key] == 'unreadable') {
              throw PlatformException(code: 'Exception encountered', message: 'read');
            }
            return values[key];
          case 'write':
            values[key!] = (call.arguments as Map)['value'] as String;
          case 'delete':
            values.remove(key);
        }
        return null;
      });

      await OfflineService().init();
      await OfflineService().cache('wallet', {'available': 18500});

      expect(OfflineService().get('wallet'), {'available': 18500});
      expect(values['offline_cache_key'], isNot('unreadable'));
    });

    test('goes on without a cache when the secure storage does not work at all', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'Exception encountered'),
      );

      await OfflineService().init();
      await OfflineService().cache('wallet', {'available': 18500});

      expect(OfflineService().isInitialized, isFalse);
      expect(OfflineService().get('wallet'), isNull);
    });
  });
}
