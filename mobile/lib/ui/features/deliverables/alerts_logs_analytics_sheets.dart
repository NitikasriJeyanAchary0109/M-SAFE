import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/msafe_repository.dart';
import '../../../data/services/realtime_alert_service.dart';
import '../../../domain/models.dart';
import '../../core/msafe_theme.dart';

void openAlertsSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _AlertsModal(),
  );
}

void openComplianceLogsSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _LogsModal(),
  );
}

void openPredictiveAnalyticsSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _AnalyticsModal(),
  );
}

class _AlertsModal extends StatefulWidget {
  const _AlertsModal();

  @override
  State<_AlertsModal> createState() => _AlertsModalState();
}

class _AlertsModalState extends State<_AlertsModal> {
  List<SafetyAlert> _alerts = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await context.read<MsafeRepository>().getAlerts();
      if (mounted) setState(() { _alerts = list; _loading = false; _error = null; });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = e.toString(); });
    }
  }

  Future<void> _resolve(SafetyAlert alert) async {
    try {
      final online = await context.read<MsafeRepository>().resolveAlert(alert.id, 'Resolved from M-SAFE mobile console');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(online ? 'Alert resolved' : 'Offline: resolution queued for sync'),
        ));
        _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthRepository>().user;
    final realtime = context.watch<RealtimeAlertService>();
    final items = realtime.liveAlerts.isNotEmpty ? realtime.liveAlerts : _alerts;

    return _SheetContainer(
      title: 'Non-Compliance & Safety Alerts',
      subtitle: realtime.isConnected ? 'Live STOMP stream active' : 'Cached / polling mode',
      onRefresh: _load,
      child: _loading && items.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && items.isEmpty
              ? Center(child: Text(_error!))
              : items.isEmpty
                  ? const Center(child: Text('No alerts on record.'))
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final a = items[i];
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: a.resolved ? Colors.white : (a.isCritical ? const Color(0xFFFFE5E7) : const Color(0xFFFFF4DC)),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: a.resolved ? Colors.black12 : (a.isCritical ? MsafeColors.criticalRed : MsafeColors.nonComplianceAmber)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: a.resolved ? Colors.grey : (a.isCritical ? MsafeColors.criticalRed : MsafeColors.nonComplianceAmber),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      a.resolved ? 'RESOLVED' : a.severity.toUpperCase(),
                                      style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text('${a.type.toUpperCase()} ${a.workerId ?? a.zoneId ?? ""}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(a.message, style: const TextStyle(fontSize: 13.5, color: MsafeColors.inputText)),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(a.createdAt, style: const TextStyle(fontSize: 11, color: Colors.black54)),
                                  if (!a.resolved && user != null && user.role.isStaff)
                                    TextButton(
                                      onPressed: () => _resolve(a),
                                      child: const Text('Resolve', style: TextStyle(fontWeight: FontWeight.bold)),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
    );
  }
}

class _LogsModal extends StatefulWidget {
  const _LogsModal();

  @override
  State<_LogsModal> createState() => _LogsModalState();
}

class _LogsModalState extends State<_LogsModal> {
  List<ComplianceLogItem> _logs = [];
  bool? _compliantFilter;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await context.read<MsafeRepository>().getComplianceLogs(compliant: _compliantFilter);
      if (mounted) setState(() { _logs = list; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SheetContainer(
      title: 'Geo-Tagged Entry Compliance Logs',
      subtitle: 'Time-stamped PPE verification records',
      onRefresh: _load,
      headerExtra: Row(
        children: [
          _filterChip('All', null),
          const SizedBox(width: 6),
          _filterChip('Compliant', true),
          const SizedBox(width: 6),
          _filterChip('Violations', false),
        ],
      ),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _logs.isEmpty
              ? const Center(child: Text('No compliance logs found.'))
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: _logs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final l = _logs[i];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.black12)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${l.workerName} (${l.workerId})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: l.compliant ? MsafeColors.presentGreen : MsafeColors.absentRed,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(l.compliant ? 'GRANTED' : 'DENIED', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text('Gate: ${l.gateId ?? "-"} · ${l.geoLocation ?? "No GPS"}', style: const TextStyle(fontSize: 12, color: Colors.black87)),
                          if (l.gpsLat != null && l.gpsLng != null)
                            Text('GPS: ${l.gpsLat!.toStringAsFixed(4)}, ${l.gpsLng!.toStringAsFixed(4)}', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                          if (l.missingItems.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text('Missing: ${l.missingItems.join(", ")}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: MsafeColors.criticalRed)),
                            ),
                          const SizedBox(height: 4),
                          Text('${l.timestamp}${l.offlineSynced ? " · Offline Synced" : ""}', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                        ],
                      ),
                    );
                  },
                ),
    );
  }

  Widget _filterChip(String label, bool? val) {
    final selected = _compliantFilter == val;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      selectedColor: MsafeColors.yellowSoft,
      onSelected: (_) {
        _compliantFilter = val;
        _load();
      },
    );
  }
}

class _AnalyticsModal extends StatefulWidget {
  const _AnalyticsModal();

  @override
  State<_AnalyticsModal> createState() => _AnalyticsModalState();
}

class _AnalyticsModalState extends State<_AnalyticsModal> {
  Map<String, dynamic>? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<MsafeRepository>().getAnalytics();
      if (mounted) setState(() { _data = res; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _notify(String workerId, String type) async {
    try {
      final online = await context.read<MsafeRepository>().sendSupervisorNotice(workerId: workerId, type: type);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(online ? '${type == "COMMENDATION" ? "Commendation" : "Advisory Warning"} sent' : 'Offline: notification queued for sync'),
        ));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scores = (_data?['predictive_risk_scores'] as List? ?? []).cast<Map>();
    final champions = (_data?['safety_champions'] as List? ?? []).cast<Map>();
    final offenders = (_data?['repeat_offenders'] as List? ?? []).cast<Map>();

    return _SheetContainer(
      title: 'Predictive Risk & Safety Champions',
      subtitle: 'At-risk worker identification & rewards',
      onRefresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (offenders.isNotEmpty) ...[
                  const Text('Repeat Offenders (Advisory Required)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 6),
                  ...offenders.map((w) => _personCard(
                        w,
                        badge: '${w['strikes']} strikes · Risk ${w['risk_score']}',
                        badgeColor: MsafeColors.criticalRed,
                        actionLabel: 'Send Warning',
                        onAction: () => _notify(w['worker_id'].toString(), 'ADVISORY_WARNING'),
                      )),
                  const SizedBox(height: 12),
                ],
                if (champions.isNotEmpty) ...[
                  const Text('Safety Champions (Best Practices)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 6),
                  ...champions.map((w) => _personCard(
                        w,
                        badge: '${w['badge_level']} · ${w['consecutive_safe_shifts']} safe days',
                        badgeColor: MsafeColors.tealAccent,
                        actionLabel: 'Commend',
                        onAction: () => _notify(w['worker_id'].toString(), 'COMMENDATION'),
                      )),
                  const SizedBox(height: 12),
                ],
                const Text('All Workers Risk Ranking', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 6),
                ...scores.map((w) => _personCard(
                      w,
                      badge: '${w['risk_tier']} (${w['risk_score']}/100)',
                      badgeColor: w['risk_tier'] == 'HIGH' ? MsafeColors.criticalRed : (w['risk_tier'] == 'MODERATE' ? MsafeColors.nonComplianceAmber : Colors.green),
                    )),
              ],
            ),
    );
  }

  Widget _personCard(Map w, {required String badge, required Color badgeColor, String? actionLabel, VoidCallback? onAction}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.black12)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${w['name']} (${w['worker_id']})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                Text('${w['shift']} · ${(w['zone_id'] ?? '').toString().toUpperCase()}', style: const TextStyle(fontSize: 11.5, color: Colors.black54)),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(999)),
                  child: Text(badge, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            ElevatedButton(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(backgroundColor: MsafeColors.yellowSoft, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
              child: Text(actionLabel, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }
}

class _SheetContainer extends StatelessWidget {
  const _SheetContainer({required this.title, required this.subtitle, required this.onRefresh, required this.child, this.headerExtra});
  final String title;
  final String subtitle;
  final VoidCallback onRefresh;
  final Widget child;
  final Widget? headerExtra;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.80,
      decoration: const BoxDecoration(color: MsafeColors.lightBg, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            decoration: const BoxDecoration(color: MsafeColors.cardTeal, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                          Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                        ],
                      ),
                    ),
                    IconButton(icon: const Icon(Icons.refresh, color: Colors.white), onPressed: onRefresh),
                    IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(context)),
                  ],
                ),
                if (headerExtra != null) ...[const SizedBox(height: 6), headerExtra!],
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
