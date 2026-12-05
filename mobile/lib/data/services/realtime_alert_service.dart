import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';
import '../../domain/models.dart';
import 'api_client.dart';

class RealtimeAlertService extends ChangeNotifier {
  RealtimeAlertService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;
  StompClient? _client;
  bool _connected = false;
  final List<SafetyAlert> _liveAlerts = [];
  VoidCallback? onWorkerEvent;

  bool get isConnected => _connected;
  List<SafetyAlert> get liveAlerts => List.unmodifiable(_liveAlerts);

  void connect({required String workerOrStaffId, bool isWorker = false}) {
    disconnect();
    try {
      _client = StompClient(
        config: StompConfig(
          url: _api.wsUrl,
          onConnect: (frame) {
            _connected = true;
            notifyListeners();

            _client?.subscribe(
              destination: '/topic/alerts',
              callback: (msg) {
                if (msg.body == null) return;
                try {
                  final json = jsonDecode(msg.body!) as Map<String, dynamic>;
                  final alert = SafetyAlert.fromJson(json);
                  if (!isWorker || alert.workerId == workerOrStaffId) {
                    _upsertAlert(alert);
                  }
                } catch (_) {}
              },
            );

            _client?.subscribe(
              destination: '/topic/workers/$workerOrStaffId',
              callback: (_) => onWorkerEvent?.call(),
            );
          },
          onWebSocketError: (_) {
            _connected = false;
            notifyListeners();
          },
          onDisconnect: (_) {
            _connected = false;
            notifyListeners();
          },
          reconnectDelay: const Duration(seconds: 5),
        ),
      );
      _client?.activate();
    } catch (_) {
      _connected = false;
    }
  }

  void seedAlerts(List<SafetyAlert> alerts) {
    _liveAlerts
      ..clear()
      ..addAll(alerts);
    notifyListeners();
  }

  void _upsertAlert(SafetyAlert alert) {
    final idx = _liveAlerts.indexWhere((a) => a.id == alert.id);
    if (idx >= 0) {
      _liveAlerts[idx] = alert;
    } else {
      _liveAlerts.insert(0, alert);
      if (_liveAlerts.length > 50) _liveAlerts.removeLast();
    }
    notifyListeners();
  }

  void disconnect() {
    _client?.deactivate();
    _client = null;
    _connected = false;
  }

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }
}
