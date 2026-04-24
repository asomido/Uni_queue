class WindowInfo {
  const WindowInfo({
    required this.id,
    required this.name,
    required this.serviceId,
    required this.serviceName,
    required this.servicePrefix,
  });

  final String id;
  final String name;
  final String serviceId;
  final String serviceName;
  final String servicePrefix;

  factory WindowInfo.fromMap(Map<String, dynamic> map) {
    final service = map['services'] as Map<String, dynamic>?;
    return WindowInfo(
      id: map['id'] as String,
      name: map['name'] as String,
      serviceId: map['service_id'] as String,
      serviceName: service?['name'] as String? ?? 'Service',
      servicePrefix: service?['prefix'] as String? ?? '',
    );
  }
}
