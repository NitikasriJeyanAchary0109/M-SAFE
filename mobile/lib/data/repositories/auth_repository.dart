import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models.dart';
import '../services/api_client.dart';
import '../services/offline_sync_service.dart';
import '../services/realtime_alert_service.dart';

class AuthRepository extends ChangeNotifier {
  AuthRepository({
    required ApiClient apiClient,
    required OfflineSyncService offlineSync,
    required RealtimeAlertService realtimeAlerts,
  })  : _api = apiClient,
        _offline = offlineSync,
        _realtime = realtimeAlerts;

  static const _tokenKey = 'msafe_jwt_token';
  static const _profileKey = 'msafe_user_profile';

  final ApiClient _api;
  final OfflineSyncService _offline;
  final RealtimeAlertService _realtime;

  UserProfile? _user;
  bool _initialized = false;

  UserProfile? get user => _user;
  bool get isAuthenticated => _user != null;
  bool get isInitialized => _initialized;

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    final rawProfile = prefs.getString(_profileKey);
    if (token != null && token.isNotEmpty && rawProfile != null && rawProfile.isNotEmpty) {
      try {
        _api.setToken(token);
        _user = UserProfile.fromJson(jsonDecode(rawProfile) as Map<String, dynamic>);
        _realtime.connect(
          workerOrStaffId: _user!.id,
          isWorker: _user!.role == MsafeRole.mineWorker,
        );
        // Validate token asynchronously without blocking offline startup
        _refreshMeQuietly();
      } catch (_) {
        await logout();
      }
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> _refreshMeQuietly() async {
    try {
      final res = await _api.getJson('/api/auth/me');
      _user = UserProfile.fromJson(res);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_profileKey, jsonEncode(_user!.toJson()));
      _offline.markOnline();
      notifyListeners();
    } on ApiException catch (e) {
      if (e.isNetwork) {
        _offline.markOffline();
      } else if (e.statusCode == 401) {
        await logout();
      }
    }
  }

  Future<({bool success, String? error})> login(MsafeRole role, String id) async {
    try {
      final res = await _api.postJson('/api/auth/id-login', {
        'role': role.code,
        'id': id.trim(),
      });
      final token = res['token']?.toString() ?? '';
      final userJson = Map<String, dynamic>.from(res['user'] as Map);
      _user = UserProfile.fromJson(userJson);
      _api.setToken(token);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
      await prefs.setString(_profileKey, jsonEncode(_user!.toJson()));

      _offline.markOnline();
      _realtime.connect(
        workerOrStaffId: _user!.id,
        isWorker: _user!.role == MsafeRole.mineWorker,
      );
      notifyListeners();
      return (success: true, error: null);
    } on ApiException catch (e) {
      return (
        success: false,
        error: e.isNetwork
            ? 'Cannot reach the M-SAFE server. Check your connection and try again.'
            : e.message,
      );
    }
  }

  Future<void> logout() async {
    _user = null;
    _api.setToken(null);
    _realtime.disconnect();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_profileKey);
    notifyListeners();
  }
}
