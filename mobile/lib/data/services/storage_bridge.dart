import 'package:flutter/services.dart';

class SavedLocation {
  const SavedLocation({required this.location, required this.isContentUri});

  final String location;
  final bool isContentUri;
}

/// Bridges to Android MediaStore, FileProvider and file deletion.
class StorageBridge {
  StorageBridge({this._channel = const MethodChannel('trioload/storage')});

  final MethodChannel _channel;

  Future<SavedLocation> publishToDownloads({
    required String path,
    required String displayName,
    required String mimeType,
  }) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('publishToDownloads', {
        'path': path,
        'displayName': displayName,
        'mimeType': mimeType,
      });
      final location = result?['location']?.toString();
      if (location == null || location.isEmpty) {
        throw const StorageException('Android did not return a saved location.');
      }
      return SavedLocation(
        location: location,
        isContentUri: result?['isContentUri'] == true,
      );
    } on MissingPluginException {
      throw const StorageException('File saving is only available on Android.');
    } on PlatformException catch (error) {
      throw StorageException(error.message ?? 'The file could not be saved.');
    }
  }

  Future<void> openLocation(String location, {String? mimeType}) async {
    try {
      await _channel.invokeMethod<void>('openFile', {
        'location': location,
        'mimeType': mimeType,
      });
    } on MissingPluginException {
      throw const StorageException('Opening files is only available on Android.');
    } on PlatformException catch (error) {
      throw StorageException(error.message ?? 'No app can open this file.');
    }
  }

  Future<void> deleteLocation(String location) async {
    try {
      await _channel.invokeMethod<void>('deleteFile', {'location': location});
    } on MissingPluginException {
      throw const StorageException('File deletion is only available on Android.');
    } on PlatformException catch (error) {
      throw StorageException(error.message ?? 'The file could not be deleted.');
    }
  }
}

class StorageException implements Exception {
  const StorageException(this.message);
  final String message;

  @override
  String toString() => message;
}
