import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/inspection.dart';
import 'settings_controller.dart';

class DetectionBundle {
  const DetectionBundle({required this.detection, this.metadata});

  final Inspection detection;
  final Inspection? metadata;

  Inspection get detailed => metadata ?? detection;
}

/// Runs the two-step inspect flow: quick detection, then richer metadata.
/// Metadata failures are intentionally non-fatal; detection stands alone.
final detectionBundleProvider = FutureProvider.family<DetectionBundle, String>((ref, url) async {
  final api = ref.watch(apiClientProvider);
  final detection = await api.detect(url);

  Inspection? metadata;
  if (detection.valid && detection.supportedPlatform && !detection.isUnavailable) {
    try {
      metadata = await api.metadata(url);
    } catch (_) {
      // The preview is optional. Keep the detection result.
    }
  }
  return DetectionBundle(detection: detection, metadata: metadata);
});
