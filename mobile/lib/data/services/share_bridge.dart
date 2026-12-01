import 'dart:async';

import 'package:flutter/services.dart';

import '../models/shared_link.dart';

/// Receives ACTION_SEND / ACTION_VIEW links from the native Android layer.
class ShareBridge {
  ShareBridge({
    this._method = const MethodChannel('trioload/share'),
    this._events = const EventChannel('trioload/share_events'),
  });

  final MethodChannel _method;
  final EventChannel _events;

  Future<SharedLink?> initialLink() async {
    try {
      final payload = await _method.invokeMethod<dynamic>('getInitialSharedLink');
      if (payload == null) return null;
      return SharedLink.fromPayload(payload);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Stream<SharedLink> links() {
    return _events
        .receiveBroadcastStream()
        .map<SharedLink?>((payload) {
          try {
            return SharedLink.fromPayload(payload);
          } catch (_) {
            return null;
          }
        })
        .where((link) => link != null)
        .cast<SharedLink>();
  }
}
