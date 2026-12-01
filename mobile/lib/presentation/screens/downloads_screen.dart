import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/platform_pill.dart';
import '../../data/controllers/download_manager.dart';
import '../../data/models/download_task.dart';
import '../../data/providers.dart';
import '../widgets/ui_kit.dart';

class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tasks = ref.watch(downloadManagerProvider);
    final active = tasks.where((task) => task.status.isActive).length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Downloads'),
        actions: [
          if (tasks.isNotEmpty)
            IconButton(
              tooltip: 'Clear finished',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => ref.read(downloadManagerProvider.notifier).clearFinished(),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StatusBanner(
                icon: Icons.shield_outlined,
                title: 'Authorised files only',
                message:
                    'Downloads start only when a platform and the backend explicitly provide a permitted file. Trioload never extracts protected streams.',
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 20),
              if (active > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    '$active in progress',
                    style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary),
                  ),
                ),
              if (tasks.isEmpty)
                EmptyState(
                  icon: Icons.download_outlined,
                  title: 'No downloads yet',
                  message:
                      'When a link has a permitted direct file, start it from the detection result and it will appear here with progress and storage details.',
                )
              else
                Column(
                  children: [
                    for (final task in tasks)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _DownloadTile(task: task),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DownloadTile extends ConsumerWidget {
  const _DownloadTile({required this.task});

  final DownloadTask task;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final location = task.location;
    if (location == null || location.isEmpty) return;
    try {
      await ref.read(storageBridgeProvider).openLocation(location, mimeType: task.mimeType);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isActive = task.status.isActive;
    final statusColor = switch (task.status) {
      DownloadStatus.completed => const Color(0xFF4ADE80),
      DownloadStatus.failed => theme.colorScheme.error,
      DownloadStatus.cancelled => AppPalette.muted(context),
      DownloadStatus.downloading => theme.colorScheme.primary,
      DownloadStatus.queued => const Color(0xFFF5B84B),
    };

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PlatformAvatar(platform: task.platform, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontSize: 13.5),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      task.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: AppPalette.muted(context)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  task.status.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (isActive) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: task.status == DownloadStatus.downloading ? task.progress : null,
                minHeight: 6,
              ),
            ),
            const SizedBox(height: 7),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  task.status == DownloadStatus.downloading
                      ? '${formatBytes(task.receivedBytes)} of ${formatBytes(task.totalBytes)}'
                      : 'Waiting to start…',
                  style: theme.textTheme.bodySmall?.copyWith(color: AppPalette.muted(context)),
                ),
                if (task.status == DownloadStatus.downloading)
                  Text(
                    percentLabel(task.progress),
                    style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.primary),
                  ),
              ],
            ),
          ],
          if (task.error != null) ...[
            const SizedBox(height: 12),
            Text(
              task.error!,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
            ),
          ],
          if (task.note != null) ...[
            const SizedBox(height: 12),
            Text(
              task.note!,
              style: theme.textTheme.bodySmall?.copyWith(color: AppPalette.muted(context), height: 1.4),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (task.status == DownloadStatus.completed && task.location != null)
                TextButton.icon(
                  onPressed: () => _open(context, ref),
                  icon: const Icon(Icons.folder_open_outlined, size: 17),
                  label: const Text('Open'),
                ),
              if (task.status == DownloadStatus.failed)
                TextButton.icon(
                  onPressed: () => ref.read(downloadManagerProvider.notifier).retry(task.id),
                  icon: const Icon(Icons.replay_rounded, size: 17),
                  label: const Text('Retry'),
                ),
              if (isActive)
                TextButton.icon(
                  onPressed: () => ref.read(downloadManagerProvider.notifier).cancel(task.id),
                  icon: const Icon(Icons.cancel_outlined, size: 17),
                  label: const Text('Cancel'),
                ),
              TextButton.icon(
                onPressed: () => ref.read(downloadManagerProvider.notifier).remove(task.id),
                icon: const Icon(Icons.delete_outline, size: 17),
                label: const Text('Remove'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
