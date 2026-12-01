import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/confidence_pill.dart';
import '../../core/widgets/platform_pill.dart';
import '../../data/models/inspection.dart';
import '../widgets/ui_kit.dart';

class PreviewScreen extends StatelessWidget {
  const PreviewScreen({super.key, required this.inspection});

  final Inspection? inspection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = inspection;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/detect', extra: current?.canonicalUrl ?? ''),
          tooltip: 'Back to detection',
        ),
        title: const Text('Media preview'),
      ),
      body: SafeArea(
        child: current == null
            ? Padding(
                padding: const EdgeInsets.all(20),
                child: EmptyState(
                  icon: Icons.image_not_supported_outlined,
                  title: 'Nothing to preview yet',
                  message: 'Detect a link first, then open its preview from the detection result.',
                  actionLabel: 'Go home',
                  onAction: () => context.go('/'),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Hero(current),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        PlatformPill(platform: current.platform),
                        const SizedBox(width: 8),
                        ConfidencePill(confidence: current.content.confidence),
                      ],
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            current.content.label,
                            style: theme.textTheme.headlineSmall?.copyWith(fontSize: 21),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            current.content.reason,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(color: AppPalette.muted(context), height: 1.5),
                          ),
                        ],
                      ),
                    ),
                    if (current.metadata?.description != null) ...[
                      const SizedBox(height: 18),
                      SectionHeader(title: 'About this media', icon: Icons.notes_rounded),
                      const SizedBox(height: 12),
                      AppCard(
                        child: Text(
                          current.metadata!.description!,
                          style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    SectionHeader(
                      title: 'Media items',
                      subtitle: 'Only items an official source exposes are listed here.',
                      icon: Icons.collections_outlined,
                    ),
                    const SizedBox(height: 12),
                    if (current.metadata?.media.isEmpty ?? true)
                      AppCard(
                        child: Row(
                          children: [
                            Icon(Icons.lock_outline_rounded,
                                size: 21, color: AppPalette.muted(context)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'No individual media files were published through an official API for this link. Trioload will not guess a hidden file URL.',
                                style: theme.textTheme.bodyMedium
                                    ?.copyWith(color: AppPalette.muted(context), height: 1.45),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Column(
                        children: [
                          for (final item in current.metadata!.media)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: AppCard(
                                padding: const EdgeInsets.all(13),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary.withValues(alpha: 0.10),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        item.kind == 'video'
                                            ? Icons.play_circle_outline_rounded
                                            : Icons.image_outlined,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 13),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(item.label, style: theme.textTheme.titleSmall),
                                          const SizedBox(height: 3),
                                          Text(
                                            item.downloadable
                                                ? 'Direct file available'
                                                : item.note ?? 'Preview only',
                                            style: theme.textTheme.bodySmall?.copyWith(
                                              color: AppPalette.muted(context),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (item.width != null && item.height != null)
                                      Text(
                                        '${item.width}×${item.height}',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(color: AppPalette.muted(context)),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    const SizedBox(height: 24),
                    if (current.metadata?.durationSeconds != null)
                      InfoRow(
                        label: 'Duration',
                        value: formatDuration(current.metadata!.durationSeconds),
                        icon: Icons.schedule_rounded,
                      ),
                    if (current.metadata?.providerName.isNotEmpty ?? false)
                      InfoRow(
                        label: 'Provider',
                        value: current.metadata!.providerName,
                        icon: Icons.public_rounded,
                      ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: () => context.go('/detect', extra: current.canonicalUrl),
                      icon: const Icon(Icons.save_outlined, size: 18),
                      label: const Text('Open saving options'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero(this.inspection);

  final Inspection inspection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final thumbnail = inspection.metadata?.thumbnailUrl;
    final height = MediaQuery.sizeOf(context).height * 0.26;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        height: height.clamp(180.0, 280.0),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              PlatformVisuals.colorOf(context, inspection.platform).withValues(alpha: 0.34),
              const Color(0xFF0B100D),
            ],
          ),
          border: Border.all(color: AppPalette.border(context)),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (thumbnail != null && thumbnail.isNotEmpty)
              CachedNetworkImage(
                imageUrl: thumbnail,
                fit: BoxFit.cover,
                placeholder: (context, url) => const Center(
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                errorWidget: (context, url, error) => _Placeholder(platform: inspection.platform),
              )
            else
              _Placeholder(platform: inspection.platform),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xCC050806)],
                  stops: [0.4, 1],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    inspection.metadata?.title ?? inspection.content.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (inspection.metadata?.author != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      inspection.metadata!.author!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.platform});

  final MediaPlatform platform;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlatformAvatar(platform: platform, size: 64),
          const SizedBox(height: 12),
          Text(
            'Preview image unavailable',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}
