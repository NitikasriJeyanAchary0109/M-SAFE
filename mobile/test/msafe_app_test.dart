import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:msafe_app/data/repositories/auth_repository.dart';
import 'package:msafe_app/data/services/api_client.dart';
import 'package:msafe_app/data/services/offline_sync_service.dart';
import 'package:msafe_app/data/services/realtime_alert_service.dart';
import 'package:msafe_app/domain/models.dart';
import 'package:msafe_app/ui/core/msafe_charts.dart';
import 'package:msafe_app/ui/features/chatbot/chatbot_sheet.dart';
import 'package:provider/provider.dart';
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
    final api = ApiClient(
      baseUrl: 'http://127.0.0.1:59999',
      client: MockClient((_) async => throw Exception('Network unreachable')),
    );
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

  testWidgets('ChatbotFab is hidden for Mine Worker and visible for Supervisors', (tester) async {
    SharedPreferences.setMockInitialValues({
      'msafe_jwt_token': 'test-token',
      'msafe_user_profile':
          '{"id":"W001","role":"mine_worker","name":"Deepika","shift":"Shift A","phone":"","dob":"","blood_group":"","address":"","working_area":"Zone C"}',
    });

    final api = ApiClient(baseUrl: 'http://127.0.0.1:59999');
    final sync = OfflineSyncService(apiClient: api);
    final realtime = RealtimeAlertService(apiClient: api);
    final auth = AuthRepository(apiClient: api, offlineSync: sync, realtimeAlerts: realtime);
    await auth.restoreSession();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(home: Scaffold(floatingActionButton: ChatbotFab())),
      ),
    );
    expect(find.text('RAG Assistant'), findsNothing);

    // Switch to Safety Officer profile
    SharedPreferences.setMockInitialValues({
      'msafe_jwt_token': 'test-token',
      'msafe_user_profile':
          '{"id":"SO001","role":"safety_officer","name":"Roy","shift":"General","phone":"","dob":"","blood_group":"","address":"","working_area":"All Zones"}',
    });
    final authOfficer = AuthRepository(apiClient: api, offlineSync: sync, realtimeAlerts: realtime);
    await authOfficer.restoreSession();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: authOfficer,
        child: const MaterialApp(home: Scaffold(floatingActionButton: ChatbotFab())),
      ),
    );
    expect(find.text('RAG Assistant'), findsOneWidget);
  });

  testWidgets('ComplianceGaugeChart renders percent and counts', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ComplianceGaugeChart(ratePercent: 86, compliantCount: 18, nonCompliantCount: 3),
        ),
      ),
    );
    expect(find.text('86%'), findsOneWidget);
    expect(find.text('18'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });
}
