import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/msafe_repository.dart';
import '../../../data/services/realtime_alert_service.dart';
import '../../../domain/models.dart';
import '../../core/dashboard_shell.dart';
import '../../core/msafe_charts.dart';
import '../../core/msafe_theme.dart';
import '../dashboard/standardized_views.dart';

class StaffHomePage extends StatefulWidget {
  const StaffHomePage({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<StaffHomePage> createState() => _StaffHomePageState();
}

class _StaffHomePageState extends State<StaffHomePage> {
  late int _tab = widget.initialTab;
  String _period = 'monthly';
  Map<String, dynamic>? _summary;
  Map<String, dynamic>? _analytics;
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
    final repo = context.read<MsafeRepository>();
    try {
      final results = await Future.wait([
        repo.getTeamSummary(_period),
        repo.getAnalytics(),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = results[0];
        _analytics = results[1];
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthRepository>().user!;
    final realtime = context.watch<RealtimeAlertService>();
    final openAlerts = realtime.liveAlerts.where((a) => !a.resolved).length;
    final isSafety = me.role == MsafeRole.safetyOfficer;
    final isManager = me.role == MsafeRole.mineManager;

    final tabs = [
      const MsafeNavTab(label: 'Overview', icon: Icons.dashboard_outlined),
      MsafeNavTab(label: 'Alerts', icon: Icons.warning_amber_rounded, badgeCount: openAlerts),
      const MsafeNavTab(label: 'Entry Logs', icon: Icons.fact_check_outlined),
      const MsafeNavTab(label: 'Risk & Champions', icon: Icons.analytics_outlined),
      if (isSafety || isManager) const MsafeNavTab(label: 'Workforce', icon: Icons.groups_outlined),
      const MsafeNavTab(label: 'Reports', icon: Icons.description_outlined),
    ];

    final clampedTab = _tab.clamp(0, tabs.length - 1);

    return MsafeDashboardShell(
      title: switch (me.role) {
        MsafeRole.shiftIncharge => 'Shift In-Charge Command',
        MsafeRole.safetyOfficer => 'Safety Officer Compliance Console',
        MsafeRole.mineManager => 'Mine Manager Executive Operations',
        MsafeRole.mineWorker => 'Worker Portal',
      },
      subtitle: '${me.name} (${me.id}) · ${me.shift.isEmpty ? "All Shifts" : me.shift}${me.assignedZone != null ? " · ${me.assignedZone!.toUpperCase()}" : ""}',
      tabs: tabs,
      selectedIndex: clampedTab,
      onSelectTab: (i) => setState(() => _tab = i),
      headerActions: [
        DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _period,
            dropdownColor: MsafeColors.surfaceDark,
            style: const TextStyle(color: MsafeColors.yellow, fontWeight: FontWeight.bold, fontSize: 12.5),
            items: const [
              DropdownMenuItem(value: 'daily', child: Text('Daily (24h)')),
              DropdownMenuItem(value: 'weekly', child: Text('Weekly (7d)')),
              DropdownMenuItem(value: 'monthly', child: Text('Monthly (30d)')),
              DropdownMenuItem(value: 'all', child: Text('All Records')),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() => _period = v);
                _load();
              }
            },
          ),
        ),
        IconButton(
          tooltip: 'Refresh dashboard',
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
        ),
      ],
      body: _buildTabBody(clampedTab, me),
    );
  }

  Widget _buildTabBody(int tabIndex, UserProfile me) {
    final isSupervisor = me.role.isOfficerOrManager;
    if (tabIndex == 0) return _buildOverview(me);
    if (tabIndex == 1) return const AlertsWorkspaceView();
    if (tabIndex == 2) return const ComplianceLogsView();
    if (tabIndex == 3) return const RiskAndChampionsView();
    if (isSupervisor && tabIndex == 4) return const WorkforceDirectoryView();
    return const ReportsWorkspaceView();
  }

  Widget _buildOverview(UserProfile me) {
    final metrics = _summary?['metrics'] as Map? ?? {};
    final analyticsSummary = _analytics?['summary'] as Map? ?? {};
    final ppeItems = (_summary?['ppe_item_breakdown'] as List? ?? []).cast<Map<String, dynamic>>();
    final dailyTrend = (_summary?['daily_trend'] as List? ?? []).cast<Map<String, dynamic>>();
    final allZones = (_summary?['zone_breakdown'] as List? ?? []).cast<Map<String, dynamic>>();
    final visibleZones = (me.role == MsafeRole.shiftIncharge && me.assignedZone != null)
        ? allZones.where((z) => z['zone_id'] == me.assignedZone).toList()
        : allZones;

    final rate = (metrics['ppe_compliance_rate'] as num?)?.toInt() ?? 100;
    final compliant = (metrics['compliant_scans'] as num?)?.toInt() ?? 0;
    final nonCompliant = (metrics['non_compliant_scans'] as num?)?.toInt() ?? 0;
    final activeWorkers = (metrics['active_workers_on_duty'] as num?)?.toInt() ?? 0;
    final totalWorkers = (metrics['total_registered_workers'] as num?)?.toInt() ?? 0;
    final unresolvedAlerts = (metrics['unresolved_distress_count'] as num?)?.toInt() ?? 0;
    final criticalAlerts = (metrics['critical_incidents_count'] as num?)?.toInt() ?? 0;
    final repeatOffenders = (analyticsSummary['repeat_offenders_count'] as num?)?.toInt() ?? 0;
    final champions = (analyticsSummary['safety_champions_count'] as num?)?.toInt() ?? 0;
    final avgRisk = (analyticsSummary['average_mine_risk_score'] as num?)?.toInt() ?? 0;

    final kpis = switch (me.role) {
      MsafeRole.shiftIncharge => [
          KpiCard(label: 'Shift Crew On Duty', value: '$activeWorkers / $totalWorkers', caption: me.shift, icon: Icons.groups_outlined, accent: MsafeColors.cyanAccent),
          KpiCard(label: 'Shift PPE Compliance', value: '$rate%', caption: '$compliant cleared · $nonCompliant denied', icon: Icons.verified_outlined, accent: rate >= 85 ? MsafeColors.presentGreen : MsafeColors.nonComplianceAmber),
          KpiCard(label: 'Open Shift Alerts', value: '$unresolvedAlerts', caption: '$criticalAlerts critical incidents', icon: Icons.warning_amber_rounded, accent: unresolvedAlerts > 0 ? MsafeColors.criticalRed : MsafeColors.presentGreen),
          KpiCard(label: 'Shift Avg Risk Index', value: '$avgRisk / 100', caption: '$repeatOffenders repeat offender(s)', icon: Icons.shield_outlined, accent: avgRisk >= 55 ? MsafeColors.nonComplianceAmber : MsafeColors.presentGreen),
        ],
      MsafeRole.safetyOfficer => [
          KpiCard(label: 'Mine PPE Compliance', value: '$rate%', caption: '$compliant cleared · $nonCompliant violations', icon: Icons.verified_user_outlined, accent: rate >= 85 ? MsafeColors.presentGreen : MsafeColors.nonComplianceAmber),
          KpiCard(label: 'Unresolved Alerts', value: '$unresolvedAlerts', caption: '$criticalAlerts critical incidents logged', icon: Icons.notifications_active_outlined, accent: unresolvedAlerts > 0 ? MsafeColors.criticalRed : MsafeColors.presentGreen),
          KpiCard(label: 'Repeat Offenders', value: '$repeatOffenders', caption: 'Flagged >= 2 gate violations', icon: Icons.report_problem_outlined, accent: repeatOffenders > 0 ? MsafeColors.criticalRed : MsafeColors.presentGreen),
          KpiCard(label: 'Safety Champions', value: '$champions', caption: 'Zero-violation streak leaders', icon: Icons.emoji_events_outlined, accent: MsafeColors.yellow),
        ],
      _ => [
          KpiCard(label: 'Active Workforce', value: '$activeWorkers / $totalWorkers', caption: 'Registered miners in scope', icon: Icons.engineering_outlined, accent: MsafeColors.cyanAccent),
          KpiCard(label: 'Mine Compliance Rate', value: '$rate%', caption: '${metrics['total_ppe_scans'] ?? 0} total portal scans', icon: Icons.verified_outlined, accent: rate >= 85 ? MsafeColors.presentGreen : MsafeColors.nonComplianceAmber),
          KpiCard(label: 'Average Risk Index', value: '$avgRisk / 100', caption: '${analyticsSummary['high_risk_workers_count'] ?? 0} high-risk miners', icon: Icons.analytics_outlined, accent: avgRisk >= 55 ? MsafeColors.nonComplianceAmber : MsafeColors.presentGreen),
          KpiCard(label: 'Critical & Open Alerts', value: '$criticalAlerts / $unresolvedAlerts', caption: '$champions safety champions active', icon: Icons.warning_rounded, accent: unresolvedAlerts > 0 ? MsafeColors.criticalRed : MsafeColors.presentGreen),
        ],
    };

    return Column(
      children: [
        KpiGrid(cards: kpis),
        const SizedBox(height: 14),
        ResponsiveTwoColumn(
          left: SectionPanel(
            title: 'PPE Compliance & 7-Item Breakdown',
            subtitle: 'Gate verification pass/fail rates per mandatory item',
            child: Column(
              children: [
                ComplianceGaugeChart(
                  ratePercent: rate,
                  compliantCount: compliant,
                  nonCompliantCount: nonCompliant,
                  subtitle: me.role == MsafeRole.shiftIncharge ? 'Shift Gate Clearance' : 'Mine-Wide Gate Clearance',
                ),
                const SizedBox(height: 18),
                PpeItemBreakdownChart(items: ppeItems),
              ],
            ),
          ),
          right: Column(
            children: [
              SectionPanel(
                title: '7-Day Compliance Trend',
                subtitle: 'Daily cleared vs. non-compliant scans from ppe_entry_logs',
                child: DailyTrendBarChart(days: dailyTrend),
              ),
              const SizedBox(height: 14),
              SectionPanel(
                title: 'Predictive Risk Distribution',
                subtitle: 'Workforce risk tier breakdown (0–100 scale)',
                child: RiskTierDistributionBar(
                  high: (analyticsSummary['high_risk_workers_count'] as num?)?.toInt() ?? 0,
                  moderate: (analyticsSummary['moderate_risk_workers_count'] as num?)?.toInt() ?? 0,
                  low: (analyticsSummary['low_risk_workers_count'] as num?)?.toInt() ?? 0,
                  averageScore: avgRisk,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SectionPanel(
          title: me.role == MsafeRole.shiftIncharge ? 'Assigned Zone Atmospheric Telemetry' : 'Subterranean Zone Telemetry Grid',
          subtitle: 'Latest gas (CH4, CO, Smoke) & thermal readings from environment_readings',
          child: ZoneEnvironmentGrid(zones: visibleZones),
        ),
      ],
    );
  }
}

class StaffProfilePage extends StatelessWidget {
  const StaffProfilePage({super.key});

  @override
  Widget build(BuildContext context) => const StaffHomePage(initialTab: 0);
}

class ManagerPage extends StatelessWidget {
  const ManagerPage({super.key});

  @override
  Widget build(BuildContext context) => const StaffHomePage(initialTab: 0);
}
