import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/msafe_repository.dart';
import '../../../data/services/realtime_alert_service.dart';
import '../../../domain/models.dart';
import '../../core/achievement_badges.dart';
import '../../core/dashboard_shell.dart';
import '../../core/msafe_charts.dart';
import '../../core/msafe_theme.dart';
import '../dashboard/standardized_views.dart';

class WorkerDashboardPage extends StatefulWidget {
  const WorkerDashboardPage({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<WorkerDashboardPage> createState() => _WorkerDashboardPageState();
}

class _WorkerDashboardPageState extends State<WorkerDashboardPage> {
  late int _tab = widget.initialTab;
  Map<String, dynamic>? _live;
  Map<String, dynamic>? _summary;
  List<ComplianceLogItem> _myLogs = [];
  List<Map<String, dynamic>> _notices = [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
    context.read<RealtimeAlertService>().onWorkerEvent = _load;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final user = context.read<AuthRepository>().user;
    if (user == null) return;
    final repo = context.read<MsafeRepository>();
    try {
      final results = await Future.wait([
        repo.getLatestReadings(),
        repo.getWorkerStatusSummary(user.id),
        repo.getComplianceLogs(workerId: user.id),
        repo.getMyNotifications(),
      ]);
      if (!mounted) return;
      setState(() {
        _live = results[0] as Map<String, dynamic>;
        _summary = results[1] as Map<String, dynamic>;
        _myLogs = results[2] as List<ComplianceLogItem>;
        _notices = results[3] as List<Map<String, dynamic>>;
      });
    } catch (_) {}
  }

  Future<void> _triggerSos(UserProfile me) async {
    try {
      final online = await context.read<MsafeRepository>().triggerSos(workerId: me.id, zoneId: me.assignedZone);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: MsafeColors.criticalRed,
          content: Text(online ? 'SOS distress alert sent to Shift In-Charge & Control Room!' : 'Offline: SOS queued for immediate sync'),
        ));
        _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthRepository>().user!;
    final tabs = [
      const MsafeNavTab(label: 'Safety Overview', icon: Icons.shield_outlined),
      const MsafeNavTab(label: 'My Entry Logs', icon: Icons.fact_check_outlined),
      MsafeNavTab(label: 'Alerts & Notices', icon: Icons.notifications_active_outlined, badgeCount: _notices.length),
      const MsafeNavTab(label: 'Reports & Profile', icon: Icons.badge_outlined),
    ];

    return MsafeDashboardShell(
      title: 'Personal Safety & Compliance',
      subtitle: '${me.name} (${me.id}) · ${me.shift} · ${(me.assignedZone ?? "").toUpperCase()}',
      tabs: tabs,
      selectedIndex: _tab,
      onSelectTab: (i) => setState(() => _tab = i),
      headerActions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ElevatedButton.icon(
            onPressed: () => _triggerSos(me),
            icon: const Icon(Icons.sos, size: 16),
            label: const Text('SOS', style: TextStyle(fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(backgroundColor: MsafeColors.criticalRed, foregroundColor: Colors.white),
          ),
        ),
      ],
      body: switch (_tab) {
        0 => _buildOverview(me),
        1 => ComplianceLogsView(workerIdFilter: me.id),
        2 => Column(
            children: [
              _noticesPanel(),
              const SizedBox(height: 14),
              const AlertsWorkspaceView(),
            ],
          ),
        _ => _buildReportsAndProfile(me),
      },
    );
  }

  Widget _buildOverview(UserProfile me) {
    final wearable = (_live?['wearables'] as Map?)?[me.id] as Map?;
    final helmet = (_live?['helmets'] as Map?)?[me.id] as Map?;
    final fall = (wearable?['mpu6050'] as Map?)?['fall_detected'] == true;
    final sos = wearable?['sos_triggered'] == true;
    final helmetWorn = helmet?['helmet_worn'] != false;

    final attToday = _summary?['attendance_today'] as Map?;
    final attSum = _summary?['attendance_summary'] as Map?;
    final ppeRec = _summary?['ppe_compliance_record'] as Map?;
    final health = _summary?['health'] as Map?;

    final present = (attSum?['days_present'] as num?)?.toInt() ?? 0;
    final absent = (attSum?['days_absent'] as num?)?.toInt() ?? 0;
    final nonComp = (ppeRec?['non_compliance_days'] as num?)?.toInt() ?? 0;
    final badges = (_summary?['achievements'] as List? ?? [])
        .map((e) => AchievementBadge.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();

    final latestScan = _myLogs.isNotEmpty ? _myLogs.first : null;

    return Column(
      children: [
        KpiGrid(
          cards: [
            KpiCard(
              label: 'Gate Clearance Today',
              value: attToday?['marked'] == true ? 'CLEARED' : 'PENDING',
              caption: attToday?['marked'] == true
                  ? '${attToday?['gate'] ?? "Turnstile"} · ${attToday?['entry_time'] ?? ""}'
                  : 'Complete turnstile PPE scan',
              icon: Icons.verified_user_outlined,
              accent: attToday?['marked'] == true ? MsafeColors.presentGreen : MsafeColors.nonComplianceAmber,
            ),
            KpiCard(
              label: 'Attendance Cycle',
              value: '$present Days',
              caption: '$absent absent in 30d cycle',
              icon: Icons.calendar_today_outlined,
              accent: MsafeColors.cyanAccent,
            ),
            KpiCard(
              label: 'PPE Standing',
              value: (ppeRec?['status'] ?? 'Good Standing').toString(),
              caption: '$nonComp non-compliance day(s)',
              icon: Icons.construction_outlined,
              accent: nonComp == 0 ? MsafeColors.presentGreen : MsafeColors.nonComplianceAmber,
            ),
            KpiCard(
              label: 'Personal Safety State',
              value: (health?['status'] ?? 'NORMAL').toString() == 'NORMAL' ? 'NORMAL' : 'ALERT',
              caption: helmet == null ? 'Helmet sensor standby' : (helmetWorn ? 'Helmet worn · Vitals clear' : 'HELMET REMOVED'),
              icon: Icons.health_and_safety_outlined,
              accent: (sos || fall || !helmetWorn) ? MsafeColors.criticalRed : MsafeColors.presentGreen,
            ),
          ],
        ),
        const SizedBox(height: 14),
        ResponsiveTwoColumn(
          left: SectionPanel(
            title: 'Latest 7-Point Gate PPE Check',
            subtitle: latestScan != null
                ? '${latestScan.gateId ?? "Turnstile"} · ${latestScan.geoLocation ?? ""}'
                : 'No gate scans recorded yet',
            child: latestScan == null
                ? const Text('Scan at shaft portal to verify PPE compliance.', style: TextStyle(color: Colors.white60))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PpeStatusBadgesRow(log: latestScan),
                      const SizedBox(height: 12),
                      Text('Timestamp: ${latestScan.timestamp}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                      if (latestScan.gpsLat != null && latestScan.gpsLng != null)
                        Text('GPS Coordinates: ${latestScan.gpsLat!.toStringAsFixed(4)}, ${latestScan.gpsLng!.toStringAsFixed(4)}',
                            style: const TextStyle(color: MsafeColors.cyanAccent, fontSize: 12)),
                    ],
                  ),
          ),
          right: SectionPanel(
            title: 'Wearable & Helmet Telemetry',
            subtitle: 'Live ESP32 + In-Helmet status',
            child: Column(
              children: [
                Row(
                  children: [
                    _vitalTile('Heart Rate', wearable != null ? '${wearable['heart_rate']} bpm' : '–', Colors.white),
                    _vitalTile('SpO2', wearable != null ? '${wearable['spo2']}%' : '–', MsafeColors.cyanAccent),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _vitalTile('Fall Sensor', wearable == null ? '–' : (fall ? 'IMPACT' : 'Normal'), fall ? MsafeColors.criticalRed : MsafeColors.presentGreen),
                    _vitalTile('Helmet Wear', helmet == null ? '–' : (helmetWorn ? 'Worn' : 'Removed'), helmetWorn ? MsafeColors.presentGreen : MsafeColors.criticalRed),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        ResponsiveTwoColumn(
          left: SectionPanel(
            title: 'Attendance & Compliance Ratio',
            subtitle: 'Rolling 30-day breakdown',
            child: Row(
              children: [
                AttendanceDonutChart(present: present, absent: absent, nonCompliance: nonComp),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _rowStat(MsafeColors.presentGreen, 'Present Days', '$present'),
                      const SizedBox(height: 8),
                      _rowStat(MsafeColors.absentRed, 'Absent Days', '$absent'),
                      const SizedBox(height: 8),
                      _rowStat(MsafeColors.nonComplianceAmber, 'PPE Non-Compliance Days', '$nonComp'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          right: SectionPanel(
            title: 'Safety Achievements',
            subtitle: 'Earned automatically from verified compliant shifts',
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: badges.map((b) => AchievementBadgeTile(badge: b, size: 64)).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _noticesPanel() {
    return SectionPanel(
      title: 'Supervisor Commendations & Advisories',
      subtitle: 'Messages issued by your Shift In-Charge or Safety Officer',
      child: _notices.isEmpty
          ? const Text('No supervisor notices on record.', style: TextStyle(color: Colors.white60))
          : Column(
              children: _notices.map((n) {
                final isCmd = n['type'] == 'COMMENDATION';
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: MsafeColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: (isCmd ? MsafeColors.presentGreen : MsafeColors.nonComplianceAmber).withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: [
                      Icon(isCmd ? Icons.workspace_premium : Icons.warning_amber_rounded, color: isCmd ? MsafeColors.yellow : MsafeColors.nonComplianceAmber),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(n['title']?.toString() ?? '', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                            Text(n['message']?.toString() ?? '', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                            Text('Issued by ${n['issued_by'] ?? "Supervisor"}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildReportsAndProfile(UserProfile me) {
    return Column(
      children: [
        SectionPanel(
          title: 'Worker Profile & Assigned Hardware',
          subtitle: 'Registered personnel record',
          child: Wrap(
            spacing: 16,
            runSpacing: 10,
            children: [
              _profileField('Worker ID', me.id),
              _profileField('RFID Tag', me.rfidTag ?? '-'),
              _profileField('Shift', me.shift),
              _profileField('Working Zone', me.workingArea),
              _profileField('Phone', me.phone),
              _profileField('DOB', me.dob),
              _profileField('Blood Group', me.bloodGroup),
              _profileField('Address', me.address),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const ReportsWorkspaceView(),
      ],
    );
  }

  Widget _profileField(String label, String val) {
    return SizedBox(
      width: 240,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11.5)),
          const SizedBox(height: 2),
          Text(val.isEmpty ? '—' : val, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5)),
        ],
      ),
    );
  }

  Widget _vitalTile(String label, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: MsafeColors.surfaceElevated, borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _rowStat(Color dot, String label, String val) {
    return Row(
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13))),
        Text(val, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
      ],
    );
  }
}

class WorkerProfilePage extends StatelessWidget {
  const WorkerProfilePage({super.key});

  @override
  Widget build(BuildContext context) => const WorkerDashboardPage(initialTab: 3);
}
