import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/msafe_repository.dart';
import '../../../data/services/realtime_alert_service.dart';
import '../../../domain/models.dart';
import '../../core/dashboard_shell.dart';
import '../../core/msafe_charts.dart';
import '../../core/msafe_theme.dart';

/// Standardized Geo-Tagged & Time-Stamped Entry Compliance Logs View.
class ComplianceLogsView extends StatefulWidget {
  const ComplianceLogsView({super.key, this.workerIdFilter});
  final String? workerIdFilter;

  @override
  State<ComplianceLogsView> createState() => _ComplianceLogsViewState();
}

class _ComplianceLogsViewState extends State<ComplianceLogsView> {
  List<ComplianceLogItem> _logs = [];
  bool? _compliantFilter;
  String _search = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await context.read<MsafeRepository>().getComplianceLogs(
            workerId: widget.workerIdFilter,
            compliant: _compliantFilter,
          );
      if (mounted) setState(() { _logs = list; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _logs.where((l) {
      if (_search.isEmpty) return true;
      final q = _search.toLowerCase();
      return l.workerId.toLowerCase().contains(q) ||
          l.workerName.toLowerCase().contains(q) ||
          (l.gateId ?? '').toLowerCase().contains(q) ||
          (l.geoLocation ?? '').toLowerCase().contains(q);
    }).toList();

    return SectionPanel(
      title: 'Geo-Tagged Entry Compliance Logs',
      subtitle: 'Time-stamped 7-point PPE verification, face confidence, gate & GPS telemetry',
      trailing: IconButton(
        tooltip: 'Refresh logs',
        onPressed: _load,
        icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 260,
                child: TextField(
                  onChanged: (v) => setState(() => _search = v.trim()),
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Filter by worker, gate, or GPS…',
                    hintStyle: const TextStyle(color: Colors.white54, fontSize: 13),
                    prefixIcon: const Icon(Icons.search, size: 18, color: Colors.white54),
                    filled: true,
                    fillColor: MsafeColors.surfaceElevated,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ),
              _chip('All', null),
              _chip('Cleared', true),
              _chip('Denied / Violations', false),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('No compliance logs match the current filter.', style: TextStyle(color: Colors.white60)),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _logTile(filtered[i]),
            ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool? val) {
    final active = _compliantFilter == val;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 12, color: active ? Colors.black : Colors.white70, fontWeight: FontWeight.w600)),
      selected: active,
      selectedColor: MsafeColors.yellow,
      backgroundColor: MsafeColors.surfaceElevated,
      side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
      onSelected: (_) {
        _compliantFilter = val;
        _load();
      },
    );
  }

  Widget _logTile(ComplianceLogItem l) {
    final statusColor = l.compliant ? MsafeColors.presentGreen : MsafeColors.criticalRed;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MsafeColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: statusColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${l.workerName} (${l.workerId})',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14.5),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(999)),
                child: Text(
                  l.accessGranted ? 'ACCESS GRANTED' : 'ENTRY DENIED',
                  style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              _meta(Icons.door_front_door_outlined, l.gateId ?? 'Turnstile-01'),
              _meta(Icons.location_on_outlined, l.geoLocation ?? 'Portal Shaft'),
              if (l.gpsLat != null && l.gpsLng != null)
                _meta(Icons.gps_fixed, '${l.gpsLat!.toStringAsFixed(4)}, ${l.gpsLng!.toStringAsFixed(4)}'),
              _meta(Icons.schedule, l.timestamp.replaceFirst('T', ' ').substring(0, l.timestamp.length >= 19 ? 19 : l.timestamp.length)),
              if (l.offlineSynced) _meta(Icons.cloud_done_outlined, 'Offline Synced'),
            ],
          ),
          const SizedBox(height: 10),
          PpeStatusBadgesRow(log: l),
          if (!l.compliant && (l.incidentReason ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Incident: ${l.incidentReason}', style: const TextStyle(color: MsafeColors.alertCoral, fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }

  Widget _meta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: MsafeColors.cyanAccent),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ],
    );
  }
}

/// Standardized Real-Time Non-Compliance & Hazard Alerts Workspace.
class AlertsWorkspaceView extends StatefulWidget {
  const AlertsWorkspaceView({super.key});

  @override
  State<AlertsWorkspaceView> createState() => _AlertsWorkspaceViewState();
}

class _AlertsWorkspaceViewState extends State<AlertsWorkspaceView> {
  List<SafetyAlert> _alerts = [];
  bool? _resolvedFilter = false; // Default to Open alerts
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await context.read<MsafeRepository>().getAlerts(resolved: _resolvedFilter);
      if (mounted) setState(() { _alerts = list; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resolve(SafetyAlert alert) async {
    try {
      final online = await context.read<MsafeRepository>().resolveAlert(alert.id, 'Acknowledged & resolved in M-SAFE console');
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
    final user = context.watch<AuthRepository>().user!;
    final realtime = context.watch<RealtimeAlertService>();
    final sourceList = realtime.liveAlerts.isNotEmpty
        ? realtime.liveAlerts.where((a) => _resolvedFilter == null || a.resolved == _resolvedFilter).toList()
        : _alerts;

    return SectionPanel(
      title: 'Non-Compliance & Safety Alerts',
      subtitle: realtime.isConnected ? 'STOMP WebSocket live stream connected' : 'Synced alert register',
      trailing: Wrap(
        spacing: 8,
        children: [
          if (user.role.isStaff)
            OutlinedButton.icon(
              onPressed: () async {
                await context.read<MsafeRepository>().resolveAllCriticalSos();
                if (mounted) _load();
              },
              icon: const Icon(Icons.done_all, size: 16),
              label: const Text('Clear Critical SOS'),
              style: OutlinedButton.styleFrom(foregroundColor: MsafeColors.yellow, side: BorderSide(color: MsafeColors.yellow.withValues(alpha: 0.5))),
            ),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, color: Colors.white70)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            children: [
              _filter('Open', false),
              _filter('Resolved', true),
              _filter('All', null),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading && sourceList.isEmpty)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (sourceList.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('No alerts in this view.', style: TextStyle(color: Colors.white60)),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: sourceList.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final a = sourceList[i];
                final color = a.resolved ? Colors.white38 : (a.isCritical ? MsafeColors.criticalRed : MsafeColors.nonComplianceAmber);
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: MsafeColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: color.withValues(alpha: 0.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(color: color.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(999)),
                            child: Text(
                              a.resolved ? 'RESOLVED' : a.severity.toUpperCase(),
                              style: TextStyle(color: a.resolved ? Colors.white70 : color, fontSize: 10.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('${a.type.toUpperCase()} · ${a.workerId ?? a.zoneId ?? "MINE"}', style: const TextStyle(color: MsafeColors.cyanAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                          const Spacer(),
                          if (!a.resolved && user.role.isStaff)
                            ElevatedButton(
                              onPressed: () => _resolve(a),
                              style: ElevatedButton.styleFrom(backgroundColor: MsafeColors.yellow, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
                              child: const Text('Resolve', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(a.message, style: const TextStyle(color: Colors.white, fontSize: 13.5)),
                      const SizedBox(height: 6),
                      Text(
                        a.resolved && a.resolvedBy != null
                            ? '${a.createdAt} · Resolved by ${a.resolvedBy}'
                            : a.createdAt,
                        style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _filter(String label, bool? val) {
    final active = _resolvedFilter == val;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 12, color: active ? Colors.black : Colors.white70, fontWeight: FontWeight.w600)),
      selected: active,
      selectedColor: MsafeColors.yellow,
      backgroundColor: MsafeColors.surfaceElevated,
      side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
      onSelected: (_) {
        _resolvedFilter = val;
        _load();
      },
    );
  }
}

/// Standardized Predictive Risk Analytics, Repeat Offenders & Safety Champions View.
class RiskAndChampionsView extends StatefulWidget {
  const RiskAndChampionsView({super.key});

  @override
  State<RiskAndChampionsView> createState() => _RiskAndChampionsViewState();
}

class _RiskAndChampionsViewState extends State<RiskAndChampionsView> {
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

  Future<void> _sendNotice(String workerId, String type) async {
    try {
      final online = await context.read<MsafeRepository>().sendSupervisorNotice(workerId: workerId, type: type);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(online ? '${type == "COMMENDATION" ? "Commendation awarded" : "Advisory warning sent"} to $workerId' : 'Offline: action queued for sync'),
        ));
        _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()));

    final summary = _data?['summary'] as Map? ?? {};
    final scores = (_data?['predictive_risk_scores'] as List? ?? []).cast<Map>();
    final offenders = (_data?['repeat_offenders'] as List? ?? []).cast<Map>();
    final champions = (_data?['safety_champions'] as List? ?? []).cast<Map>();

    return Column(
      children: [
        SectionPanel(
          title: 'Predictive Risk Distribution',
          subtitle: 'Weighted scoring across violation recency, 7-day trend, critical gear, shift fatigue & zone risk',
          trailing: IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, color: Colors.white70)),
          child: RiskTierDistributionBar(
            high: (summary['high_risk_workers_count'] as num?)?.toInt() ?? 0,
            moderate: (summary['moderate_risk_workers_count'] as num?)?.toInt() ?? 0,
            low: (summary['low_risk_workers_count'] as num?)?.toInt() ?? 0,
            averageScore: (summary['average_mine_risk_score'] as num?)?.toInt() ?? 0,
          ),
        ),
        const SizedBox(height: 14),
        ResponsiveTwoColumn(
          left: SectionPanel(
            title: 'Repeat Offenders (${offenders.length})',
            subtitle: 'Workers with >= 2 non-compliant scans requiring advisory action',
            child: offenders.isEmpty
                ? const Text('No repeat offenders flagged.', style: TextStyle(color: Colors.white60))
                : Column(
                    children: offenders.map((w) => _actionTile(
                          w,
                          badge: '${w['strikes']} strikes · Risk ${w['risk_score']}',
                          badgeColor: MsafeColors.criticalRed,
                          btnLabel: 'Send Advisory',
                          onBtn: () => _sendNotice(w['worker_id'].toString(), 'ADVISORY_WARNING'),
                        )).toList(),
                  ),
          ),
          right: SectionPanel(
            title: 'Safety Champions (${champions.length})',
            subtitle: 'Sustained zero-violation streaks recognized for best practices',
            child: champions.isEmpty
                ? const Text('No safety champions qualified yet.', style: TextStyle(color: Colors.white60))
                : Column(
                    children: champions.map((w) => _actionTile(
                          w,
                          badge: '${w['badge_level']} · ${w['consecutive_safe_shifts']} safe days',
                          badgeColor: MsafeColors.presentGreen,
                          btnLabel: 'Commend',
                          onBtn: () => _sendNotice(w['worker_id'].toString(), 'COMMENDATION'),
                        )).toList(),
                  ),
          ),
        ),
        const SizedBox(height: 14),
        SectionPanel(
          title: 'Worker Risk Ranking & Explainable Factors',
          subtitle: 'Sorted highest risk first',
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: scores.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final s = scores[i];
              final factors = s['factors'] as Map? ?? {};
              final tier = (s['risk_tier'] ?? 'LOW').toString();
              final tierColor = tier == 'HIGH' ? MsafeColors.criticalRed : (tier == 'MODERATE' ? MsafeColors.nonComplianceAmber : MsafeColors.presentGreen);
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: MsafeColors.surfaceElevated, borderRadius: BorderRadius.circular(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('${s['name']} (${s['worker_id']}) · ${(s['zone_id'] ?? '').toString().toUpperCase()}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(color: tierColor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(999)),
                          child: Text('$tier · ${s['risk_score']}/100', style: TextStyle(color: tierColor, fontWeight: FontWeight.bold, fontSize: 11.5)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Recency +${factors['recency_pts'] ?? 0} · Trend +${factors['trend_pts'] ?? 0} · Critical Gear +${factors['critical_gear_pts'] ?? 0} · Shift +${factors['shift_pts'] ?? 0} · Zone +${factors['zone_pts'] ?? 0} · Streak -${factors['champion_discount'] ?? 0}',
                      style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _actionTile(Map w, {required String badge, required Color badgeColor, required String btnLabel, required VoidCallback onBtn}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: MsafeColors.surfaceElevated, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${w['name']} (${w['worker_id']})', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                const SizedBox(height: 2),
                Text('${w['shift']} · ${(w['zone_id'] ?? '').toString().toUpperCase()}', style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: badgeColor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(999)),
                  child: Text(badge, style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: onBtn,
            style: ElevatedButton.styleFrom(backgroundColor: MsafeColors.yellow, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
            child: Text(btnLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

/// Standardized Workforce & Staff Directory View (with Provisioning Actions for Officers/Managers).
class WorkforceDirectoryView extends StatefulWidget {
  const WorkforceDirectoryView({super.key});

  @override
  State<WorkforceDirectoryView> createState() => _WorkforceDirectoryViewState();
}

class _WorkforceDirectoryViewState extends State<WorkforceDirectoryView> {
  List<Map<String, dynamic>> _workers = [];
  List<UserProfile> _staff = [];
  String _zoneFilter = 'all';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = context.read<AuthRepository>().user!;
    final repo = context.read<MsafeRepository>();
    try {
      final workers = await repo.getWorkers();
      final staff = user.role.isOfficerOrManager ? await repo.getStaffDirectory() : <UserProfile>[];
      if (mounted) setState(() { _workers = workers; _staff = staff; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setStatus(String workerId, String status) async {
    try {
      await context.read<MsafeRepository>().updateWorkerStatus(workerId, status);
      if (mounted) _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthRepository>().user!;
    final filtered = _workers.where((w) => _zoneFilter == 'all' || w['assigned_zone'] == _zoneFilter).toList();

    return Column(
      children: [
        SectionPanel(
          title: 'Workforce Roster & Live Telemetry (${filtered.length})',
          subtitle: 'Registered underground miners, RFID bindings, wearable vitals & PPE compliance state',
          trailing: Wrap(
            spacing: 8,
            children: [
              if (me.role.isOfficerOrManager)
                ElevatedButton.icon(
                  onPressed: () => context.go('/create/worker'),
                  icon: const Icon(Icons.person_add, size: 16),
                  label: const Text('Add Worker', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                  style: ElevatedButton.styleFrom(backgroundColor: MsafeColors.yellow, foregroundColor: Colors.black),
                ),
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, color: Colors.white70)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                children: ['all', 'zone-a', 'zone-b', 'zone-c', 'zone-d'].map((z) {
                  final active = _zoneFilter == z;
                  return ChoiceChip(
                    label: Text(z == 'all' ? 'All Zones' : z.toUpperCase(), style: TextStyle(fontSize: 11.5, color: active ? Colors.black : Colors.white70)),
                    selected: active,
                    selectedColor: MsafeColors.yellow,
                    backgroundColor: MsafeColors.surfaceElevated,
                    onSelected: (_) => setState(() => _zoneFilter = z),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final w = filtered[i];
                    final status = (w['status'] ?? 'active').toString();
                    final wearable = w['latest_wearable'] as Map?;
                    final ppe = w['latest_ppe'] as Map?;
                    final helmet = w['latest_helmet'] as Map?;
                    final ppeOk = ppe == null || ppe['compliant'] == true;
                    final helmetOk = helmet == null || helmet['helmet_worn'] != false;

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: MsafeColors.surfaceElevated, borderRadius: BorderRadius.circular(12)),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        runSpacing: 8,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${w['name']} (${w['worker_id']})', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                              Text('${w['shift']} · ${(w['assigned_zone'] ?? '').toString().toUpperCase()} · RFID: ${w['rfid_tag']}',
                                  style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 8,
                                children: [
                                  _tag(ppeOk ? 'PPE Cleared' : 'PPE Violation', ppeOk ? MsafeColors.presentGreen : MsafeColors.criticalRed),
                                  _tag(helmetOk ? 'Helmet On' : 'Helmet Off', helmetOk ? MsafeColors.cyanAccent : MsafeColors.nonComplianceAmber),
                                  if (wearable != null) _tag('HR ${wearable['heart_rate']} · SpO2 ${wearable['spo2']}%', Colors.white70),
                                ],
                              ),
                            ],
                          ),
                          if (me.role.isOfficerOrManager)
                            DropdownButton<String>(
                              value: status,
                              dropdownColor: MsafeColors.surfaceDark,
                              style: const TextStyle(color: Colors.white, fontSize: 12.5),
                              items: const [
                                DropdownMenuItem(value: 'active', child: Text('Active')),
                                DropdownMenuItem(value: 'on_leave', child: Text('On Leave')),
                                DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                              ],
                              onChanged: (v) {
                                if (v != null) _setStatus(w['worker_id'].toString(), v);
                              },
                            ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        if (me.role.isOfficerOrManager) ...[
          const SizedBox(height: 14),
          SectionPanel(
            title: 'Supervisory Staff Directory (${_staff.length})',
            subtitle: 'Safety Officers & Shift In-Charges',
            trailing: Wrap(
              spacing: 8,
              children: [
                if (me.role == MsafeRole.mineManager)
                  ElevatedButton(
                    onPressed: () => context.go('/create/safety-officer'),
                    style: ElevatedButton.styleFrom(backgroundColor: MsafeColors.yellow, foregroundColor: Colors.black),
                    child: const Text('Add Safety Officer', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                OutlinedButton(
                  onPressed: () => context.go('/create/shift-in-charge'),
                  style: OutlinedButton.styleFrom(foregroundColor: MsafeColors.yellow, side: BorderSide(color: MsafeColors.yellow.withValues(alpha: 0.5))),
                  child: const Text('Add Shift In-Charge', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            child: Column(
              children: _staff.map((s) {
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(backgroundColor: MsafeColors.cardTeal, child: Text(s.name.isNotEmpty ? s.name[0] : 'S', style: const TextStyle(color: Colors.white))),
                  title: Text('${s.name} (${s.id})', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                  subtitle: Text('${s.role.label} · ${s.shift.isEmpty ? "General" : s.shift}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }

  Widget _tag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}

/// Standardized Reports & Export Workspace (available to all roles, scoped strictly by RBAC).
class ReportsWorkspaceView extends StatefulWidget {
  const ReportsWorkspaceView({super.key});

  @override
  State<ReportsWorkspaceView> createState() => _ReportsWorkspaceViewState();
}

class _ReportsWorkspaceViewState extends State<ReportsWorkspaceView> {
  String _period = 'weekly';
  final _workerQueryCtrl = TextEditingController();
  String _statusMsg = '';

  Future<void> _downloadPdf(String type, {String? workerId}) async {
    try {
      final msg = await context.read<MsafeRepository>().downloadStandardPdf(type: type, period: _period, workerId: workerId);
      if (mounted) setState(() => _statusMsg = msg);
    } catch (e) {
      if (mounted) setState(() => _statusMsg = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthRepository>().user!;
    final repo = context.read<MsafeRepository>();

    return SectionPanel(
      title: 'Automated Statutory & Compliance Reports',
      subtitle: 'Export time-stamped audit registers as OpenPDF A4 documents or CSV spreadsheets',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            children: ['daily', 'weekly', 'monthly', 'all'].map((p) {
              final active = _period == p;
              return ChoiceChip(
                label: Text(p[0].toUpperCase() + p.substring(1), style: TextStyle(fontSize: 12, color: active ? Colors.black : Colors.white70, fontWeight: FontWeight.bold)),
                selected: active,
                selectedColor: MsafeColors.yellow,
                backgroundColor: MsafeColors.surfaceElevated,
                onSelected: (_) => setState(() => _period = p),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _reportCard(
                title: 'Individual Compliance Report',
                desc: 'Worker attendance, PPE scan log, non-compliance history & vitals summary.',
                onPdf: () => _downloadPdf('individual_compliance', workerId: me.role == MsafeRole.mineWorker ? me.id : (_workerQueryCtrl.text.trim().isEmpty ? 'W001' : _workerQueryCtrl.text.trim())),
                onCsv: () async {
                  final q = me.role == MsafeRole.mineWorker ? me.id : (_workerQueryCtrl.text.trim().isEmpty ? 'W001' : _workerQueryCtrl.text.trim());
                  final msg = await repo.generateWorkerCsvReport(q, _period, onlyWorkerId: me.role == MsafeRole.mineWorker ? me.id : null);
                  if (mounted) setState(() => _statusMsg = msg);
                },
                extra: me.role.isStaff
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TextField(
                          controller: _workerQueryCtrl,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'Worker ID or name (default W001)',
                            hintStyle: const TextStyle(color: Colors.white54, fontSize: 12),
                            filled: true,
                            fillColor: MsafeColors.surfaceDark,
                            isDense: true,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                          ),
                        ),
                      )
                    : null,
              ),
              if (me.role.isStaff)
                _reportCard(
                  title: 'Shift Safety Report',
                  desc: 'Shift crew PPE compliance counts, alerts in window & active zone gas telemetry.',
                  onPdf: () => _downloadPdf('shift_safety_report'),
                  onCsv: () async {
                    final msg = await repo.downloadTeamCsvReport(_period);
                    if (mounted) setState(() => _statusMsg = msg);
                  },
                ),
              if (me.role.isOfficerOrManager)
                _reportCard(
                  title: 'DGMS PPE Statutory Register',
                  desc: 'Form IV-B / Rule 181 aligned non-compliance register & repeat offenders.',
                  onPdf: () => _downloadPdf('ppe_compliance_statutory'),
                ),
              if (me.role.isOfficerOrManager)
                _reportCard(
                  title: 'Mine Operations Summary',
                  desc: 'Mine-wide headcount, compliance rate, alerts by severity & peak zone gas levels.',
                  onPdf: () => _downloadPdf('mine_operations_summary'),
                ),
            ],
          ),
          if (_statusMsg.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_statusMsg, style: const TextStyle(color: MsafeColors.presentGreen, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }

  Widget _reportCard({required String title, required String desc, required VoidCallback onPdf, VoidCallback? onCsv, Widget? extra}) {
    return Container(
      width: 290,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: MsafeColors.surfaceElevated, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white.withValues(alpha: 0.08))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 4),
          Text(desc, style: const TextStyle(color: Colors.white60, fontSize: 12)),
          const SizedBox(height: 10),
          ?extra,
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: onPdf,
                icon: const Icon(Icons.picture_as_pdf, size: 15),
                label: const Text('PDF', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                style: ElevatedButton.styleFrom(backgroundColor: MsafeColors.yellow, foregroundColor: Colors.black),
              ),
              if (onCsv != null) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: onCsv,
                  icon: const Icon(Icons.table_chart_outlined, size: 15),
                  label: const Text('CSV', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  style: OutlinedButton.styleFrom(foregroundColor: MsafeColors.cyanAccent, side: BorderSide(color: MsafeColors.cyanAccent.withValues(alpha: 0.4))),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
