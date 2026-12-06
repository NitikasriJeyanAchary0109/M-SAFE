import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'msafe_theme.dart';

class ComplianceGaugeChart extends StatelessWidget {
  const ComplianceGaugeChart({
    super.key,
    required this.ratePercent,
    required this.compliantCount,
    required this.nonCompliantCount,
    this.subtitle = 'PPE Compliance Rate',
  });

  final int ratePercent;
  final int compliantCount;
  final int nonCompliantCount;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final clamped = ratePercent.clamp(0, 100);
    final gaugeColor = clamped >= 85
        ? MsafeColors.presentGreen
        : (clamped >= 60 ? MsafeColors.nonComplianceAmber : MsafeColors.criticalRed);

    return Row(
      children: [
        SizedBox(
          width: 124,
          height: 124,
          child: CustomPaint(
            painter: _GaugePainter(percent: clamped / 100.0, color: gaugeColor),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$clamped%',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const Text('COMPLIANT', style: TextStyle(fontSize: 9.5, letterSpacing: 0.8, color: Colors.white60)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(subtitle, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 10),
              _legendRow(MsafeColors.presentGreen, 'Cleared Scans', '$compliantCount'),
              const SizedBox(height: 6),
              _legendRow(MsafeColors.absentRed, 'Denied / Missing Gear', '$nonCompliantCount'),
              const SizedBox(height: 6),
              _legendRow(MsafeColors.cyanAccent, 'Total Verifications', '${compliantCount + nonCompliantCount}'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _legendRow(Color dot, String label, String value) {
    return Row(
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70))),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white, fontFeatures: [FontFeature.tabularFigures()])),
      ],
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({required this.percent, required this.color});
  final double percent;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: size.width * 0.40);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.10);
    canvas.drawArc(rect, -math.pi * 1.25, math.pi * 1.5, false, track);

    final active = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi * 1.25, math.pi * 1.5 * percent, false, active);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) => old.percent != percent || old.color != color;
}

class PpeItemBreakdownChart extends StatelessWidget {
  const PpeItemBreakdownChart({super.key, required this.items});
  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text('No PPE verification scans recorded in this period.', style: TextStyle(color: Colors.white60, fontSize: 13)),
      );
    }
    return Column(
      children: items.map((item) {
        final label = (item['item'] ?? '').toString();
        final passed = (item['passed'] as num?)?.toInt() ?? 0;
        final failed = (item['failed'] as num?)?.toInt() ?? 0;
        final rate = (item['rate'] as num?)?.toInt() ?? 100;
        final barColor = rate >= 90
            ? MsafeColors.presentGreen
            : (rate >= 70 ? MsafeColors.nonComplianceAmber : MsafeColors.criticalRed);

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
                  Text(
                    '$rate%  ($passed ok / $failed miss)',
                    style: const TextStyle(fontSize: 11.5, color: Colors.white70, fontFeatures: [FontFeature.tabularFigures()]),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (rate.clamp(0, 100)) / 100.0,
                  minHeight: 8,
                  backgroundColor: Colors.white.withValues(alpha: 0.10),
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class DailyTrendBarChart extends StatelessWidget {
  const DailyTrendBarChart({super.key, required this.days});
  final List<Map<String, dynamic>> days;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text('No daily scan trend available.', style: TextStyle(color: Colors.white60)),
      );
    }

    int maxTotal = 1;
    for (final d in days) {
      final t = ((d['compliant'] as num?)?.toInt() ?? 0) + ((d['non_compliant'] as num?)?.toInt() ?? 0);
      if (t > maxTotal) maxTotal = t;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 150,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: days.map((d) {
              final ok = (d['compliant'] as num?)?.toInt() ?? 0;
              final bad = (d['non_compliant'] as num?)?.toInt() ?? 0;
              final label = (d['label'] ?? '').toString();
              final okH = (ok / maxTotal) * 105.0;
              final badH = (bad / maxTotal) * 105.0;

              return Expanded(
                child: Tooltip(
                  message: '$label: $ok compliant, $bad violations',
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (ok + bad > 0)
                        Text('${ok + bad}', style: const TextStyle(fontSize: 10, color: Colors.white70)),
                      const SizedBox(height: 3),
                      Container(
                        width: 22,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (bad > 0)
                              Container(height: math.max(4, badH), color: MsafeColors.absentRed),
                            if (ok > 0)
                              Container(height: math.max(4, okH), color: MsafeColors.presentGreen),
                            if (ok == 0 && bad == 0)
                              Container(height: 3, color: Colors.white.withValues(alpha: 0.14)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(label, style: const TextStyle(fontSize: 10.5, color: Colors.white60)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _dotLegend(MsafeColors.presentGreen, 'Compliant'),
            const SizedBox(width: 16),
            _dotLegend(MsafeColors.absentRed, 'Non-Compliant'),
          ],
        ),
      ],
    );
  }

  Widget _dotLegend(Color c, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 11.5, color: Colors.white70)),
      ],
    );
  }
}

class ZoneEnvironmentGrid extends StatelessWidget {
  const ZoneEnvironmentGrid({super.key, required this.zones});
  final List<Map<String, dynamic>> zones;

  @override
  Widget build(BuildContext context) {
    if (zones.isEmpty) {
      return const Text('No zone telemetry available.', style: TextStyle(color: Colors.white60));
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCols = constraints.maxWidth >= 520;
        final itemWidth = twoCols ? (constraints.maxWidth - 12) / 2 : constraints.maxWidth;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: zones.map((z) => SizedBox(width: itemWidth, child: _zoneCard(z))).toList(),
        );
      },
    );
  }

  Widget _zoneCard(Map<String, dynamic> z) {
    final zoneId = (z['zone_id'] ?? '').toString().toUpperCase();
    final workers = (z['worker_count'] as num?)?.toInt() ?? 0;
    final env = z['latest_environment'] as Map?;
    final mq4 = (env?['mq4'] as num?)?.toDouble() ?? 0;
    final mq7 = (env?['mq7'] as num?)?.toDouble() ?? 0;
    final mq2 = (env?['mq2'] as num?)?.toDouble() ?? 0;
    final temp = (env?['temperature'] as num?)?.toDouble() ?? 0;
    final flame = env?['flame_detected'] == true;

    final isCrit = flame || mq4 > 380 || mq7 > 180;
    final isWarn = !isCrit && (mq4 > 250 || mq2 > 450 || temp > 44);
    final statusColor = isCrit ? MsafeColors.criticalRed : (isWarn ? MsafeColors.nonComplianceAmber : MsafeColors.presentGreen);
    final statusLabel = isCrit ? 'CRITICAL' : (isWarn ? 'WARNING' : 'NOMINAL');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MsafeColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: statusColor.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('$zoneId · $workers crew', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(999)),
                child: Text(statusLabel, style: TextStyle(color: statusColor, fontSize: 10.5, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _gasBar('CH4 (MQ4)', mq4, 450, 'ppm', mq4 > 380 ? MsafeColors.criticalRed : (mq4 > 250 ? MsafeColors.nonComplianceAmber : MsafeColors.cyanAccent)),
          const SizedBox(height: 6),
          _gasBar('CO (MQ7)', mq7, 220, 'ppm', mq7 > 180 ? MsafeColors.criticalRed : MsafeColors.presentGreen),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Smoke MQ2: ${mq2.toStringAsFixed(0)} ppm', style: const TextStyle(fontSize: 11.5, color: Colors.white70)),
              Text('Temp: ${temp.toStringAsFixed(1)} °C${flame ? " · FLAME" : ""}',
                  style: TextStyle(fontSize: 11.5, color: (temp > 44 || flame) ? MsafeColors.alertCoral : Colors.white70, fontWeight: FontWeight.w600)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _gasBar(String label, double val, double max, String unit, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70)),
            Text('${val.toStringAsFixed(0)} $unit', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white, fontFeatures: [FontFeature.tabularFigures()])),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: (val / max).clamp(0.0, 1.0),
            minHeight: 5,
            backgroundColor: Colors.white.withValues(alpha: 0.10),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class RiskTierDistributionBar extends StatelessWidget {
  const RiskTierDistributionBar({
    super.key,
    required this.high,
    required this.moderate,
    required this.low,
    required this.averageScore,
  });

  final int high;
  final int moderate;
  final int low;
  final int averageScore;

  @override
  Widget build(BuildContext context) {
    final total = math.max(1, high + moderate + low);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Mine Avg Risk Score: $averageScore / 100', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white)),
            Text('$total Workers Evaluated', style: const TextStyle(fontSize: 12, color: Colors.white60)),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 14,
            child: Row(
              children: [
                if (high > 0) Expanded(flex: high, child: Container(color: MsafeColors.criticalRed)),
                if (moderate > 0) Expanded(flex: moderate, child: Container(color: MsafeColors.nonComplianceAmber)),
                if (low > 0) Expanded(flex: low, child: Container(color: MsafeColors.presentGreen)),
                if (high == 0 && moderate == 0 && low == 0) Expanded(child: Container(color: Colors.white12)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            _pill(MsafeColors.criticalRed, 'High Risk (>=66)', high),
            _pill(MsafeColors.nonComplianceAmber, 'Moderate (35–65)', moderate),
            _pill(MsafeColors.presentGreen, 'Low Risk (<35)', low),
          ],
        ),
      ],
    );
  }

  Widget _pill(Color c, String label, int count) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text('$label: $count', style: const TextStyle(fontSize: 12, color: Colors.white70)),
      ],
    );
  }
}

class AttendanceDonutChart extends StatelessWidget {
  const AttendanceDonutChart({super.key, required this.present, required this.absent, required this.nonCompliance});
  final int present;
  final int absent;
  final int nonCompliance;

  @override
  Widget build(BuildContext context) {
    final totalShifts = math.max(1, present + absent);
    final pct = ((present / totalShifts) * 100).round().clamp(0, 100);
    return SizedBox(
      width: 122,
      height: 122,
      child: CustomPaint(
        painter: _DonutPainter(present: present, absent: absent, nonCompliance: nonCompliance),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$pct%', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
              const Text('ATTEND', style: TextStyle(fontSize: 9.5, letterSpacing: 0.7, color: Colors.white60)),
            ],
          ),
        ),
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
    final rect = Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: size.width * 0.39);
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..color = Colors.white.withValues(alpha: 0.10);
    canvas.drawArc(rect, 0, math.pi * 2, false, bg);

    double start = -math.pi / 2;
    for (final (val, color) in [
      (present, MsafeColors.presentGreen),
      (absent, MsafeColors.absentRed),
      (nonCompliance, MsafeColors.nonComplianceAmber),
    ]) {
      if (val <= 0) continue;
      final sweep = (val / total) * math.pi * 2;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..color = color;
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.present != present || old.absent != absent || old.nonCompliance != nonCompliance;
}
