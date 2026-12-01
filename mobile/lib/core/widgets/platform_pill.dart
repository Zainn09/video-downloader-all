import 'package:material_ui/material_ui.dart';

import '../../data/models/inspection.dart';
import '../theme/app_theme.dart';

class PlatformVisuals {
  const PlatformVisuals._();

  static Color colorOf(BuildContext context, MediaPlatform platform) {
    final dark = AppPalette.isDark(context);
    return switch (platform) {
      MediaPlatform.instagram => const Color(0xFFE1306C),
      MediaPlatform.youtube => const Color(0xFFFF4D4D),
      MediaPlatform.tiktok => dark ? const Color(0xFF25F4EE) : const Color(0xFF008C91),
      MediaPlatform.unsupported => Theme.of(context).colorScheme.onSurfaceVariant,
    };
  }

  static IconData iconOf(MediaPlatform platform) => switch (platform) {
        MediaPlatform.instagram => Icons.photo_camera_rounded,
        MediaPlatform.youtube => Icons.smart_display_rounded,
        MediaPlatform.tiktok => Icons.music_note_rounded,
        MediaPlatform.unsupported => Icons.link_off_rounded,
      };

  static List<Color> gradientOf(MediaPlatform platform) => switch (platform) {
        MediaPlatform.instagram => const [Color(0xFFF9A03F), Color(0xFFD62976), Color(0xFF7B2FF7)],
        MediaPlatform.youtube => const [Color(0xFFFF5B5B), Color(0xFFB31217)],
        MediaPlatform.tiktok => const [Color(0xFF25F4EE), Color(0xFFFE2C55)],
        MediaPlatform.unsupported => const [Color(0xFF5A6B62), Color(0xFF35443C)],
      };
}

class PlatformPill extends StatelessWidget {
  const PlatformPill({super.key, required this.platform, this.compact = false, this.label});

  final MediaPlatform platform;
  final bool compact;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final color = PlatformVisuals.colorOf(context, platform);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 12, vertical: compact ? 5 : 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppPalette.isDark(context) ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(PlatformVisuals.iconOf(platform), size: compact ? 13 : 15, color: color),
          SizedBox(width: compact ? 4 : 6),
          Text(
            label ?? platform.label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 10.5 : 11.5,
                  letterSpacing: 0.1,
                ),
          ),
        ],
      ),
    );
  }
}

class PlatformAvatar extends StatelessWidget {
  const PlatformAvatar({super.key, required this.platform, this.size = 44});

  final MediaPlatform platform;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: PlatformVisuals.gradientOf(platform),
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [
          BoxShadow(
            color: PlatformVisuals.colorOf(context, platform).withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Icon(
        PlatformVisuals.iconOf(platform),
        color: Colors.white,
        size: size * 0.48,
      ),
    );
  }
}

IconData contentIcon(MediaPlatform platform, MediaContentType type) => switch (type) {
      MediaContentType.video => Icons.play_arrow_rounded,
      MediaContentType.short => Icons.bolt_rounded,
      MediaContentType.reel => Icons.movie_filter_rounded,
      MediaContentType.story => Icons.circle_outlined,
      MediaContentType.photoPost => Icons.image_rounded,
      MediaContentType.carousel => Icons.collections_rounded,
      MediaContentType.videoPost => Icons.videocam_rounded,
      MediaContentType.slideshow => Icons.photo_library_rounded,
      MediaContentType.unknown => Icons.help_outline_rounded,
    };
