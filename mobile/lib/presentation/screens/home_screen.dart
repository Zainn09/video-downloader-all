import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/url_utils.dart';
import '../../core/widgets/app_background.dart';
import '../../core/widgets/platform_pill.dart';
import '../../data/controllers/history_controller.dart';
import '../../data/controllers/share_controller.dart';
import '../../data/models/history_entry.dart';
import '../../data/models/inspection.dart';
import '../../presentation/widgets/ui_kit.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(homeUrlDraftProvider));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      _snack('Your clipboard is empty.');
      return;
    }
    final url = extractFirstUrl(text);
    if (url == null) {
      _snack('No http(s) link was found in the clipboard.');
      return;
    }
    setState(() {
      _controller.text = url;
      _error = null;
    });
  }

  void _detect() {
    FocusScope.of(context).unfocus();
    final raw = _controller.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = 'Paste a link to get started.');
      return;
    }
    final url = extractFirstUrl(raw) ?? raw;
    if (!isHttpUrl(url)) {
      setState(() => _error = 'That does not look like a valid http(s) link.');
      return;
    }
    setState(() => _error = null);
    ref.read(homeUrlDraftProvider.notifier).state = url;
    context.go('/detect', extra: url);
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(homeUrlDraftProvider, (previous, next) {
      if (next != previous && next.isNotEmpty && next != _controller.text) {
        _controller.text = next;
        setState(() => _error = null);
      }
    });

    final theme = Theme.of(context);
    final recent = ref.watch(recentActivityProvider);

    return SafeArea(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TrioloadHeader(
              trailing: IconButton(
                tooltip: 'Settings',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => context.go('/settings'),
              ),
            ),
            const SizedBox(height: 26),
            Text(
              'One link.',
              style: theme.textTheme.headlineLarge?.copyWith(fontSize: 34),
            ),
            Text(
              'Smart detection.',
              style: theme.textTheme.headlineLarge?.copyWith(
                fontSize: 34,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Paste a link or share one from another app. Trioload tells you what it can verify — and what it cannot.',
              style: theme.textTheme.bodyMedium?.copyWith(color: AppPalette.muted(context)),
            ),
            const SizedBox(height: 22),

            // --- Link input card ------------------------------------------------
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _controller,
                    minLines: 2,
                    maxLines: 4,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.go,
                    onSubmitted: (_) => _detect(),
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    decoration: InputDecoration(
                      hintText: 'https://www.instagram.com/reel/…',
                      prefixIcon: const Padding(
                        padding: EdgeInsets.only(left: 4, right: 2),
                        child: Icon(Icons.link_rounded, size: 20),
                      ),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_controller.text.isNotEmpty)
                            IconButton(
                              tooltip: 'Clear',
                              icon: const Icon(Icons.close_rounded, size: 19),
                              onPressed: () => setState(() {
                                _controller.clear();
                                _error = null;
                              }),
                            ),
                          IconButton(
                            tooltip: 'Paste from clipboard',
                            icon: const Icon(Icons.content_paste_rounded, size: 19),
                            onPressed: _paste,
                          ),
                          const SizedBox(width: 4),
                        ],
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(Icons.error_outline_rounded, size: 15, color: theme.colorScheme.error),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _error!,
                            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _detect,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.auto_awesome_rounded, size: 19),
                        SizedBox(width: 10),
                        Text('Detect content'),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // --- Platform indicators ---------------------------------------------
            SectionHeader(
              title: 'Supported platforms',
              subtitle: 'Classification is verified or clearly marked as inferred.',
            ),
            const SizedBox(height: 12),
            Row(
              children: const [
                Expanded(
                  child: _PlatformTile(
                    platform: MediaPlatform.instagram,
                    label: 'Instagram',
                    detail: 'Reels · stories · posts',
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: _PlatformTile(
                    platform: MediaPlatform.youtube,
                    label: 'YouTube',
                    detail: 'Videos · Shorts',
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: _PlatformTile(
                    platform: MediaPlatform.tiktok,
                    label: 'TikTok',
                    detail: 'Videos · slideshows',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 26),

            // --- Recent activity --------------------------------------------------
            SectionHeader(
              title: 'Recent activity',
              subtitle: 'Files saved by Trioload and links you opened.',
              action: 'See all',
              onAction: () => context.go('/history'),
              icon: Icons.history_rounded,
            ),
            const SizedBox(height: 12),
            recent.when(
              data: (entries) {
                if (entries.isEmpty) {
                  return AppCard(
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.history_toggle_off_rounded,
                              color: theme.colorScheme.primary, size: 21),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Nothing here yet. Your saves and opened links will appear here.',
                            style: theme.textTheme.bodyMedium?.copyWith(color: AppPalette.muted(context)),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final entry in entries.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AppCard(
                          padding: const EdgeInsets.all(13),
                          onTap: () => context.go('/history'),
                          child: Row(
                            children: [
                              PlatformAvatar(platform: entry.platform, size: 40),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.displayTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall?.copyWith(fontSize: 13.5),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${entry.platform.label} · ${entry.kind == HistoryKind.download ? 'Saved' : 'Opened'} · ${formatShortDate(entry.savedAt)}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(color: AppPalette.muted(context), fontSize: 11.5),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, color: AppPalette.muted(context)),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
              loading: () => AppCard(
                child: SizedBox(
                  height: 52,
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
              error: (error, stackTrace) => AppCard(
                child: Text(
                  'History is unavailable right now.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: AppPalette.muted(context)),
                ),
              ),
            ),
            const SizedBox(height: 26),

            // --- Honest capability note -------------------------------------------
            StatusBanner(
              icon: Icons.shield_outlined,
              title: 'Honest by design',
              message:
                  'Trioload reports what official metadata confirms. When a platform does not allow file saving, it offers a clear link to open the content instead.',
              color: const Color(0xFF4ADE80),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                kIsWeb
                    ? 'Tip: paste any Instagram, YouTube or TikTok link above and tap Detect.'
                    : 'Tip: use Android’s Share sheet on a link to send it straight here.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: AppPalette.muted(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlatformTile extends StatelessWidget {
  const _PlatformTile({required this.platform, required this.label, required this.detail});

  final MediaPlatform platform;
  final String label;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      child: Column(
        children: [
          PlatformAvatar(platform: platform, size: 38),
          const SizedBox(height: 10),
          Text(label, style: theme.textTheme.labelLarge?.copyWith(fontSize: 12)),
          const SizedBox(height: 3),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppPalette.muted(context),
              fontSize: 9.5,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}
