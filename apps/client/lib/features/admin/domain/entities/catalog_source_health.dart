class CatalogSourceHealth {
  const CatalogSourceHealth({
    required this.provider,
    required this.requests,
    required this.successes,
    required this.misses,
    required this.failures,
    required this.averageLatencyMs,
    required this.successRate,
    this.lastRequestedAt,
    this.lastSuccessAt,
  });

  final String provider;
  final int requests;
  final int successes;
  final int misses;
  final int failures;
  final int averageLatencyMs;
  final double successRate;
  final DateTime? lastRequestedAt;
  final DateTime? lastSuccessAt;

  factory CatalogSourceHealth.fromJson(Map<String, dynamic> json) =>
      CatalogSourceHealth(
        provider: json['provider'] as String? ?? '',
        requests: (json['requests'] as num?)?.toInt() ?? 0,
        successes: (json['successes'] as num?)?.toInt() ?? 0,
        misses: (json['misses'] as num?)?.toInt() ?? 0,
        failures: (json['failures'] as num?)?.toInt() ?? 0,
        averageLatencyMs: (json['averageLatencyMs'] as num?)?.toInt() ?? 0,
        successRate: (json['successRate'] as num?)?.toDouble() ?? 0,
        lastRequestedAt: DateTime.tryParse(
          json['lastRequestedAt'] as String? ?? '',
        ),
        lastSuccessAt: DateTime.tryParse(
          json['lastSuccessAt'] as String? ?? '',
        ),
      );
}
