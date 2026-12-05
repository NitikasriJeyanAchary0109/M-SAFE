import 'package:flutter_test/flutter_test.dart';
import 'package:msafe_app/data/services/api_client.dart';
import 'package:msafe_app/data/services/offline_sync_service.dart';
import 'package:msafe_app/domain/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Role enum parses codes and home routes accurately', () {
    expect(MsafeRole.fromCode('mine_worker'), MsafeRole.mineWorker);
    expect(MsafeRole.fromCode('shift_incharge').homeRoute, '/shift-in-charge');
    expect(MsafeRole.fromCode('safety_officer').isOfficerOrManager, isTrue);
    expect(MsafeRole.fromCode('mine_worker').isStaff, isFalse);
  });

  test('OfflineSyncService caches JSON and queues actions when server is unreachable', () async {
    SharedPreferences.setMockInitialValues({});
    final api = ApiClient(baseUrl: 'http://127.0.0.1:59999');
    final sync = OfflineSyncService(apiClient: api);
    await sync.init();

    await sync.cacheJson('test_key', {'status': 'cached'});
    final cached = await sync.readCachedJson('test_key');
    expect(cached?['status'], 'cached');

    final sentOnline = await sync.sendOrQueue(
      path: '/api/alerts/123/resolve',
      body: {'resolution_note': 'Offline check'},
    );
    expect(sentOnline, isFalse);
    expect(sync.isOffline, isTrue);
    expect(sync.pendingCount, 1);
    expect(sync.pendingActions.first.clientEventId, isNotEmpty);
  });
}
