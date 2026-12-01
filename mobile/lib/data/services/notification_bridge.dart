import 'package:flutter/services.dart';

class NotificationBridge {
  NotificationBridge({this._channel = const MethodChannel('trioload/notifications')});

  final MethodChannel _channel;

  Future<bool> requestPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> showDownloadResult({
    required String title,
    required String message,
    required bool success,
  }) async {
    try {
      await _channel.invokeMethod<void>('notifyDownloadFinished', {
        'title': title,
        'message': message,
        'success': success,
      });
    } on MissingPluginException {
      // Notifications are optional; a missing channel is not an error.
    } on PlatformException {
      // The user may have denied notification permission.
    }
  }
}
