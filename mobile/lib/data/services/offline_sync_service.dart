import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'api_client.dart';

class QueuedAction {
  QueuedAction({
    required this.clientEventId,
    required this.method,
    required this.path,
    required this.body,
    required this.createdAt,
  });

  final String clientEventId;
  final String method;
  final String path;
  final Map<String, dynamic> body;
  final String createdAt;

  Map<String, dynamic> toJson() => {
        'client_event_id': clientEventId,
        'method': method,
        'path': path,
        'body': body,
        'created_at': createdAt,
      };

  factory QueuedAction.fromJson(Map<String, dynamic> j) => QueuedAction(
        clientEventId: j['client_event_id'].toString(),
        method: j['method'].toString(),
        path: j['path'].toString(),
        body: Map<String, dynamic>.from(j['body'] as Map),
        createdAt: j['created_at'].toString(),
      );
}

/// Offline-first cache and idempotent sync queue for M-SAFE.
class OfflineSyncService extends ChangeNotifier {
  OfflineSyncService({required ApiClient apiClient}) : _api = apiClient;

  static const _queueKey = 'msafe_pending_sync_queue';
  static const _cachePrefix = 'msafe_cache_';
  static const _uuid = Uuid();

  final ApiClient _api;
  final List<QueuedAction> _queue = [];
  bool _isOffline = false;
  bool _syncing = false;
  String? _lastSyncedAt;

  List<QueuedAction> get pendingActions => List.unmodifiable(_queue);
  int get pendingCount => _queue.length;
  bool get isOffline => _isOffline;
  bool get isSyncing => _syncing;
  String? get lastSyncedAt => _lastSyncedAt;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_queueKey);
    if (raw != null && raw.isNotEmpty) {
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      _queue
        ..clear()
        ..addAll(list.map(QueuedAction.fromJson));
    }
    notifyListeners();
  }

  void markOnline() {
    if (_isOffline) {
      _isOffline = false;
      _lastSyncedAt = DateTime.now().toIso8601String();
      notifyListeners();
    }
    if (_queue.isNotEmpty && !_syncing) {
      flushPending();
    }
  }

  void markOffline() {
    if (!_isOffline) {
      _isOffline = true;
      notifyListeners();
    }
  }

  Future<void> cacheJson(String key, Map<String, dynamic> value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_cachePrefix$key', jsonEncode(value));
  }

  Future<Map<String, dynamic>?> readCachedJson(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_cachePrefix$key');
    if (raw == null || raw.isEmpty) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  /// Sends immediately when online; queues with a deterministic client_event_id when offline.
  Future<bool> sendOrQueue({
    required String path,
    required Map<String, dynamic> body,
    String method = 'POST',
  }) async {
    final eventId = body['client_event_id']?.toString() ?? _uuid.v4();
    final payload = Map<String, dynamic>.from(body)..['client_event_id'] = eventId;

    try {
      if (method == 'PATCH') {
        await _api.patchJson(path, payload);
      } else {
        await _api.postJson(path, payload);
      }
      markOnline();
      return true;
    } on ApiException catch (e) {
      if (!e.isNetwork) rethrow;
      markOffline();
      _queue.add(QueuedAction(
        clientEventId: eventId,
        method: method,
        path: path,
        body: payload,
        createdAt: DateTime.now().toIso8601String(),
      ));
      await _persistQueue();
      notifyListeners();
      return false; // Queued offline
    }
  }

  Future<int> flushPending() async {
    if (_syncing || _queue.isEmpty) return 0;
    _syncing = true;
    notifyListeners();
    int synced = 0;
    final remaining = <QueuedAction>[];

    try {
      for (int i = 0; i < _queue.length; i++) {
        final item = _queue[i];
        try {
          if (item.method == 'PATCH') {
            await _api.patchJson(item.path, item.body);
          } else {
            await _api.postJson(item.path, item.body);
          }
          synced++;
        } on ApiException catch (e) {
          if (e.isNetwork) {
            remaining.addAll(_queue.sublist(i));
            markOffline();
            break;
          }
          // Non-network 4xx errors are dropped so poison items do not stall the queue.
        }
      }

      _queue
        ..clear()
        ..addAll(remaining);
      if (remaining.isEmpty) {
        _isOffline = false;
        _lastSyncedAt = DateTime.now().toIso8601String();
      }
      await _persistQueue();
    } finally {
      _syncing = false;
      notifyListeners();
    }
    return synced;
  }

  Future<void> _persistQueue() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_queueKey, jsonEncode(_queue.map((e) => e.toJson()).toList()));
  }
}
