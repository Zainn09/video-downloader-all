import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/router.dart';
import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'data/controllers/settings_controller.dart';
import 'data/controllers/share_controller.dart';
import 'data/models/app_settings.dart';
import 'data/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  }

  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
      ],
      child: const TrioloadApp(),
    ),
  );
}

class TrioloadApp extends ConsumerStatefulWidget {
  const TrioloadApp({super.key});

  @override
  ConsumerState<TrioloadApp> createState() => _TrioloadAppState();
}

class _TrioloadAppState extends ConsumerState<TrioloadApp> {
  bool _initialShareHandled = false;

  @override
  Widget build(BuildContext context) {
    ref.listen(initialSharedLinkProvider, (previous, next) {
      final link = next.valueOrNull;
      if (link != null && !_initialShareHandled) {
        _initialShareHandled = true;
        ref.read(pendingShareProvider.notifier).push(link);
      }
    });

    final router = ref.watch(routerProvider);
    final settings = ref.watch(settingsProvider);

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: settings.theme.themeMode,
      routerConfig: router,
      builder: (context, child) {
        final content = MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: MediaQuery.of(context).textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.15,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
        if (!kIsWeb || MediaQuery.sizeOf(context).width <= 640) {
          return content;
        }
        return ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: content,
            ),
          ),
        );
      },
    );
  }
}
