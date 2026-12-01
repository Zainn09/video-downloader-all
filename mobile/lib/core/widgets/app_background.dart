import 'package:material_ui/material_ui.dart';

import 'trioload_logo.dart';

class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child, this.showGlow = true});

  final Widget child;
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glow = Theme.of(context).colorScheme.primary;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor),
        ),
        if (showGlow)
          Positioned(
            top: -220,
            left: -140,
            right: -40,
            height: 520,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.15, -0.15),
                    radius: 0.85,
                    colors: [
                      glow.withValues(alpha: isDark ? 0.16 : 0.10),
                      glow.withValues(alpha: 0.03),
                      Colors.transparent,
                    ],
                    stops: const [0, 0.55, 1],
                  ),
                ),
              ),
            ),
          ),
        if (showGlow)
          Positioned(
            bottom: -260,
            right: -200,
            width: 520,
            height: 520,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF0E9F6E).withValues(alpha: isDark ? 0.10 : 0.06),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
        child,
      ],
    );
  }
}

class TrioloadHeader extends StatelessWidget {
  const TrioloadHeader({
    super.key,
    this.trailing,
    this.showTagline = true,
    this.onLogoTap,
  });

  final Widget? trailing;
  final bool showTagline;
  final VoidCallback? onLogoTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        GestureDetector(
          onTap: onLogoTap,
          child: const TrioloadLogo(size: 44),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Trioload',
                style: textTheme.titleLarge?.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              if (showTagline) ...[
                const SizedBox(height: 1),
                Text(
                  'SMART MEDIA DOWNLOADER',
                  style: textTheme.labelSmall?.copyWith(
                    fontSize: 8.6,
                    letterSpacing: 1.5,
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
