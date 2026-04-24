import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/window_info.dart';
import '../services/supabase_service.dart';
import '../widgets/common_widgets.dart';

class ControlWindowScreen extends StatefulWidget {
  const ControlWindowScreen({super.key, required this.window});

  final WindowInfo window;

  @override
  State<ControlWindowScreen> createState() => _ControlWindowScreenState();
}

class _ControlWindowScreenState extends State<ControlWindowScreen> {
  bool _isLoading = true;
  bool _isActionLoading = false;
  String? _error;
  TicketInfo? _current;
  List<TicketInfo> _servingList = [];
  int _waitingCount = 0;
  int _servingCount = 0;
  int _doneCount = 0;
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _refresh();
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
    _channel = SupabaseService.client.channel(
      'tickets-control-${widget.window.serviceId}',
    );
    _channel!
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'tickets',
          callback: (_) {
            if (mounted) {
              _refresh(showLoading: false);
            }
          },
        )
        .subscribe();
  }

  Future<void> _refresh({bool showLoading = true}) async {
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
      // All serving tickets for this service (to show other windows too)
      final data = await SupabaseService.client
          .from('tickets')
          .select('id,code,number,status,called_at,window_name,window_id')
          .eq('service_id', widget.window.serviceId)
          .eq('status', 'serving')
          .order('called_at', ascending: false)
          .limit(6);

      final items = (data as List<dynamic>)
          .map((row) => TicketInfo.fromMap(row as Map<String, dynamic>))
          .toList();

      // Current ticket for this specific window
      final currentData = await SupabaseService.client
          .from('tickets')
          .select('id,code,number,status,called_at,window_name,window_id')
          .eq('window_id', widget.window.id)
          .eq('status', 'serving')
          .order('called_at', ascending: false)
          .limit(1);

      final currentItems = (currentData as List<dynamic>)
          .map((row) => TicketInfo.fromMap(row as Map<String, dynamic>))
          .toList();

      final waiting = await SupabaseService.client
          .from('tickets')
          .select('id')
          .eq('service_id', widget.window.serviceId)
          .eq('status', 'waiting');
      final serving = await SupabaseService.client
          .from('tickets')
          .select('id')
          .eq('service_id', widget.window.serviceId)
          .eq('status', 'serving');
      final done = await SupabaseService.client
          .from('tickets')
          .select('id')
          .eq('service_id', widget.window.serviceId)
          .eq('status', 'done');

      if (!mounted) return;
      setState(() {
        _servingList = items;
        _current = currentItems.isNotEmpty ? currentItems.first : null;
        _waitingCount = (waiting as List<dynamic>).length;
        _servingCount = (serving as List<dynamic>).length;
        _doneCount = (done as List<dynamic>).length;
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

  Future<void> _callNext({required bool markDoneCurrent}) async {
    if (_isActionLoading) return;
    setState(() => _isActionLoading = true);

    try {
      if (markDoneCurrent && _current != null) {
        await SupabaseService.client
            .from('tickets')
            .update({'status': 'done'})
            .eq('id', _current!.id);
      }

      final next = await SupabaseService.client
          .from('tickets')
          .select('id')
          .eq('service_id', widget.window.serviceId)
          .eq('status', 'waiting')
          .order('number', ascending: true)
          .limit(1);

      if ((next as List<dynamic>).isNotEmpty) {
        final nextId = next.first['id'] as String;
        await SupabaseService.client
            .from('tickets')
            .update({
              'status': 'serving',
              'called_at': DateTime.now().toIso8601String(),
              'window_name': widget.window.name,
              'window_id': widget.window.id,
            })
            .eq('id', nextId);
      }

      await _refresh();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _isActionLoading = false);
    }
  }

  Future<void> _callCurrent() async {
    if (_current == null || _isActionLoading) return;
    setState(() => _isActionLoading = true);

    try {
      await SupabaseService.client.from('tickets').update({
        'called_at': DateTime.now().toIso8601String(),
        'window_name': widget.window.name,
        'window_id': widget.window.id,
      }).eq('id', _current!.id);
      await _refresh();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _isActionLoading = false);
    }
  }

  String _windowNumber(String? windowName) {
    final name = windowName ?? widget.window.name;
    final match = RegExp(r'\d+').firstMatch(name);
    return match?.group(0) ?? '--';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: GlassTitlePill(
          text: widget.window.name,
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: LiveDateTimeColumn(
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
      body: GlassPage(
        padTop: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.of(context).padding.top + kToolbarHeight + 16,
            16,
            16,
          ),
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Row(
                  children: [
                  Expanded(
                    flex: 5,
                    child: GlassPanel(
                      borderRadius: 24,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(
                                'NOW SERVING:',
                                style: TextStyle(
                                  fontSize: 38,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white
                                ),
                              ),
                          const SizedBox(height: 16),
                          if (_servingList.isEmpty)
                            const Text('No serving tickets yet.')
                          else
                            ..._servingList.map(
                              (ticket) => ServingRow(
                                window: _windowNumber(ticket.windowName),
                                code: ticket.code,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                    const SizedBox(width: 16),
                  Expanded(
                    flex: 4,
                    child: Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: GlassPanel(
                            borderRadius: 26,
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                const Text(
                                  'Currently Serving:',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _current?.code ?? '--',
                                  style: const TextStyle(
                                    fontSize: 120,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    _StatChip(
                                      label: 'Waiting',
                                      value: _waitingCount,
                                    ),
                                    _StatChip(
                                      label: 'Serving',
                                      value: _servingCount,
                                    ),
                                    _StatChip(
                                      label: 'Done',
                                      value: _doneCount,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        GlassPanel(
                          borderRadius: 26,
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton(
                                  onPressed: _isActionLoading
                                      ? null
                                      : () => ClickGuard.run(_callCurrent),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.black,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.7),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 30,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                  ),
                                  child: const Text(
                                    'Notify Customer',
                                    style: TextStyle(fontSize: 18),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: 160,
                                child: OutlinedButton(
                                  onPressed: _isActionLoading
                                      ? null
                                      : () => ClickGuard.run(
                                            () => _callNext(
                                              markDoneCurrent: true,
                                            ),
                                          ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.black,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.7),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                  ),
                                  child: const Text(
                                    'Next',
                                    style: TextStyle(fontSize: 18),
                                  ),
                                ),
                              ),
                                if (_error != null) ...[
                                  const SizedBox(height: 12),
                                  ErrorPanel(message: 'Error: $_error'),
                                ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  ],
                ),
        ),
      ),
    );
  }
}

class TicketInfo {
  const TicketInfo({
    required this.id,
    required this.code,
    required this.number,
    required this.status,
    required this.windowName,
    required this.windowId,
  });

  final String id;
  final String code;
  final int number;
  final String status;
  final String? windowName;
  final String? windowId;

  factory TicketInfo.fromMap(Map<String, dynamic> map) {
    return TicketInfo(
      id: map['id'] as String,
      code: map['code'] as String,
      number: map['number'] as int,
      status: map['status'] as String,
      windowName: map['window_name'] as String?,
      windowId: map['window_id'] as String?,
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value.toString(),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Colors.black,
            ),
          ),
        ],
      ),
    );
  }
}
