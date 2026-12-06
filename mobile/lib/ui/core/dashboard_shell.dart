import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/services/offline_sync_service.dart';
import '../../data/services/realtime_alert_service.dart';
import '../../domain/models.dart';
import '../features/chatbot/chatbot_sheet.dart';
import 'msafe_theme.dart';
import 'msafe_widgets.dart';

class MsafeNavTab {
  const MsafeNavTab({
    required this.label,
    required this.icon,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final int badgeCount;
}

/// Adaptive shell that switches between a Web/Desktop sidebar + multi-column workspace (>= 900px)
/// and a compact Mobile scaffold + bottom NavigationBar (< 900px), using LayoutBuilder.
class MsafeDashboardShell extends StatelessWidget {
  const MsafeDashboardShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelectTab,
    required this.body,
    this.headerActions = const [],
  });

  final String title;
  final String subtitle;
  final List<MsafeNavTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelectTab;
  final Widget body;
  final List<Widget> headerActions;

  static const double desktopMinWidth = 900.0;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthRepository>().user!;
    // Chatbot strictly restricted to Shift In-Charge, Safety Officer, and Mine Manager
    final showChatbot = user.role.isStaff;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= desktopMinWidth;

        if (isDesktop) {
          return Scaffold(
            backgroundColor: MsafeColors.canvasDark,
            floatingActionButton: showChatbot ? const ChatbotFab() : null,
            body: Row(
              children: [
                _SidebarRail(
                  user: user,
                  tabs: tabs,
                  selectedIndex: selectedIndex,
                  onSelectTab: onSelectTab,
                ),
                Expanded(
                  child: Column(
                    children: [
                      const OfflineSyncBanner(),
                      _DesktopTopBar(
                        title: title,
                        subtitle: subtitle,
                        user: user,
                        actions: headerActions,
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(24, 20, 24, 88),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1320),
                              child: body,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // Mobile layout (< 900px)
        return Scaffold(
          backgroundColor: MsafeColors.canvasDark,
          floatingActionButton: showChatbot ? const ChatbotFab() : null,
          appBar: AppBar(
            backgroundColor: MsafeColors.sidebarBg,
            elevation: 0,
            titleSpacing: 12,
            title: Row(
              children: [
                Image.asset('assets/images/logo-mark.png', width: 32, height: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: Colors.white)),
                      Text('${user.name} · ${user.role.label}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.white60)),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              ...headerActions,
              IconButton(
                tooltip: 'Log out',
                icon: const Icon(Icons.logout_rounded, color: Colors.white70, size: 20),
                onPressed: () async {
                  await context.read<AuthRepository>().logout();
                  if (context.mounted) context.go('/roles');
                },
              ),
            ],
          ),
          body: Column(
            children: [
              const OfflineSyncBanner(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                  child: body,
                ),
              ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            backgroundColor: MsafeColors.sidebarBg,
            indicatorColor: MsafeColors.yellowSoft.withValues(alpha: 0.22),
            selectedIndex: selectedIndex,
            onDestinationSelected: onSelectTab,
            labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
            destinations: tabs.map((t) {
              return NavigationDestination(
                icon: Badge(
                  isLabelVisible: t.badgeCount > 0,
                  label: Text('${t.badgeCount}'),
                  child: Icon(t.icon, color: Colors.white70),
                ),
                selectedIcon: Badge(
                  isLabelVisible: t.badgeCount > 0,
                  label: Text('${t.badgeCount}'),
                  child: Icon(t.icon, color: MsafeColors.yellow),
                ),
                label: t.label,
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

class _SidebarRail extends StatelessWidget {
  const _SidebarRail({
    required this.user,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelectTab,
  });

  final UserProfile user;
  final List<MsafeNavTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final realtime = context.watch<RealtimeAlertService>();
    final sync = context.watch<OfflineSyncService>();

    return Container(
      width: 248,
      decoration: BoxDecoration(
        color: MsafeColors.sidebarBg,
        border: Border(right: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: Row(
              children: [
                Image.asset('assets/images/logo-mark.png', width: 42, height: 42),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('M-SAFE', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.4)),
                      Text('SIH 25182 · CMPDI', style: TextStyle(fontSize: 10.5, color: MsafeColors.cyanAccent)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: MsafeColors.surfaceDark,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: MsafeColors.yellow,
                  child: Text(
                    user.name.isNotEmpty ? user.name[0].toUpperCase() : 'M',
                    style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                      Text('${user.role.label} · ${user.id}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: tabs.length,
              itemBuilder: (context, i) {
                final t = tabs[i];
                final active = i == selectedIndex;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    tileColor: active ? MsafeColors.yellow.withValues(alpha: 0.16) : Colors.transparent,
                    leading: Icon(t.icon, size: 20, color: active ? MsafeColors.yellow : Colors.white60),
                    title: Text(t.label, style: TextStyle(fontSize: 13.5, fontWeight: active ? FontWeight.bold : FontWeight.w500, color: active ? Colors.white : Colors.white70)),
                    trailing: t.badgeCount > 0
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(color: MsafeColors.criticalRed, borderRadius: BorderRadius.circular(999)),
                            child: Text('${t.badgeCount}', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold)),
                          )
                        : null,
                    onTap: () => onSelectTab(i),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: sync.isOffline ? MsafeColors.absentRed : (realtime.isConnected ? MsafeColors.presentGreen : MsafeColors.cyanAccent),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        sync.isOffline ? 'Offline Cache Mode' : (realtime.isConnected ? 'STOMP Live Stream' : 'API Connected'),
                        style: const TextStyle(fontSize: 11.5, color: Colors.white60),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await context.read<AuthRepository>().logout();
                      if (context.mounted) context.go('/roles');
                    },
                    icon: const Icon(Icons.logout_rounded, size: 16),
                    label: const Text('Log out'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopTopBar extends StatelessWidget {
  const _DesktopTopBar({required this.title, required this.subtitle, required this.user, required this.actions});
  final String title;
  final String subtitle;
  final UserProfile user;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: BoxDecoration(
        color: MsafeColors.sidebarBg.withValues(alpha: 0.75),
        border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontSize: 12.5, color: Colors.white60)),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    this.accent = MsafeColors.cyanAccent,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MsafeColors.surfaceDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: accent, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Colors.white70, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white, fontFeatures: [FontFeature.tabularFigures()]),
          ),
          const SizedBox(height: 4),
          Text(caption, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: accent.withValues(alpha: 0.9))),
        ],
      ),
    );
  }
}

class KpiGrid extends StatelessWidget {
  const KpiGrid({super.key, required this.cards});
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 1000 ? 4 : (w >= 540 ? 2 : 1);
        final itemWidth = (w - (cols - 1) * 12) / cols;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: cards.map((c) => SizedBox(width: itemWidth, child: c)).toList(),
        );
      },
    );
  }
}

class ResponsiveTwoColumn extends StatelessWidget {
  const ResponsiveTwoColumn({super.key, required this.left, required this.right, this.leftFlex = 1, this.rightFlex = 1});
  final Widget left;
  final Widget right;
  final int leftFlex;
  final int rightFlex;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 820) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: leftFlex, child: left),
              const SizedBox(width: 14),
              Expanded(flex: rightFlex, child: right),
            ],
          );
        }
        return Column(
          children: [
            left,
            const SizedBox(height: 14),
            right,
          ],
        );
      },
    );
  }
}

class SectionPanel extends StatelessWidget {
  const SectionPanel({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: MsafeColors.surfaceDark,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: Colors.white)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: const TextStyle(fontSize: 12, color: Colors.white60)),
                    ],
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class PpeStatusBadgesRow extends StatelessWidget {
  const PpeStatusBadgesRow({super.key, required this.log});
  final ComplianceLogItem log;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Helmet', log.helmet),
      ('Vest', log.vest),
      ('Gloves', log.gloves),
      ('Boots', log.boots),
      ('Cap Lamp', log.capLamp),
      ('Gas Det.', log.gasDetector),
      ('Self-Resc.', log.selfRescuer),
    ];

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: items.map((item) {
        final ok = item.$2;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: (ok ? MsafeColors.presentGreen : MsafeColors.criticalRed).withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: (ok ? MsafeColors.presentGreen : MsafeColors.criticalRed).withValues(alpha: 0.5)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(ok ? Icons.check_circle : Icons.cancel, size: 12, color: ok ? MsafeColors.presentGreen : MsafeColors.absentRed),
              const SizedBox(width: 4),
              Text(item.$1, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: ok ? Colors.white : MsafeColors.alertCoral)),
            ],
          ),
        );
      }).toList(),
    );
  }
}
