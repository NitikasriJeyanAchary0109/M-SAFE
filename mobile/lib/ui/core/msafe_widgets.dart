import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/services/offline_sync_service.dart';
import 'msafe_theme.dart';

class MsafeScreenShell extends StatelessWidget {
  const MsafeScreenShell({
    super.key,
    required this.child,
    this.dark = true,
    this.floatingActionButton,
    this.padding,
  });

  final Widget child;
  final bool dark;
  final Widget? floatingActionButton;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: dark ? MsafeColors.darkTop : MsafeColors.lightBg,
      floatingActionButton: floatingActionButton,
      body: Container(
        width: double.infinity,
        decoration: dark
            ? const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.64, 1.0],
                  colors: [MsafeColors.darkTop, MsafeColors.darkBottom],
                ),
              )
            : const BoxDecoration(color: MsafeColors.lightBg),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                children: [
                  const OfflineSyncBanner(),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: padding ?? const EdgeInsets.fromLTRB(11, 14, 11, 96),
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class OfflineSyncBanner extends StatelessWidget {
  const OfflineSyncBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<OfflineSyncService>();
    if (!sync.isOffline && sync.pendingCount == 0 && !sync.isSyncing) {
      return const SizedBox.shrink();
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(11, 6, 11, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: sync.isOffline ? const Color(0xFF9C4B1A) : MsafeColors.tealAccent,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            sync.isOffline ? Icons.cloud_off_rounded : Icons.sync_rounded,
            color: Colors.white,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              sync.isOffline
                  ? 'Offline mode · ${sync.pendingCount} queued action(s)'
                  : (sync.isSyncing ? 'Syncing ${sync.pendingCount} queued action(s)…' : '${sync.pendingCount} action(s) pending sync'),
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          if (sync.pendingCount > 0 && !sync.isSyncing)
            GestureDetector(
              onTap: () => sync.flushPending(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: MsafeColors.yellow, borderRadius: BorderRadius.circular(20)),
                child: const Text('Sync', style: TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ),
        ],
      ),
    );
  }
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, required this.title, this.onBack});
  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          GestureDetector(
            onTap: onBack,
            child: Image.asset('assets/images/logo-mark.png', width: 72, height: 72, fit: BoxFit.contain),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFFFAFAFA), fontSize: 24, fontWeight: FontWeight.bold, height: 1.05),
            ),
          ),
        ],
      ),
    );
  }
}

class StaffHeader extends StatelessWidget {
  const StaffHeader({super.key, required this.name, this.onAvatarTap});
  final String name;
  final VoidCallback? onAvatarTap;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .take(2)
        .map((e) => e[0].toUpperCase())
        .join();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              name.toUpperCase(),
              style: TextStyle(
                color: Colors.black,
                fontSize: name.length > 14 ? 26 : 36,
                fontWeight: FontWeight.w800,
                height: 1.05,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: onAvatarTap,
            child: Container(
              width: 114,
              height: 114,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: MsafeColors.yellow,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Text(
                initials.isEmpty ? 'MS' : initials,
                style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold, color: Color(0xB3000000)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.radius = 36,
    this.plain = false,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final double radius;
  final bool plain;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (plain) {
      return Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: MsafeColors.cardTealLight,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: child,
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: MsafeColors.outerGlass,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: MsafeColors.cardTeal,
          borderRadius: BorderRadius.circular(math.max(8, radius - 8)),
        ),
        child: child,
      ),
    );
  }
}

class YellowButton extends StatelessWidget {
  const YellowButton({super.key, required this.label, required this.onPressed, this.busy = false, this.fontSize = 20});
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: busy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: MsafeColors.yellowSoft,
          foregroundColor: Colors.black,
          disabledBackgroundColor: MsafeColors.yellowSoft.withValues(alpha: 0.6),
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 0,
        ),
        child: Text(label, style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

class MsafePill extends StatelessWidget {
  const MsafePill({super.key, required this.label, required this.onTap, this.active = false, this.fontSize = 14});
  final String label;
  final VoidCallback? onTap;
  final bool active;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MsafeColors.yellowSoft,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.black,
              fontSize: fontSize,
              fontWeight: active ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class ValueBox extends StatelessWidget {
  const ValueBox({super.key, this.label, required this.value});
  final String? label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(label!, style: const TextStyle(color: Colors.white, fontSize: 15)),
          const SizedBox(height: 4),
        ],
        Container(
          height: 42,
          width: double.infinity,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: MsafeColors.inputWhite, borderRadius: BorderRadius.circular(15)),
          child: Text(value.isEmpty ? ' ' : value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, color: MsafeColors.inputText)),
        ),
      ],
    );
  }
}

class FieldBox extends StatelessWidget {
  const FieldBox({
    super.key,
    required this.label,
    required this.controller,
    this.readOnly = false,
    this.multiline = false,
    this.obscureText = false,
    this.hint,
    this.keyboardType,
  });

  final String label;
  final TextEditingController controller;
  final bool readOnly;
  final bool multiline;
  final bool obscureText;
  final String? hint;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 15)),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          readOnly: readOnly,
          obscureText: obscureText,
          maxLines: multiline ? 3 : 1,
          keyboardType: keyboardType,
          style: const TextStyle(fontSize: 14.5, color: MsafeColors.inputText),
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: MsafeColors.inputWhite,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: MsafeColors.yellowSoft, width: 2)),
          ),
        ),
      ],
    );
  }
}

class SummaryPanel extends StatefulWidget {
  const SummaryPanel({
    super.key,
    required this.present,
    required this.absent,
    required this.nonCompliance,
    required this.period,
    required this.onPeriod,
    required this.onGenerateCsv,
    this.onGeneratePdf,
    this.light = false,
  });

  final String present;
  final String absent;
  final String nonCompliance;
  final String period;
  final ValueChanged<String> onPeriod;
  final VoidCallback onGenerateCsv;
  final VoidCallback? onGeneratePdf;
  final bool light;

  @override
  State<SummaryPanel> createState() => _SummaryPanelState();
}

class _SummaryPanelState extends State<SummaryPanel> {
  bool _showCal = false;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 32,
      plain: widget.light,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Text('Attendance & Compliance Summary', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: MsafeColors.lightBg, borderRadius: BorderRadius.circular(15)),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  _metricCol('Present', widget.present, MsafeColors.presentGreen),
                  const VerticalDivider(color: Colors.black, width: 1, thickness: 1),
                  _metricCol('Absent', widget.absent, MsafeColors.absentRed),
                  const VerticalDivider(color: Colors.black, width: 1, thickness: 1),
                  _metricCol('Non - Compliance', widget.nonCompliance, MsafeColors.nonComplianceAmber),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ['daily', 'weekly', 'monthly'].map((p) {
              return MsafePill(
                label: p[0].toUpperCase() + p.substring(1),
                active: widget.period == p,
                onTap: () => widget.onPeriod(p),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              MsafePill(label: 'Generate CSV', active: true, onTap: widget.onGenerateCsv),
              if (widget.onGeneratePdf != null)
                MsafePill(label: 'Export PDF', active: true, onTap: widget.onGeneratePdf),
              TextButton(
                onPressed: () => setState(() => _showCal = !_showCal),
                child: const Text('show a calendar', style: TextStyle(color: Colors.white, fontSize: 13.5, decoration: TextDecoration.underline, decorationColor: Colors.white)),
              ),
            ],
          ),
          if (_showCal) _buildCalendar(),
        ],
      ),
    );
  }

  Widget _metricCol(String label, String value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _buildCalendar() {
    final now = DateTime.now();
    final firstWeekday = DateTime(now.year, now.month, 1).weekday % 7;
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    final cells = <int?>[...List.filled(firstWeekday, null), ...List.generate(daysInMonth, (i) => i + 1)];

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: MsafeColors.lightBg, borderRadius: BorderRadius.circular(15)),
      child: Column(
        children: [
          Text('${months[now.month - 1]} ${now.year}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black)),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              ...['S', 'M', 'T', 'W', 'T', 'F', 'S'].map((d) => Center(child: Text(d, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: MsafeColors.tealAccent)))),
              ...cells.map((d) => Container(
                    margin: const EdgeInsets.all(2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: d == now.day ? MsafeColors.yellowSoft : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: d == null ? null : Text('$d', style: TextStyle(fontSize: 12, fontWeight: d == now.day ? FontWeight.bold : FontWeight.normal, color: Colors.black)),
                  )),
            ],
          ),
        ],
      ),
    );
  }
}

class ReportSearchCard extends StatefulWidget {
  const ReportSearchCard({super.key, required this.onGenerate, this.placeholder = 'search by id or name', this.light = false});
  final Future<String> Function(String query) onGenerate;
  final String placeholder;
  final bool light;

  @override
  State<ReportSearchCard> createState() => _ReportSearchCardState();
}

class _ReportSearchCardState extends State<ReportSearchCard> {
  final _ctrl = TextEditingController();
  String _message = '';
  bool _busy = false;

  Future<void> _run() async {
    final q = _ctrl.text.trim();
    if (q.isEmpty) {
      setState(() => _message = 'Enter a worker ID or name first.');
      return;
    }
    setState(() => _busy = true);
    try {
      final msg = await widget.onGenerate(q);
      setState(() => _message = msg);
    } catch (e) {
      setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 32,
      plain: widget.light,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: MsafeColors.lightBg, borderRadius: BorderRadius.circular(12)),
            child: TextField(
              controller: _ctrl,
              onSubmitted: (_) => _run(),
              style: const TextStyle(fontSize: 14, color: Colors.black),
              decoration: InputDecoration(
                icon: const Icon(Icons.search, size: 18, color: Colors.black),
                hintText: widget.placeholder,
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 78),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: MsafeColors.lightBg, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('generate individual report based on the filter', style: TextStyle(fontSize: 13.5, color: Colors.black)),
                if (_message.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(_message, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: MsafeColors.tealAccent)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: MsafePill(label: _busy ? 'Working…' : 'Generate Report', active: true, onTap: _busy ? null : _run),
          ),
        ],
      ),
    );
  }
}

class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.present, required this.absent, required this.nonCompliance});
  final int present;
  final int absent;
  final int nonCompliance;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 124,
      height: 124,
      child: CustomPaint(
        painter: _DonutPainter(present: present, absent: absent, nonCompliance: nonCompliance),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.present, required this.absent, required this.nonCompliance});
  final int present;
  final int absent;
  final int nonCompliance;

  @override
  void paint(Canvas canvas, Size size) {
    final total = math.max(1, present + absent + nonCompliance);
    final rect = Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: size.width * 0.38);
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 17
      ..color = const Color(0xFFD3D5D6);
    canvas.drawArc(rect, 0, math.pi * 2, false, bg);

    double start = -math.pi / 2;
    final segments = [
      (present, MsafeColors.presentGreen),
      (absent, MsafeColors.absentRed),
      (nonCompliance, MsafeColors.nonComplianceAmber),
    ];
    for (final (val, color) in segments) {
      if (val <= 0) continue;
      final sweep = (val / total) * math.pi * 2;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 17
        ..color = color;
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.present != present || old.absent != absent || old.nonCompliance != nonCompliance;
}
