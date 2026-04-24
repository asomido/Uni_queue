import 'package:flutter/material.dart';

import '../services/supabase_service.dart';
import '../widgets/common_widgets.dart';
import 'ticket_detail.dart';

class TicketsListScreen extends StatefulWidget {
  const TicketsListScreen({super.key});

  static const String routeName = '/tickets';

  @override
  State<TicketsListScreen> createState() => _TicketsListScreenState();
}

class _TicketsListScreenState extends State<TicketsListScreen> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _tickets = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final data = await SupabaseService.client
          .from('tickets')
          .select('id,code,status,created_at,services(name),window_name')
          .order('created_at', ascending: false);

      setState(() {
        _tickets = (data as List<dynamic>)
            .map((e) => e as Map<String, dynamic>)
            .toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: const Text(
          'Tickets',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: GlassPage(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(child: ErrorPanel(message: 'Error: $_error'));
    }
    if (_tickets.isEmpty) {
      return const Center(child: Text('No tickets found.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _tickets.length,
      separatorBuilder: (_, unused) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final ticket = _tickets[index];
        final service = ticket['services'] as Map<String, dynamic>?;
        final serviceName = service?['name'] as String? ?? 'Service';
        final windowName = ticket['window_name'] as String? ?? '--';
        return GestureDetector(
          onTap: () => ClickGuard.run(
            () => Navigator.pushNamed(
              context,
              TicketDetailScreen.routeName,
              arguments: ticket,
            ),
          ),
          child: GlassPanel(
            borderRadius: 16,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${ticket['code']} • $serviceName',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(windowName),
              ],
            ),
          ),
        );
      },
    );
  }
}
