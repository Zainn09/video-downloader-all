import 'package:material_ui/material_ui.dart';

import '../../data/models/inspection.dart';
import '../theme/app_theme.dart';

class ConfidencePill extends StatelessWidget {
  const ConfidencePill({super.key, required this.confidence, this.compact = false});

  final ClassificationConfidence confidence;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (confidence) {
      ClassificationConfidence.verified => (const Color(0xFF4ADE80), Icons.verified_rounded),
      ClassificationConfidence.inferred => (const Color(0xFFF5B84B), Icons.info_outline_rounded),
      ClassificationConfidence.unknown => (AppPalette.muted(context), Icons.help_outline_rounded),
    };

    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10, vertical: compact ? 4 : 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppPalette.isDark(context) ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 12 : 14, color: color),
          const SizedBox(width: 4),
          Text(
            confidence.label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 10 : 11,
                ),
          ),
        ],
      ),
    );
  }
}
