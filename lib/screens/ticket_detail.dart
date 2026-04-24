import 'package:flutter/material.dart';

import '../widgets/common_widgets.dart';

class TicketDetailScreen extends StatelessWidget {
  const TicketDetailScreen({super.key});

  static const String routeName = '/ticket-detail';

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    final ticket = args is Map<String, dynamic> ? args : null;

    if (ticket == null) {
      return const Scaffold(
        body: Center(child: Text('No ticket data.')),
      );
    }

    final service = ticket['services'] as Map<String, dynamic>?;
    final serviceName = service?['name'] as String? ?? 'Service';

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: const Text(
          'Ticket Detail',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: GlassPage(
        child: Center(
          child: GlassPanel(
            borderRadius: 24,
            padding: const EdgeInsets.all(24),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ticket['code'] as String? ?? '--',
                style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              _InfoRow(label: 'Service', value: serviceName),
              _InfoRow(label: 'Status', value: ticket['status'] as String? ?? '--'),
              _InfoRow(
                label: 'Window',
                value: ticket['window_name'] as String? ?? '--',
              ),
              _InfoRow(
                label: 'Created',
                value: ticket['created_at'] as String? ?? '--',
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 90, child: Text('$label:')),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
