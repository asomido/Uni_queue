import 'package:flutter/material.dart';

import '../services/supabase_service.dart';
import '../style.dart';
import '../widgets/common_widgets.dart';

class ServicesListScreen extends StatefulWidget {
  const ServicesListScreen({super.key});

  static const String routeName = '/services';

  @override
  State<ServicesListScreen> createState() => _ServicesListScreenState();
}

class _ServicesListScreenState extends State<ServicesListScreen> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _services = [];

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
          .from('services')
          .select('id,name,prefix')
          .order('name');

      setState(() {
        _services = (data as List<dynamic>)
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

  Future<void> _openEditor({Map<String, dynamic>? service}) async {
    final nameController =
        TextEditingController(text: service?['name'] as String? ?? '');
    final prefixController =
        TextEditingController(text: service?['prefix'] as String? ?? '');
    final windowsController = TextEditingController(text: '3');
    int existingWindowCount = 0;
    if (service != null) {
      final windows = await SupabaseService.client
          .from('windows')
          .select('id,name')
          .eq('service_id', service['id']);
      existingWindowCount = (windows as List<dynamic>).length;
      windowsController.text = existingWindowCount.toString();
    }

    if (!mounted) return;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) {
        return AlertDialog(
          backgroundColor: AppColors.primary.withValues(alpha: 0.9),
          title: Text(
            service == null ? 'Add Service' : 'Edit Service',
            style: const TextStyle(color: Colors.white),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(label: 'Name', controller: nameController),
              const SizedBox(height: 12),
              AppTextField(label: 'Prefix', controller: prefixController),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Number of Windows',
                controller: windowsController,
                keyboardType: TextInputType.number,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  ClickGuard.run(() => Navigator.pop(context, false)),
              child: const Text('Cancel', style: TextStyle(color: Colors.white)),
            ),
            TextButton(
              onPressed: () =>
                  ClickGuard.run(() => Navigator.pop(context, true)),
              child: const Text('Save', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );

    if (saved != true) return;

    final name = nameController.text.trim();
    final prefix = prefixController.text.trim();
    if (name.isEmpty || prefix.isEmpty) return;

    final windowsCount = int.tryParse(windowsController.text.trim()) ?? 0;
    if (windowsCount <= 0) return;

    if (service == null) {
      final windowsCount =
          int.tryParse(windowsController.text.trim()) ?? 0;
      if (windowsCount <= 0) return;

      final inserted = await SupabaseService.client
          .from('services')
          .insert({'name': name, 'prefix': prefix})
          .select('id')
          .single();
      final serviceId = inserted['id'] as String;
      final windows = List.generate(
        windowsCount,
        (index) => {
          'name': 'Window ${index + 1}',
          'service_id': serviceId,
        },
      );
      await SupabaseService.client.from('windows').insert(windows);
    } else {
      await SupabaseService.client
          .from('services')
          .update({'name': name, 'prefix': prefix})
          .eq('id', service['id']);

      if (windowsCount != existingWindowCount) {
        final windows = await SupabaseService.client
            .from('windows')
            .select('id,name')
            .eq('service_id', service['id']);
        final list = (windows as List<dynamic>)
            .map((e) => e as Map<String, dynamic>)
            .toList();
        list.sort((a, b) {
          final an = _windowNumberValue(a['name'] as String);
          final bn = _windowNumberValue(b['name'] as String);
          return an.compareTo(bn);
        });

        if (windowsCount > list.length) {
          final toAdd = windowsCount - list.length;
          final start = list.length + 1;
          final newWindows = List.generate(
            toAdd,
            (i) => {
              'name': 'Window ${start + i}',
              'service_id': service['id'],
            },
          );
          await SupabaseService.client.from('windows').insert(newWindows);
        } else if (windowsCount < list.length) {
          final toDelete = list.sublist(windowsCount);
          final ids = toDelete.map((e) => e['id'] as String).toList();
          if (ids.isNotEmpty) {
            await SupabaseService.client
                .from('windows')
                .delete()
                .inFilter('id', ids);
          }
        }
      }
    }

    await _load();
  }

  Future<void> _deleteService(String id, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.primary.withValues(alpha: 0.9),
          title: const Text(
            'Delete service?',
            style: TextStyle(color: Colors.white),
          ),
          content: Text(
            'Are you sure you want to delete "$name"?',
            style: const TextStyle(color: Colors.white),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  ClickGuard.run(() => Navigator.pop(context, false)),
              child: const Text('Cancel', style: TextStyle(color: Colors.white)),
            ),
            TextButton(
              onPressed: () =>
                  ClickGuard.run(() => Navigator.pop(context, true)),
              child: const Text('Delete', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;
    await SupabaseService.client.from('services').delete().eq('id', id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: const Text(
          'Services',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: GlassPage(child: _buildBody()),
      floatingActionButton: FloatingActionButton(
        onPressed: () => ClickGuard.run(_openEditor),
        backgroundColor: AppColors.accentBlue,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(child: ErrorPanel(message: 'Error: $_error'));
    }
    if (_services.isEmpty) {
      return const Center(
        child: Text(
          'No services found.',
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _services.length,
      separatorBuilder: (_, unused) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final service = _services[index];
        return GlassPanel(
          borderRadius: 16,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${service['name']} (${service['prefix']})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              TextButton(
                onPressed: () =>
                    ClickGuard.run(() => _openEditor(service: service)),
                child: const Text('Edit', style: TextStyle(color: Colors.white)),
              ),
              TextButton(
                onPressed: () => ClickGuard.run(
                  () => _deleteService(
                    service['id'] as String,
                    service['name'] as String,
                  ),
                ),
                child:
                    const Text('Delete', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );
      },
    );
  }
}

int _windowNumberValue(String name) {
  final match = RegExp(r'\d+').firstMatch(name);
  return int.tryParse(match?.group(0) ?? '') ?? 0;
}
