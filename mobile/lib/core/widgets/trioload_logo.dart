import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class TrioloadLogo extends StatelessWidget {
  const TrioloadLogo({super.key, this.size = 56, this.glow = true});

  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.27),
        boxShadow: glow
            ? [
                BoxShadow(
                  color: const Color(0xFF4ADE80).withValues(alpha: 0.24),
                  blurRadius: size * 0.45,
                  spreadRadius: -size * 0.1,
                  offset: Offset(0, size * 0.18),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.27),
        child: Image.asset(
          'assets/icon/app_icon.png',
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          errorBuilder: (context, error, stackTrace) {
            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF18231D), Color(0xFF0B100D)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(size * 0.27),
              ),
              child: Icon(
                Icons.download_rounded,
                size: size * 0.5,
                color: AppColors.green,
              ),
            );
          },
        ),
      ),
    );
  }
}
