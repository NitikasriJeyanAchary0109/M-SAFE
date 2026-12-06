import 'dart:convert';
import 'dart:typed_data';
import '../../domain/models.dart';
import '../services/api_client.dart';
import '../services/file_export_service.dart';
import '../services/offline_sync_service.dart';
import '../services/realtime_alert_service.dart';

class MsafeRepository {
  MsafeRepository({
    required ApiClient apiClient,
    required OfflineSyncService offlineSync,
    required RealtimeAlertService realtimeAlerts,
  })  : _api = apiClient,
        _offline = offlineSync,
        _realtime = realtimeAlerts;

  final ApiClient _api;
  final OfflineSyncService _offline;
  final RealtimeAlertService _realtime;

  Future<Map<String, dynamic>> fetchWithCache(String key, String path) async {
    try {
      final res = await _api.getJson(path);
      await _offline.cacheJson(key, res);
      _offline.markOnline();
      return res;
    } on ApiException catch (e) {
      if (e.isNetwork) {
        _offline.markOffline();
        final cached = await _offline.readCachedJson(key);
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getLatestReadings() => fetchWithCache('latest_readings', '/api/readings/latest');

  Future<Map<String, dynamic>> getWorkerStatusSummary(String workerId) =>
      fetchWithCache('worker_summary_$workerId', '/api/worker/${Uri.encodeComponent(workerId)}/status-summary');

  Future<Map<String, dynamic>> getTeamSummary(String period) =>
      fetchWithCache('team_summary_$period', '/api/reports/summary?period=$period');

  Future<List<SafetyAlert>> getAlerts({bool? resolved}) async {
    final q = resolved == null ? '' : '?resolved=$resolved';
    final res = await fetchWithCache('alerts_${resolved ?? "all"}', '/api/alerts$q');
    final list = (res['alerts'] as List? ?? [])
        .map((e) => SafetyAlert.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _realtime.seedAlerts(list);
    return list;
  }

  Future<List<ComplianceLogItem>> getComplianceLogs({String? workerId, bool? compliant}) async {
    final params = <String>[];
    if (workerId != null && workerId.isNotEmpty) params.add('worker_id=${Uri.encodeComponent(workerId)}');
    if (compliant != null) params.add('compliant=$compliant');
    final query = params.isEmpty ? '' : '?${params.join('&')}';
    final res = await fetchWithCache('logs_${workerId ?? "all"}_${compliant ?? "all"}', '/api/compliance/logs$query');
    return (res['logs'] as List? ?? [])
        .map((e) => ComplianceLogItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<Map<String, dynamic>> getAnalytics() => fetchWithCache('analytics', '/api/compliance/analytics');

  Future<List<UserProfile>> getStaffDirectory() async {
    final res = await fetchWithCache('staff_directory', '/api/staff');
    return (res['staff'] as List? ?? [])
        .map((e) => UserProfile.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getWorkers() async {
    final res = await fetchWithCache('workers_list', '/api/workers');
    return (res['workers'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<List<Map<String, dynamic>>> getMyNotifications() async {
    final res = await fetchWithCache('my_notifications', '/api/notifications/me');
    return (res['notifications'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<bool> resolveAlert(String alertId, String note) {
    return _offline.sendOrQueue(
      path: '/api/alerts/$alertId/resolve',
      body: {'resolution_note': note},
    );
  }

  Future<bool> triggerSos({String? workerId, String? zoneId}) {
    return _offline.sendOrQueue(
      path: '/api/sos/trigger',
      body: {
        'worker_id': ?workerId,
        'zone_id': ?zoneId,
      },
    );
  }

  Future<bool> sendSupervisorNotice({
    required String workerId,
    required String type,
    String? title,
    String? message,
  }) {
    return _offline.sendOrQueue(
      path: '/api/compliance/notify',
      body: {
        'worker_id': workerId,
        'type': type,
        'title': ?title,
        'message': ?message,
      },
    );
  }

  Future<Map<String, dynamic>> createWorker(Map<String, dynamic> body) => _api.postJson('/api/workers', body);

  Future<Map<String, dynamic>> updateWorkerStatus(String workerId, String status) =>
      _api.patchJson('/api/workers/${Uri.encodeComponent(workerId)}/status', {'status': status});

  Future<Map<String, dynamic>> resolveAllCriticalSos({String? workerId}) =>
      _api.postJson('/api/sos/resolve', {'worker_id': ?workerId});

  Future<Map<String, dynamic>> createStaff(Map<String, dynamic> body) => _api.postJson('/api/staff', body);

  Future<Map<String, dynamic>> sendChat({
    required String message,
    required List<ChatMessage> history,
  }) {
    return _api.postJson(
      '/api/chat',
      {
        'message': message,
        'history': history.map((m) => {'from': m.fromMe ? 'me' : 'bot', 'text': m.text}).toList(),
      },
      timeout: const Duration(seconds: 60),
    );
  }

  Future<String> downloadChatReportPdf(ChatReportCard report) async {
    final bytes = await _api.getBytes('/api/chat/reports/${report.id}/pdf');
    final safeName = '${report.title.replaceAll(RegExp(r'\s+'), '_')}.pdf';
    return saveAndOpenBytes(filename: safeName, bytes: bytes, mimeType: 'application/pdf');
  }

  Future<String> downloadStandardPdf({
    String? type,
    String period = 'weekly',
    String? workerId,
  }) async {
    final params = <String>['period=$period'];
    if (type != null && type.isNotEmpty) params.add('type=$type');
    if (workerId != null && workerId.isNotEmpty) params.add('worker_id=${Uri.encodeComponent(workerId)}');
    final bytes = await _api.getBytes('/api/reports/pdf?${params.join('&')}');
    return saveAndOpenBytes(
      filename: 'M-SAFE_${type ?? "report"}_$period.pdf',
      bytes: bytes,
      mimeType: 'application/pdf',
    );
  }

  Future<String> generateWorkerCsvReport(String query, String period, {String? onlyWorkerId}) async {
    final workers = await getWorkers();
    final q = query.trim().toLowerCase();
    Map<String, dynamic>? match;
    for (final w in workers) {
      if ((w['worker_id'] ?? '').toString().toLowerCase() == q) {
        match = w;
        break;
      }
    }
    match ??= workers.cast<Map<String, dynamic>?>().firstWhere(
          (w) => (w?['name'] ?? '').toString().toLowerCase().contains(q),
          orElse: () => null,
        );
    if (match == null) return 'No worker found for "$query".';

    final wid = match['worker_id'].toString();
    if (onlyWorkerId != null && wid != onlyWorkerId) {
      return 'You can only generate your own report.';
    }

    final s = await getWorkerStatusSummary(wid);
    final att = Map<String, dynamic>.from(s['attendance_summary'] as Map);
    final ppe = Map<String, dynamic>.from(s['ppe_compliance_record'] as Map);
    final today = Map<String, dynamic>.from(s['attendance_today'] as Map);
    final health = Map<String, dynamic>.from(s['health'] as Map);

    final csv = _toCsv([
      ['Worker ID', wid],
      ['Name', s['name']],
      ['Shift', s['shift']],
      ['Zone', s['assigned_zone']],
      ['Period', period],
      ['Days present', att['days_present']],
      ['Days absent', att['days_absent']],
      ['PPE non-compliance days', ppe['non_compliance_days']],
      ['Last PPE incident', ppe['last_incident_reason']],
      ['Today attendance', today['status']],
      ['Health', health['label']],
    ]);

    final msg = await saveAndOpenBytes(
      filename: 'M-SAFE_${wid}_$period.csv',
      bytes: Uint8List.fromList(utf8.encode(csv)),
      mimeType: 'text/csv',
    );
    return '$msg\nPresent ${att['days_present']} · Absent ${att['days_absent']} · Non-compliance ${ppe['non_compliance_days']}';
  }

  Future<String> downloadTeamCsvReport(String period) async {
    final r = await getTeamSummary(period);
    final m = Map<String, dynamic>.from(r['metrics'] as Map);
    final audit = (r['workers_audit'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final rows = <List<dynamic>>[
      ['Period', period],
      ['Generated', r['generated_at']],
      ['Registered workers', m['total_registered_workers']],
      ['PPE scans', m['total_ppe_scans']],
      ['Compliant scans', m['compliant_scans']],
      ['Non-compliant scans', m['non_compliant_scans']],
      ['PPE compliance rate %', m['ppe_compliance_rate']],
      ['Critical incidents', m['critical_incidents_count']],
      [],
      ['Worker ID', 'Name', 'Shift', 'Zone', 'Status', 'PPE compliant', 'Helmet worn'],
      ...audit.map((w) => [
            w['worker_id'],
            w['name'],
            w['shift'],
            w['assigned_zone'],
            w['status'],
            w['ppe_compliant'] == true ? 'yes' : 'no',
            w['helmet_worn'] == true ? 'yes' : 'no',
          ]),
    ];
    return saveAndOpenBytes(
      filename: 'M-SAFE_team_$period.csv',
      bytes: Uint8List.fromList(utf8.encode(_toCsv(rows))),
      mimeType: 'text/csv',
    );
  }

  String _toCsv(List<List<dynamic>> rows) {
    String esc(dynamic v) => '"${(v ?? '').toString().replaceAll('"', '""')}"';
    return rows.map((r) => r.map(esc).join(',')).join('\n');
  }
}
