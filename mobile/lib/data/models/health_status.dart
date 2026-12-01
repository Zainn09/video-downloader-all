import 'package:flutter/foundation.dart';

import 'inspection.dart';

@immutable
class AdapterHealth {
  const AdapterHealth({
    required this.platform,
    required this.displayName,
    required this.configured,
    required this.integration,
    required this.notes,
  });

  final MediaPlatform platform;
  final String displayName;
  final bool configured;
  final String integration;
  final List<String> notes;

  factory AdapterHealth.fromJson(dynamic raw) {
    final json = asMap(raw);
    return AdapterHealth(
      platform: MediaPlatform.fromWire(asString(json['platform'])),
      displayName: asString(json['display_name']) ?? 'Platform',
      configured: asBool(json['configured']),
      integration: asString(json['integration']) ?? 'none',
      notes: asList(json['notes']).whereType<String>().toList(growable: false),
    );
  }
}

@immutable
class HealthStatus {
  const HealthStatus({
    required this.status,
    required this.service,
    required this.version,
    required this.environment,
    required this.adapters,
    required this.uptimeSeconds,
  });

  final String status;
  final String service;
  final String version;
  final String environment;
  final List<AdapterHealth> adapters;
  final double uptimeSeconds;

  bool get isOk => status == 'ok';

  factory HealthStatus.fromJson(Map<String, dynamic> json) {
    final uptime = json['uptime_seconds'];
    return HealthStatus(
      status: asString(json['status']) ?? 'degraded',
      service: asString(json['service']) ?? 'Trioload API',
      version: asString(json['version']) ?? '—',
      environment: asString(json['environment']) ?? 'unknown',
      adapters: asList(json['adapters']).map(AdapterHealth.fromJson).toList(growable: false),
      uptimeSeconds: uptime is num ? uptime.toDouble() : 0,
    );
  }
}
