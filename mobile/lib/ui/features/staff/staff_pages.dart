import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/msafe_repository.dart';
import '../../../domain/models.dart';
import '../../core/msafe_theme.dart';
import '../../core/msafe_widgets.dart';
import '../chatbot/chatbot_sheet.dart';
import '../deliverables/alerts_logs_analytics_sheets.dart';

class StaffHomePage extends StatefulWidget {
  const StaffHomePage({super.key});

  @override
  State<StaffHomePage> createState() => _StaffHomePageState();
}

class _StaffHomePageState extends State<StaffHomePage> {
  String _period = 'weekly';
  bool _onDuty = true;
  Map<String, dynamic>? _teamSummary;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<MsafeRepository>().getTeamSummary(_period);
      if (mounted) setState(() => _teamSummary = res);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthRepository>().user!;
    final isSafety = me.role == MsafeRole.safetyOfficer;
    final metrics = _teamSummary?['metrics'] as Map?;
    final active = metrics?['active_workers_on_duty']?.toString() ?? '–';
    final total = (metrics?['total_registered_workers'] as num?)?.toInt();
    final activeInt = (metrics?['active_workers_on_duty'] as num?)?.toInt();
    final absent = (total != null && activeInt != null) ? '${total - activeInt}' : '–';
    final nonComp = metrics?['non_compliant_scans']?.toString() ?? '–';

    return MsafeScreenShell(
      dark: false,
      floatingActionButton: const ChatbotFab(),
      child: Column(
        children: [
          StaffHeader(name: me.name, onAvatarTap: () => context.go('${me.role.homeRoute}/profile')),
          const SizedBox(height: 14),
          GlassCard(
            radius: 32,
            plain: true,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: ValueBox(label: me.role.idLabel, value: me.id)),
                    const SizedBox(width: 10),
                    Expanded(child: ValueBox(label: 'Role', value: me.designation.isNotEmpty ? me.designation : me.role.label)),
                    const SizedBox(width: 8),
                    Switch(
                      value: _onDuty,
                      activeThumbColor: MsafeColors.cardTeal,
                      activeTrackColor: MsafeColors.presentGreen,
                      onChanged: (v) => setState(() => _onDuty = v),
                    ),
                  ],
                ),
                if (isSafety) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: MsafePill(label: 'Create Workers', active: true, onTap: () => context.go('/create/worker'))),
                      const SizedBox(width: 10),
                      Expanded(child: MsafePill(label: 'Create Shift In Charge', active: true, onTap: () => context.go('/create/shift-in-charge'))),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    MsafePill(label: 'Alerts', active: true, onTap: () => openAlertsSheet(context)),
                    MsafePill(label: 'Entry Logs', active: true, onTap: () => openComplianceLogsSheet(context)),
                    MsafePill(label: 'Risk & Champions', active: true, onTap: () => openPredictiveAnalyticsSheet(context)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ReportSearchCard(
            light: true,
            placeholder: isSafety ? 'search by id or name or shift' : 'search by id or name',
            onGenerate: (q) => context.read<MsafeRepository>().generateWorkerCsvReport(q, _period),
          ),
          const SizedBox(height: 14),
          SummaryPanel(
            light: true,
            present: active,
            absent: absent,
            nonCompliance: nonComp,
            period: _period,
            onPeriod: (p) {
              setState(() => _period = p);
              _load();
            },
            onGenerateCsv: () async {
              final msg = await context.read<MsafeRepository>().downloadTeamCsvReport(_period);
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
            },
            onGeneratePdf: () async {
              final type = isSafety ? 'ppe_compliance_statutory' : 'shift_safety_report';
              final msg = await context.read<MsafeRepository>().downloadStandardPdf(type: type, period: _period);
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
            },
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              TextButton(
                onPressed: () => context.go('${me.role.homeRoute}/profile'),
                child: const Text('Profile', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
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
}

class StaffProfilePage extends StatefulWidget {
  const StaffProfilePage({super.key});

  @override
  State<StaffProfilePage> createState() => _StaffProfilePageState();
}

class _StaffProfilePageState extends State<StaffProfilePage> {
  String _period = 'weekly';
  Map<String, dynamic>? _teamSummary;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<MsafeRepository>().getTeamSummary(_period);
      if (mounted) setState(() => _teamSummary = res);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthRepository>().user!;
    final metrics = _teamSummary?['metrics'] as Map?;
    final present = metrics?['active_workers_on_duty']?.toString() ?? '–';
    final total = (metrics?['total_registered_workers'] as num?)?.toInt();
    final activeInt = (metrics?['active_workers_on_duty'] as num?)?.toInt();
    final absent = (total != null && activeInt != null) ? '${total - activeInt}' : '–';
    final nonComp = metrics?['non_compliant_scans']?.toString() ?? '–';

    return MsafeScreenShell(
      dark: false,
      floatingActionButton: const ChatbotFab(),
      child: Column(
        children: [
          StaffHeader(name: me.name),
          const SizedBox(height: 14),
          GlassCard(
            radius: 32,
            plain: true,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: ValueBox(label: me.role.idLabel, value: me.id)),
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
                if (me.role == MsafeRole.safetyOfficer) ...[
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: MsafePill(label: 'Create Workers', active: true, onTap: () => context.go('/create/worker'))),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          SummaryPanel(
            light: true,
            present: present,
            absent: absent,
            nonCompliance: nonComp,
            period: _period,
            onPeriod: (p) {
              setState(() => _period = p);
              _load();
            },
            onGenerateCsv: () => context.read<MsafeRepository>().downloadTeamCsvReport(_period),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              TextButton(
                onPressed: () => context.go(me.role.homeRoute),
                child: const Text('Home', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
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
}

class ManagerPage extends StatefulWidget {
  const ManagerPage({super.key});

  @override
  State<ManagerPage> createState() => _ManagerPageState();
}

class _ManagerPageState extends State<ManagerPage> {
  List<UserProfile> _staff = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await context.read<MsafeRepository>().getStaffDirectory();
      if (mounted) setState(() { _staff = list; _loading = false; _error = null; });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = e.toString(); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthRepository>().user!;

    return MsafeScreenShell(
      dark: false,
      floatingActionButton: const ChatbotFab(),
      child: Column(
        children: [
          StaffHeader(name: me.name),
          const SizedBox(height: 14),
          GlassCard(
            radius: 32,
            plain: true,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: ValueBox(label: 'Mine Manager ID', value: me.id)),
                    const SizedBox(width: 12),
                    Expanded(child: ValueBox(label: 'Name', value: me.name)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: ValueBox(label: 'Role', value: me.designation.isNotEmpty ? me.designation : 'Mine Manager')),
                    const SizedBox(width: 12),
                    Expanded(child: ValueBox(label: 'Phone Number', value: me.phone)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: ValueBox(label: 'DOB', value: me.dob)),
                    const SizedBox(width: 12),
                    Expanded(child: ValueBox(label: 'Shift', value: me.shift)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: ValueBox(label: 'Blood Group', value: me.bloodGroup)),
                    const SizedBox(width: 12),
                    Expanded(child: ValueBox(label: 'Address', value: me.address)),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: MsafePill(label: 'Create Safety Officer', active: true, onTap: () => context.go('/create/safety-officer'))),
                    const SizedBox(width: 10),
                    Expanded(child: MsafePill(label: 'Shift In Charge', active: true, onTap: () => context.go('/create/shift-in-charge'))),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    MsafePill(label: 'Alerts', active: true, onTap: () => openAlertsSheet(context)),
                    MsafePill(label: 'Entry Logs', active: true, onTap: () => openComplianceLogsSheet(context)),
                    MsafePill(label: 'Risk & Champions', active: true, onTap: () => openPredictiveAnalyticsSheet(context)),
                    MsafePill(
                      label: 'Mine PDF',
                      active: true,
                      onTap: () async {
                        final msg = await context.read<MsafeRepository>().downloadStandardPdf(type: 'mine_operations_summary', period: 'monthly');
                        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassCard(
            radius: 32,
            plain: true,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Officers & Shift In Charge', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                if (_loading)
                  const Text('Loading…', style: TextStyle(color: Colors.white70))
                else if (_error != null)
                  Text('Could not load staff: $_error', style: const TextStyle(color: Colors.white70))
                else
                  ..._staff.where((s) => s.role != MsafeRole.mineManager).map((s) {
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white24))),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              Text(s.shift.isEmpty ? '—' : s.shift, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(s.designation.isNotEmpty ? s.designation : s.role.label, style: const TextStyle(color: Colors.white, fontSize: 12)),
                              Text(s.id, style: const TextStyle(color: Colors.white, fontSize: 12, fontFamily: 'monospace')),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () async {
                await context.read<AuthRepository>().logout();
                if (context.mounted) context.go('/roles');
              },
              child: const Text('Log out', style: TextStyle(color: Colors.black87, decoration: TextDecoration.underline)),
            ),
          ),
        ],
      ),
    );
  }
}
