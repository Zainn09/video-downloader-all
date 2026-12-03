import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../data/controllers/settings_controller.dart';
import '../../data/models/app_settings.dart';
import '../../data/providers.dart';
import '../../data/services/api_client.dart';
import '../widgets/ui_kit.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _apiController;
  String? _apiError;
  String? _connectionResult;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _apiController = TextEditingController(text: settings.apiBaseUrl ?? '');
  }

  @override
  void dispose() {
    _apiController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    final settings = ref.read(settingsProvider);
    final client = ApiClient(baseUrl: settings.effectiveApiBaseUrl);
    setState(() {
      _testing = true;
      _connectionResult = null;
    });
    try {
      final health = await client.health();
      final configured = health.adapters.where((adapter) => adapter.configured).length;
      setState(() {
        _connectionResult = health.isOk
            ? 'Connected · v${health.version} · $configured/3 integrations configured'
            : 'Reached the server, but it reports a degraded state.';
      });
    } on ApiException catch (error) {
      setState(() => _connectionResult = error.message);
    } catch (_) {
      setState(() => _connectionResult = 'Connection test failed. Check the address and try again.');
    } finally {
      client.close();
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final package = ref.watch(packageInfoProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(title: 'Appearance', icon: Icons.palette_outlined),
              const SizedBox(height: 12),
              AppCard(
                child: RadioGroup<AppThemePreference>(
                  groupValue: settings.theme,
                  onChanged: (value) {
                    if (value != null) {
                      ref.read(settingsProvider.notifier).updateTheme(value);
                    }
                  },
                  child: Column(
                    children: [
                      for (final option in AppThemePreference.values)
                        RadioListTile<AppThemePreference>(
                          value: option,
                          title: Text(option.label),
                          subtitle: Text(
                            switch (option) {
                              AppThemePreference.system => 'Follow your device setting',
                              AppThemePreference.dark => 'Deep charcoal with emerald accents',
                              AppThemePreference.light => 'Bright and clean',
                            },
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: AppPalette.muted(context)),
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              SectionHeader(title: 'Downloads', icon: Icons.download_outlined),
              const SizedBox(height: 12),
              AppCard(
                child: RadioGroup<SaveLocation>(
                  groupValue: settings.saveLocation,
                  onChanged: (value) {
                    if (value != null) {
                      ref.read(settingsProvider.notifier).updateSaveLocation(value);
                    }
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final option in SaveLocation.values)
                        RadioListTile<SaveLocation>(
                          value: option,
                          title: Text(option.label),
                          subtitle: Text(
                            option == SaveLocation.deviceDownloads
                                ? 'Publish files to the Android Downloads folder'
                                : 'Keep files private inside Trioload',
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: AppPalette.muted(context)),
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),
                      const Divider(height: 22),
                      SwitchListTile(
                        value: settings.notificationsEnabled,
                        onChanged: (value) {
                          ref.read(settingsProvider.notifier).updateNotifications(value);
                        },
                        title: const Text('Download notifications'),
                        subtitle: Text(
                          'Show a notification when a download finishes or fails.',
                          style: theme.textTheme.bodySmall?.copyWith(color: AppPalette.muted(context)),
                        ),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              SectionHeader(
                title: 'Server',
                subtitle: 'Point the app at your Trioload FastAPI backend.',
                icon: Icons.dns_outlined,
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _apiController,
                      autocorrect: false,
                      enableSuggestions: false,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                        hintText: settings.usesDefaultApi
                            ? 'Using default address'
                            : (kIsWeb ? 'http://127.0.0.1:8000' : 'http://192.168.1.10:8000'),
                        prefixIcon: const Icon(Icons.public_rounded, size: 20),
                        errorText: _apiError,
                      ),
                      onChanged: (_) {
                        if (_apiError != null) setState(() => _apiError = null);
                        final error = ref
                            .read(settingsProvider.notifier)
                            .updateApiBaseUrl(_apiController.text);
                        if (error != null) setState(() => _apiError = error);
                      },
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Current: ${settings.effectiveApiBaseUrl}',
                      style: theme.textTheme.bodySmall?.copyWith(color: AppPalette.muted(context)),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _testing ? null : _testConnection,
                            icon: _testing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.wifi_outlined, size: 18),
                            label: const Text('Test connection'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextButton.icon(
                            onPressed: () {
                              ref.read(settingsProvider.notifier).resetApiBaseUrl();
                              _apiController.clear();
                              setState(() {
                                _apiError = null;
                                _connectionResult = null;
                              });
                            },
                            icon: const Icon(Icons.restore_rounded, size: 18),
                            label: const Text('Use default'),
                          ),
                        ),
                      ],
                    ),
                    if (_connectionResult != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _connectionResult!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: _connectionResult!.startsWith('Connected')
                              ? const Color(0xFF4ADE80)
                              : AppPalette.muted(context),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),

              SectionHeader(title: 'About', icon: Icons.info_outline_rounded),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Trioload',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'One Link. Smart Detection. Easy Saving.',
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.primary),
                    ),
                    const Divider(height: 22),
                    InfoRow(
                      label: 'Version',
                      value: package.when(
                        data: (info) => '${info.version} (${info.buildNumber})',
                        loading: () => '—',
                        error: (error, stackTrace) => '—',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Trioload uses official metadata endpoints and never bypasses platform access controls, DRM or private content. When saving is not permitted, the app opens the original platform instead.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppPalette.muted(context), height: 1.55),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
