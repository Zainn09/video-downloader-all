import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/url_utils.dart';
import '../../core/widgets/confidence_pill.dart';
import '../../core/widgets/platform_pill.dart';
import '../../data/controllers/detection_controller.dart';
import '../../data/controllers/download_manager.dart';
import '../../data/controllers/history_controller.dart';
import '../../data/controllers/settings_controller.dart';
import '../../data/models/inspection.dart';
import '../../data/models/save_result.dart';
import '../../data/services/api_client.dart';
import '../../data/services/link_launcher.dart';
import '../widgets/ui_kit.dart';

class DetectionScreen extends ConsumerStatefulWidget {
  const DetectionScreen({super.key, required this.url});

  final String url;

  @override
  ConsumerState<DetectionScreen> createState() => _DetectionScreenState();
}

class _DetectionScreenState extends ConsumerState<DetectionScreen> {
  bool _saving = false;
  String? _saveNote;

  Future<void> _handleSave(Inspection inspection) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _saveNote = null;
    });
    try {
      final result = await ref.read(apiClientProvider).save(inspection.canonicalUrl);
      final action = result.action;

      if (result.status == SaveResolutionStatus.ready &&
          action != null &&
          action.isDirectDownload &&
          action.url.isNotEmpty) {
        await ref.read(downloadManagerProvider.notifier).startFromAction(
              action: action,
              inspection: inspection,
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Download added. Track it in the Downloads tab.')),
        );
        context.go('/downloads');
        return;
      }

      if (result.status == SaveResolutionStatus.ready &&
          action != null &&
          action.isExternal &&
          action.url.isNotEmpty) {
        final opened = await openExternalUrl(action.url);
        if (opened) {
          await ref.read(historyControllerProvider.notifier).recordExternal(inspection);
        }
        if (!mounted) return;
        setState(() {
          _saveNote = opened
              ? 'Opened the official ${inspection.platform.label} page. Any saving must follow that platform’s rules.'
              : result.message;
        });
        return;
      }

      if (!mounted) return;
      setState(() => _saveNote = result.message);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _saveNote = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saveNote = 'The save action could not be resolved. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bundle = ref.watch(detectionBundleProvider(widget.url));

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/'),
          tooltip: 'Back',
        ),
        title: const Text('Content detection'),
        actions: [
          IconButton(
            tooltip: 'Detect again',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(detectionBundleProvider(widget.url)),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(Icons.link_rounded, size: 18, color: AppPalette.muted(context)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        truncateMiddle(widget.url, max: 64),
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              bundle.when(
                loading: () => const _LoadingResult(),
                error: (error, stackTrace) => StatusBanner(
                  icon: Icons.cloud_off_rounded,
                  title: 'Could not reach the Trioload server',
                  message: error is ApiException
                      ? error.message
                      : 'Check your connection or the API address in Settings, then try again.',
                  color: theme.colorScheme.error,
                  trailing: OutlinedButton(
                    onPressed: () => ref.invalidate(detectionBundleProvider(widget.url)),
                    child: const Text('Try again'),
                  ),
                ),
                data: (data) {
                  final inspection = data.detection;
                  final detailed = data.detailed;
                  final content = inspection.content;
                  final availability = inspection.availability;

                  final availabilityColor = switch (availability.status) {
                    AvailabilityStatus.available => const Color(0xFF4ADE80),
                    AvailabilityStatus.invalidUrl ||
                    AvailabilityStatus.unsupportedPlatform => theme.colorScheme.error,
                    _ => const Color(0xFFF5B84B),
                  };

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // --- Result hero -------------------------------------------
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                PlatformAvatar(platform: inspection.platform, size: 50),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        inspection.platformName,
                                        style: theme.textTheme.titleMedium?.copyWith(fontSize: 16),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        content.label,
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                          color: theme.colorScheme.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ConfidencePill(confidence: content.confidence),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              content.reason,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppPalette.muted(context),
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // --- Availability -----------------------------------------
                      StatusBanner(
                        icon: availability.status.isSuccess
                            ? Icons.check_circle_outline_rounded
                            : Icons.info_outline_rounded,
                        title: availability.status.isSuccess
                            ? 'Link looks usable'
                            : _availabilityTitle(availability.status),
                        message: availability.message,
                        color: availabilityColor,
                      ),
                      if (inspection.warnings.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        AppCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.report_problem_outlined,
                                      size: 17, color: availabilityColor),
                                  const SizedBox(width: 8),
                                  Text('Notes', style: theme.textTheme.titleSmall),
                                ],
                              ),
                              const SizedBox(height: 10),
                              for (final warning in inspection.warnings)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 7),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('•  ', style: TextStyle(fontSize: 14)),
                                      Expanded(
                                        child: Text(
                                          warning,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(color: AppPalette.muted(context), height: 1.45),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      if (content.urlHint != null) ...[
                        const SizedBox(height: 14),
                        StatusBanner(
                          icon: Icons.link_off_rounded,
                          title: 'Link hint: ${content.urlHint!.label}',
                          message: content.urlHint!.note,
                          color: const Color(0xFFF5B84B),
                        ),
                      ],

                      // --- Metadata ----------------------------------------------
                      if (detailed.metadata != null) ...[
                        const SizedBox(height: 22),
                        SectionHeader(title: 'Details', icon: Icons.description_outlined),
                        const SizedBox(height: 12),
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (detailed.metadata!.title != null)
                                Text(
                                  detailed.metadata!.title!,
                                  style: theme.textTheme.titleMedium?.copyWith(fontSize: 16),
                                ),
                              if (detailed.metadata!.description != null) ...[
                                const SizedBox(height: 10),
                                Text(
                                  detailed.metadata!.description!,
                                  maxLines: 5,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium
                                      ?.copyWith(color: AppPalette.muted(context), height: 1.5),
                                ),
                              ],
                              const Divider(height: 22),
                              if (detailed.metadata!.author != null)
                                InfoRow(
                                  label: 'Author',
                                  value: detailed.metadata!.author!,
                                  icon: Icons.person_outline_rounded,
                                ),
                              if (detailed.metadata!.durationSeconds != null)
                                InfoRow(
                                  label: 'Duration',
                                  value: formatDuration(detailed.metadata!.durationSeconds),
                                  icon: Icons.schedule_rounded,
                                ),
                              InfoRow(
                                label: 'Source',
                                value: detailed.metadata!.providerName,
                                icon: Icons.public_rounded,
                              ),
                            ],
                          ),
                        ),
                      ],

                      // --- Save capability ---------------------------------------
                      const SizedBox(height: 22),
                      SectionHeader(title: 'Saving options', icon: Icons.save_outlined),
                      const SizedBox(height: 12),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  inspection.saving.fileDownloadSupported
                                      ? Icons.download_done_rounded
                                      : Icons.open_in_new_rounded,
                                  size: 20,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    inspection.saving.message,
                                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                                  ),
                                ),
                              ],
                            ),
                            if (inspection.saving.formats.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: [
                                  for (final format in inspection.saving.formats)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: AppPalette.elevated(context),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        format.toUpperCase(),
                                        style: theme.textTheme.labelSmall?.copyWith(fontSize: 10),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 18),
                            FilledButton(
                              onPressed: _saving ? null : () => _handleSave(inspection),
                              child: _saving
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : Text(inspection.saving.fileDownloadSupported
                                      ? 'Start download'
                                      : platformOpenLabel(inspection.platform)),
                            ),
                            if (_saveNote != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                _saveNote!,
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: AppPalette.muted(context), height: 1.45),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/preview', extra: detailed),
                        icon: const Icon(Icons.visibility_outlined, size: 18),
                        label: const Text('View media preview'),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _availabilityTitle(AvailabilityStatus status) => switch (status) {
      AvailabilityStatus.available => 'Link looks usable',
      AvailabilityStatus.metadataUnavailable => 'Metadata is unavailable',
      AvailabilityStatus.adapterNotConfigured => 'Integration is not configured',
      AvailabilityStatus.unsupportedContent => 'Content type is not supported',
      AvailabilityStatus.upstreamError => 'The platform did not respond',
      AvailabilityStatus.invalidUrl => 'This link is not valid',
      AvailabilityStatus.unsupportedPlatform => 'This platform is not supported',
    };

class _LoadingResult extends StatelessWidget {
  const _LoadingResult();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        AppCard(
          child: Column(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 18),
              Text('Checking this link…', style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                'Validating the URL, confirming the platform and asking only official sources for metadata.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: AppPalette.muted(context)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'A link shape alone never becomes a confirmed content type.',
                  style: theme.textTheme.bodySmall?.copyWith(color: AppPalette.muted(context)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
