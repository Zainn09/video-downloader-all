import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/shared_link.dart';
import '../providers.dart';

final pendingShareProvider = NotifierProvider<PendingShareController, SharedLink?>(PendingShareController.new);

/// The URL field on Home observes this value. Native share intents write to
/// it, then navigate home. Detection never starts automatically.
final homeUrlDraftProvider = StateProvider<String>((ref) => '');

final shareEventsProvider = StreamProvider<SharedLink>((ref) {
  return ref.watch(shareBridgeProvider).links();
});

class PendingShareController extends Notifier<SharedLink?> {
  @override
  SharedLink? build() => null;

  void push(SharedLink link) {
    state = link;
  }

  void clear() {
    state = null;
  }
}
