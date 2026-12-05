import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/msafe_repository.dart';
import '../../../data/services/realtime_alert_service.dart';
import '../../../domain/models.dart';
import '../../core/achievement_badges.dart';
import '../../core/msafe_theme.dart';
import '../../core/msafe_widgets.dart';
import '../chatbot/chatbot_sheet.dart';
import '../deliverables/alerts_logs_analytics_sheets.dart';

class WorkerDashboardPage extends StatefulWidget {
  const WorkerDashboardPage({super.key});

  @override
  State<WorkerDashboardPage> createState() => _WorkerDashboardPageState();
}

class _WorkerDashboardPageState extends State<WorkerDashboardPage> {
  String _period = 'weekly';
  Map<String, dynamic>? _live;
  Map<String, dynamic>? _summary;
  List<Map<String, dynamic>> _notices = [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _load());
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
        repo.getMyNotifications(),
      ]);
      if (!mounted) return;
      setState(() {
        _live = results[0] as Map<String, dynamic>;
        _summary = results[1] as Map<String, dynamic>;
        _notices = results[2] as List<Map<String, dynamic>>;
      });
    } catch (_) {}
  }

  Future<void> _triggerSos(UserProfile me) async {
    try {
      final online = await context.read<MsafeRepository>().triggerSos(workerId: me.id, zoneId: me.assignedZone);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: MsafeColors.criticalRed,
          content: Text(online ? 'SOS distress alert broadcast to supervisors!' : 'Offline: SOS queued for immediate sync'),
        ));
        _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthRepository>();
    final me = auth.user!;
    final wearable = (_live?['wearables'] as Map?)?[me.id] as Map?;
    final helmet = (_live?['helmets'] as Map?)?[me.id] as Map?;
    final fall = (wearable?['mpu6050'] as Map?)?['fall_detected'] == true;
    final sos = wearable?['sos_triggered'] == true;
    final helmetWorn = helmet?['helmet_worn'] != false;

    final attSummary = _summary?['attendance_summary'] as Map?;
    final ppeSummary = _summary?['ppe_compliance_record'] as Map?;
    final present = attSummary?['days_present']?.toString() ?? '–';
    final absent = attSummary?['days_absent']?.toString() ?? '–';
    final nonComp = ppeSummary?['non_compliance_days']?.toString() ?? '–';

    final badges = (_summary?['achievements'] as List? ?? [])
        .map((e) => AchievementBadge.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();

    final initials = me.name.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).take(2).map((e) => e[0].toUpperCase()).join();

    return MsafeScreenShell(
      dark: true,
      floatingActionButton: const ChatbotFab(),
      child: Column(
        children: [
          GestureDetector(
            onTap: () => context.go('/worker/profile'),
            child: BrandHeader(title: me.name.toUpperCase()),
          ),
          const SizedBox(height: 12),
          GlassCard(
            radius: 40,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => context.go('/worker/profile'),
                  child: Container(
                    width: 132,
                    height: 142,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(36)),
                    child: Text(initials, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold, color: MsafeColors.cardTeal)),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: [
                      ValueBox(label: 'Worker ID', value: me.id),
                      const SizedBox(height: 10),
                      ValueBox(label: 'Shift', value: me.shift),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassCard(
            radius: 40,
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Row(
                  children: [
                    _vitalCell('Heart Rate', wearable != null ? '${wearable['heart_rate']} bpm' : '–'),
                    _vitalCell('SPO2', wearable != null ? '${wearable['spo2']}%' : '–'),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _statusCell('FALL DETECTION', wearable == null ? '–' : (fall ? 'ALERT' : 'normal'), fall),
                    _statusCell('SOS ALERT', wearable == null ? '–' : (sos ? 'ALERT' : 'normal'), sos),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Helmet Status', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                Text(
                  helmet == null ? '–' : (helmetWorn ? 'Worn' : 'Removed'),
                  style: TextStyle(color: helmet != null && !helmetWorn ? MsafeColors.alertCoral : Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    MsafePill(label: 'Alerts', active: true, onTap: () => openAlertsSheet(context)),
                    MsafePill(label: 'Entry Logs', active: true, onTap: () => openComplianceLogsSheet(context)),
                    ElevatedButton.icon(
                      onPressed: () => _triggerSos(me),
                      icon: const Icon(Icons.sos, size: 16),
                      label: const Text('SOS', style: TextStyle(fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(backgroundColor: MsafeColors.criticalRed, foregroundColor: Colors.white, shape: const StadiumBorder()),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_notices.isNotEmpty) ...[
            const SizedBox(height: 12),
            GlassCard(
              radius: 28,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_notices.first['title']?.toString() ?? 'Supervisor Notice', style: const TextStyle(color: MsafeColors.yellow, fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(_notices.first['message']?.toString() ?? '', style: const TextStyle(color: Colors.white, fontSize: 13)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          ReportSearchCard(
            onGenerate: (q) => context.read<MsafeRepository>().generateWorkerCsvReport(q, _period, onlyWorkerId: me.id),
          ),
          const SizedBox(height: 14),
          SummaryPanel(
            present: present,
            absent: absent,
            nonCompliance: nonComp,
            period: _period,
            onPeriod: (p) => setState(() => _period = p),
            onGenerateCsv: () => context.read<MsafeRepository>().generateWorkerCsvReport(me.id, _period, onlyWorkerId: me.id),
            onGeneratePdf: () async {
              final msg = await context.read<MsafeRepository>().downloadStandardPdf(type: 'individual_compliance', period: _period, workerId: me.id);
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
            },
          ),
          const SizedBox(height: 14),
          GlassCard(
            radius: 32,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const MsafePill(label: 'Achievements', active: true, onTap: null, fontSize: 16),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 16,
                  runSpacing: 14,
                  alignment: WrapAlignment.center,
                  children: (badges.isNotEmpty
                          ? badges
                          : const [
                              AchievementBadge(kind: 'attendance', label: 'Perfect attendance', unlocked: true, reason: 'Compliant shift attendance'),
                              AchievementBadge(kind: 'warning', label: 'Hazard spotter', unlocked: true, reason: 'Zero unresolved flags'),
                              AchievementBadge(kind: 'drop', label: 'Zero incidents', unlocked: true, reason: 'Zero PPE violations'),
                              AchievementBadge(kind: 'shield', label: 'Safety champion', unlocked: true, reason: 'Good compliance standing'),
                              AchievementBadge(kind: 'rise', label: 'Streak climber', unlocked: true, reason: 'Safe streak active'),
                              AchievementBadge(kind: 'helmet', label: 'Full PPE', unlocked: true, reason: 'Latest scan verified'),
                            ])
                      .map((b) => AchievementBadgeTile(badge: b))
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              TextButton(
                onPressed: () => context.go('/worker/profile'),
                child: const Text('Profile', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, decoration: TextDecoration.underline, decorationColor: Colors.white)),
              ),
              TextButton(
                onPressed: () async {
                  await context.read<AuthRepository>().logout();
                  if (context.mounted) context.go('/roles');
                },
                child: const Text('Log out', style: TextStyle(color: Colors.white70, decoration: TextDecoration.underline, decorationColor: Colors.white70)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _vitalCell(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 15)),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _statusCell(String label, String value, bool alert) {
    return Expanded(
      child: Column(
        children: [
          Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
          Text(value, style: TextStyle(color: alert ? MsafeColors.alertCoral : Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class WorkerProfilePage extends StatefulWidget {
  const WorkerProfilePage({super.key});

  @override
  State<WorkerProfilePage> createState() => _WorkerProfilePageState();
}

class _WorkerProfilePageState extends State<WorkerProfilePage> {
  Map<String, dynamic>? _summary;

  @override
  void initState() {
    super.initState();
    final me = context.read<AuthRepository>().user;
    if (me != null) {
      context.read<MsafeRepository>().getWorkerStatusSummary(me.id).then((res) {
        if (mounted) setState(() => _summary = res);
      }).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthRepository>().user!;
    final att = _summary?['attendance_summary'] as Map?;
    final ppe = _summary?['ppe_compliance_record'] as Map?;
    final present = (att?['days_present'] as num?)?.toInt() ?? 0;
    final absent = (att?['days_absent'] as num?)?.toInt() ?? 0;
    final nonComp = (ppe?['non_compliance_days'] as num?)?.toInt() ?? 0;
    final badges = (_summary?['achievements'] as List? ?? [])
        .map((e) => AchievementBadge.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();

    return MsafeScreenShell(
      dark: false,
      floatingActionButton: const ChatbotFab(),
      child: Column(
        children: [
          StaffHeader(name: me.name),
          const SizedBox(height: 16),
          GlassCard(
            radius: 32,
            plain: true,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: ValueBox(label: 'Worker ID', value: me.id)),
                    const SizedBox(width: 12),
                    Expanded(child: ValueBox(label: 'Shift', value: me.shift)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: ValueBox(label: 'DOB', value: me.dob)),
                    const SizedBox(width: 12),
                    Expanded(child: ValueBox(label: 'Phone Number', value: me.phone)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: ValueBox(label: 'Blood Group', value: me.bloodGroup)),
                    const SizedBox(width: 12),
                    Expanded(child: ValueBox(label: 'Working Area', value: me.workingArea)),
                  ],
                ),
                const SizedBox(height: 10),
                ValueBox(label: 'Address', value: me.address),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlassCard(
            radius: 32,
            plain: true,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    DonutChart(present: present, absent: absent, nonCompliance: nonComp),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Performance Analytics', style: TextStyle(color: Colors.white, fontSize: 14)),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _miniStat('Present', '$present', MsafeColors.presentGreen),
                              _miniStat('Absent', '$absent', const Color(0xFFFFB0B0)),
                              _miniStat('Non-Compl.', '$nonComp', MsafeColors.yellowSoft),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const MsafePill(label: 'Achievements', active: true, onTap: null),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 14,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: badges.map((b) => AchievementBadgeTile(badge: b, size: 68)).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              TextButton(
                onPressed: () => context.go('/worker'),
                child: const Text('Dashboard', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
              ),
              TextButton(
                onPressed: () async {
                  await context.read<AuthRepository>().logout();
                  if (context.mounted) context.go('/roles');
                },
                child: const Text('Log out', style: TextStyle(color: Colors.black87, decoration: TextDecoration.underline)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold)),
        Text(value, style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
