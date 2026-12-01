import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/platform_pill.dart';
import '../../data/controllers/history_controller.dart';
import '../../data/models/history_entry.dart';
import '../../data/providers.dart';
import '../../data/services/link_launcher.dart';
import '../widgets/ui_kit.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text(
          'This removes all history entries. Saved files will also be deleted where Trioload can access them.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(historyControllerProvider.notifier).clearAll();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final history = ref.watch(historyControllerProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          IconButton(
            tooltip: 'Clear history',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () => _confirmClear(context, ref),
          ),
        ],
      ),
      body: SafeArea(
        child: history.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => Padding(
            padding: const EdgeInsets.all(20),
            child: StatusBanner(
              icon: Icons.error_outline_rounded,
              title: 'History is unavailable',
              message: 'Local storage could not be opened. Restart the app and try again.',
              color: theme.colorScheme.error,
            ),
          ),
          data: (entries) {
            if (entries.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(20),
                child: EmptyState(
                  icon: Icons.history_toggle_off_rounded,
                  title: 'Your history is empty',
                  message:
                      'Files you save and links you open from Trioload will be listed here, grouped by day.',
                ),
              );
            }

            final groups = <String, List<HistoryEntry>>{};
            for (final entry in entries) {
              groups.putIfAbsent(historyDayLabel(entry.savedAt), () => []).add(entry);
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StatusBanner(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Stored on this device',
                    message: 'History stays in the local Trioload database unless you choose to clear it.',
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 18),
                  for (final group in groups.entries) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
                      child: Text(
                        group.key.toUpperCase(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppPalette.muted(context),
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                    Column(
                      children: [
                        for (final entry in group.value)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _HistoryTile(entry: entry),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HistoryTile extends ConsumerWidget {
  const _HistoryTile({required this.entry});

  final HistoryEntry entry;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    try {
      if (entry.hasFile) {
        await ref.read(storageBridgeProvider).openLocation(entry.location!, mimeType: entry.mimeType);
      } else {
        final opened = await openExternalUrl(entry.sourceUrl);
        if (!opened && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No app could open that link.')),
          );
        }
      }
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => _open(context, ref),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: SizedBox(
              width: 48,
              height: 48,
              child: entry.thumbnailUrl != null && entry.thumbnailUrl!.isNotEmpty
                  ? Image.network(
                      entry.thumbnailUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => PlatformAvatar(
                        platform: entry.platform,
                        size: 48,
                      ),
                    )
                  : PlatformAvatar(platform: entry.platform, size: 48),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.displayTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    PlatformPill(platform: entry.platform, compact: true),
                    const SizedBox(width: 7),
                    Text(
                      entry.hasFile ? 'Saved file' : 'Opened link',
                      style: theme.textTheme.labelSmall?.copyWith(color: AppPalette.muted(context)),
                    ),
                  ],
                ),
                if (entry.sizeBytes != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    formatBytes(entry.sizeBytes),
                    style: theme.textTheme.labelSmall?.copyWith(color: AppPalette.muted(context)),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove entry',
            icon: Icon(Icons.delete_outline, size: 19, color: AppPalette.muted(context)),
            onPressed: () => ref.read(historyControllerProvider.notifier).deleteEntry(entry),
          ),
        ],
      ),
    );
  }
}
