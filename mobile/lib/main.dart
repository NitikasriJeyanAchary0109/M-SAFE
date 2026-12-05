import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app_router.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/msafe_repository.dart';
import 'data/services/api_client.dart';
import 'data/services/offline_sync_service.dart';
import 'data/services/realtime_alert_service.dart';
import 'ui/core/msafe_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final apiClient = ApiClient();
  final offlineSync = OfflineSyncService(apiClient: apiClient);
  final realtimeAlerts = RealtimeAlertService(apiClient: apiClient);
  final authRepo = AuthRepository(
    apiClient: apiClient,
    offlineSync: offlineSync,
    realtimeAlerts: realtimeAlerts,
  );
  final msafeRepo = MsafeRepository(
    apiClient: apiClient,
    offlineSync: offlineSync,
    realtimeAlerts: realtimeAlerts,
  );

  await offlineSync.init();
  await authRepo.restoreSession();

  runApp(MsafeApp(
    offlineSync: offlineSync,
    realtimeAlerts: realtimeAlerts,
    authRepo: authRepo,
    msafeRepo: msafeRepo,
  ));
}

class MsafeApp extends StatefulWidget {
  const MsafeApp({
    super.key,
    required this.offlineSync,
    required this.realtimeAlerts,
    required this.authRepo,
    required this.msafeRepo,
  });

  final OfflineSyncService offlineSync;
  final RealtimeAlertService realtimeAlerts;
  final AuthRepository authRepo;
  final MsafeRepository msafeRepo;

  @override
  State<MsafeApp> createState() => _MsafeAppState();
}

class _MsafeAppState extends State<MsafeApp> {
  late final _router = buildAppRouter(widget.authRepo);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.offlineSync),
        ChangeNotifierProvider.value(value: widget.realtimeAlerts),
        ChangeNotifierProvider.value(value: widget.authRepo),
        Provider.value(value: widget.msafeRepo),
      ],
      child: MaterialApp.router(
        title: 'M-SAFE — SIH 25182',
        debugShowCheckedModeBanner: false,
        theme: buildMsafeTheme(),
        routerConfig: _router,
      ),
    );
  }
}
