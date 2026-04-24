import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/supabase_service.dart';
import '../widgets/common_widgets.dart';

class QueueBoardScreen extends StatefulWidget {
  const QueueBoardScreen({super.key});

  static const String routeName = '/queueboard';

  @override
  State<QueueBoardScreen> createState() => _QueueBoardScreenState();
}

class _QueueBoardScreenState extends State<QueueBoardScreen> {
  bool _isLoading = true;
  String? _error;
  List<ServiceCardData> _services = [];
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _loadServices();
    _subscribeToTickets();
  }

  @override
  void dispose() {
    if (_channel != null) {
      SupabaseService.client.removeChannel(_channel!);
    }
    super.dispose();
  }

  void _subscribeToTickets() {
    _channel = SupabaseService.client.channel('tickets-queueboard');
    _channel!
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'tickets',
          callback: (_) {
            if (mounted) {
              _loadServices(showLoading: false);
            }
          },
        )
        .subscribe();
  }

  Future<void> _loadServices({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    } else {
      setState(() {
        _error = null;
      });
    }

    try {
      final data = await SupabaseService.client
          .from('services')
          .select('id,name,prefix')
          .order('name');

      final rows = data as List<dynamic>;
      final services = await Future.wait(
        rows.map((row) async {
          final serviceId = row['id'] as String;
          final name = row['name'] as String;
          final prefix = row['prefix'] as String;

          final results = await Future.wait([
            SupabaseService.client
                .from('tickets')
                .select('code')
                .eq('service_id', serviceId)
                .eq('status', 'serving')
                .order('called_at', ascending: false)
                .limit(1),
            SupabaseService.client
                .from('tickets')
                .select('number')
                .eq('service_id', serviceId)
                .order('number', ascending: false)
                .limit(1),
          ]);

          final current = results[0] as List<dynamic>;
          final latest = results[1] as List<dynamic>;

          final currentCode =
              current.isEmpty ? '--' : current.first['code'] as String;

          final latestNumber =
              latest.isEmpty ? 0 : latest.first['number'] as int;

          final nextNumber = latestNumber + 1;
          final nextCode = _formatCode(prefix, nextNumber);

          return ServiceCardData(
            id: serviceId,
            name: name,
            prefix: prefix,
            currentCode: currentCode,
            nextNumber: nextNumber,
            nextCode: nextCode,
          );
        }),
      );

      if (!mounted) return;
      setState(() {
        _services = services;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _createTicket(ServiceCardData service) async {
    try {
      final user = SupabaseService.client.auth.currentUser;
      if (user == null) {
        throw 'You must log in first.';
      }

      final latest = await SupabaseService.client
          .from('tickets')
          .select('number')
          .eq('service_id', service.id)
          .order('number', ascending: false)
          .limit(1);

      final latestNumber = (latest as List<dynamic>).isEmpty
          ? 0
          : latest.first['number'] as int;

      final nextNumber = latestNumber + 1;
      final code = _formatCode(service.prefix, nextNumber);

      final inserted = await SupabaseService.client.from('tickets').insert({
        'service_id': service.id,
        'user_id': user.id,
        'number': nextNumber,
        'code': code,
        'status': 'waiting',
      }).select('created_at').single();

      if (!mounted) return;

      final createdRaw = inserted['created_at'] as String?;
      final issuedAt =
          createdRaw != null ? DateTime.parse(createdRaw).toLocal() : DateTime.now();
      showDialog(
        context: context,
        builder: (_) => TicketDialog(
          code: code,
          serviceName: service.name,
          issuedAt: issuedAt,
        ),
      );

      await _loadServices();
    } catch (e) {
      if (!mounted) return;
      showErrorSnackBar(context, 'Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: const GlassAppBar(
        title: GlassTitlePill(
          text: 'Queue up for UniQueue',
        ),
      ),
      body: GlassPage(
        child: Center(
          child: _isLoading
              ? const CircularProgressIndicator()
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final maxWidth = constraints.maxWidth;
                    final panelWidth = (maxWidth * 0.92).clamp(320.0, 1100.0);
                    return GlassPanel(
                      borderRadius: 28,
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: panelWidth,
                          maxWidth: panelWidth,
                          minHeight: 360,
                        ),
                        child: _buildContent(),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ErrorPanel(message: 'Error: $_error'),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => ClickGuard.run(_loadServices),
            child: const Text('Retry'),
          ),
        ],
      );
    }

    if (_services.isEmpty) {
      return const Center(child: Text('No services found.'));
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Wrap(
        spacing: 24,
        runSpacing: 24,
        alignment: WrapAlignment.center,
        children: _services
            .map(
              (service) => QueueServiceCard(
                service: service,
                onGetQueue: () => _createTicket(service),
              ),
            )
            .toList(),
      ),
    );
  }
}

String _formatCode(String prefix, int number) {
  return '$prefix${number.toString().padLeft(3, '0')}';
}

class ServiceCardData {
  const ServiceCardData({
    required this.id,
    required this.name,
    required this.prefix,
    required this.currentCode,
    required this.nextNumber,
    required this.nextCode,
  });

  final String id;
  final String name;
  final String prefix;
  final String currentCode;
  final int nextNumber;
  final String nextCode;
}

class QueueServiceCard extends StatelessWidget {
  const QueueServiceCard({
    super.key,
    required this.service,
    required this.onGetQueue,
  });

  final ServiceCardData service;
  final VoidCallback onGetQueue;

  IconData _iconForService(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('cash')) return Icons.payments_rounded;
    if (lower.contains('clinic') || lower.contains('medical')) {
      return Icons.medical_services_rounded;
    }
    if (lower.contains('reg')) return Icons.folder_copy_rounded;
    return Icons.assignment_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => ClickGuard.run(onGetQueue),
          child: GlassPanel(
            borderRadius: 24,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
            child: Column(
              children: [
                Icon(
                  _iconForService(service.name),
                  size: 64,
                  color: Colors.white,
                ),
                const SizedBox(height: 10),
                Text(
                  service.name.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'Get Queue:',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        service.nextCode,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'Current Queue:',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  service.currentCode,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TicketDialog extends StatelessWidget {
  const TicketDialog({
    super.key,
    required this.code,
    required this.serviceName,
    required this.issuedAt,
  });

  final String code;
  final String serviceName;
  final DateTime issuedAt;

  String _formatDate(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _formatTime(DateTime date) {
    int hour = date.hour;
    final minutes = date.minute.toString().padLeft(2, '0');
    final isPm = hour >= 12;
    if (hour == 0) hour = 12;
    if (hour > 12) hour -= 12;
    final suffix = isPm ? 'PM' : 'AM';
    return '$hour:$minutes $suffix';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SizedBox(
        width: 520,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                code,
                style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w800),
              ),
              const Divider(color: Colors.black, thickness: 2),
              const SizedBox(height: 8),
              TicketLine(label: 'Service', value: serviceName),
              TicketLine(label: 'Date', value: _formatDate(issuedAt)),
              TicketLine(label: 'Time Issued', value: _formatTime(issuedAt)),
              const TicketLine(label: 'Name', value: 'Student'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ClickGuard.run(() => Navigator.pop(context)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D5FBF),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text(
                  'Close',
                  style: TextStyle(fontSize: 16, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TicketLine extends StatelessWidget {
  const TicketLine({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              '$label:',
              style: const TextStyle(fontSize: 16),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
