import 'package:flutter/material.dart';
import '../../domain/models.dart';

class AchievementBadgeTile extends StatelessWidget {
  const AchievementBadgeTile({
    super.key,
    required this.badge,
    this.size = 74,
  });

  final AchievementBadge badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteFor(badge.kind);
    final widget = Tooltip(
      message: '${badge.label}: ${badge.reason}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.24),
              color: palette.edge,
              boxShadow: [
                if (badge.unlocked)
                  BoxShadow(
                    color: palette.from.withValues(alpha: 0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
              ],
            ),
            padding: const EdgeInsets.all(4),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.20),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [palette.from, palette.to],
                ),
              ),
              child: Icon(
                _iconFor(badge.kind),
                color: Colors.white,
                size: size * 0.50,
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: size + 10,
            child: Text(
              badge.label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: badge.unlocked ? FontWeight.w700 : FontWeight.w500,
                color: Colors.white.withValues(alpha: badge.unlocked ? 1.0 : 0.65),
              ),
            ),
          ),
        ],
      ),
    );

    return badge.unlocked ? widget : Opacity(opacity: 0.42, child: widget);
  }

  static _BadgePalette _paletteFor(String kind) {
    return switch (kind) {
      'attendance' => const _BadgePalette(Color(0xFF58B878), Color(0xFF2F8F55), Color(0xFF206B3F)),
      'warning' => const _BadgePalette(Color(0xFFF0A04B), Color(0xFFD9822B), Color(0xFFA85F19)),
      'drop' => const _BadgePalette(Color(0xFFEF6A52), Color(0xFFD4452F), Color(0xFFA32F1F)),
      'shield' => const _BadgePalette(Color(0xFF5B85E0), Color(0xFF3A5FC0), Color(0xFF274391)),
      'rise' => const _BadgePalette(Color(0xFF4DB6AC), Color(0xFF2C8F86), Color(0xFF1D6A63)),
      _ => const _BadgePalette(Color(0xFFF7CB5B), Color(0xFFE5A92C), Color(0xFFB88218)),
    };
  }

  static IconData _iconFor(String kind) {
    return switch (kind) {
      'attendance' => Icons.event_available_rounded,
      'warning' => Icons.warning_amber_rounded,
      'drop' => Icons.arrow_downward_rounded,
      'shield' => Icons.verified_user_rounded,
      'rise' => Icons.arrow_upward_rounded,
      _ => Icons.construction_rounded,
    };
  }
}

class _BadgePalette {
  const _BadgePalette(this.from, this.to, this.edge);
  final Color from;
  final Color to;
  final Color edge;
}
