/// Result of the API `/health` check.
class HealthStatus {
  const HealthStatus({required this.isOk, required this.isDatabaseUp});

  factory HealthStatus.fromJson(Map<String, dynamic> json) {
    return HealthStatus(
      isOk: json['status'] == 'ok',
      isDatabaseUp: json['database'] == 'up',
    );
  }

  final bool isOk;
  final bool isDatabaseUp;
}
