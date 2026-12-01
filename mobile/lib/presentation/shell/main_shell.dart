import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/app_background.dart';
import '../../data/controllers/share_controller.dart';
import '../../data/models/shared_link.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.child, required this.location});

  final Widget child;
  final String location;

  static const destinations = [
    NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
    NavigationDestination(
        icon: Icon(Icons.download_outlined), selectedIcon: Icon(Icons.download_rounded), label: 'Downloads'),
    NavigationDestination(
        icon: Icon(Icons.history_outlined), selectedIcon: Icon(Icons.history_rounded), label: 'History'),
    NavigationDestination(
        icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings_rounded), label: 'Settings'),
  ];

  static const paths = ['/', '/downloads', '/history', '/settings'];

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int get _selectedIndex {
    var best = 0;
    var bestLength = 0;
    for (var i = 0; i < MainShell.paths.length; i++) {
      final path = MainShell.paths[i];
      if (widget.location == path || (path != '/' && widget.location.startsWith('$path/'))) {
        if (path.length > bestLength) {
          best = i;
          bestLength = path.length;
        }
      }
    }
    return best;
  }

  void _handleShare(SharedLink link) {
    ref.read(homeUrlDraftProvider.notifier).state = link.url;
    if (widget.location != '/') {
      context.go('/');
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          link.multiple
              ? 'Multiple links shared. We loaded the first one.'
              : 'Link received. Review it, then tap Detect.',
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<SharedLink?>(pendingShareProvider, (previous, next) {
      if (next != null && next != previous) _handleShare(next);
    });
    ref.listen(shareEventsProvider, (previous, next) {
      final link = next.valueOrNull;
      if (link != null && link != previous?.valueOrNull) _handleShare(link);
    });

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: widget.child,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            if (index != _selectedIndex) context.go(MainShell.paths[index]);
          },
          destinations: MainShell.destinations,
        ),
      ),
    );
  }
}
