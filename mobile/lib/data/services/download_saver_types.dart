class DownloadOutcome {
  const DownloadOutcome({
    required this.cancelled,
    this.receivedBytes = 0,
    this.fileName,
    this.location,
    this.note,
    this.savedToDownloads = false,
  });

  final bool cancelled;
  final int receivedBytes;
  final String? fileName;
  final String? location;
  final String? note;
  final bool savedToDownloads;
}

class DownloadException implements Exception {
  const DownloadException(this.message);
  final String message;

  @override
  String toString() => message;
}
