import 'package:flutter/material.dart';

import '../models/window_info.dart';
import '../services/supabase_service.dart';
import '../widgets/common_widgets.dart';
import 'controlwindow.dart';
import 'datahub.dart';
import 'profile.dart';

class PickWindowsScreen extends StatefulWidget {
  const PickWindowsScreen({super.key});

  static const String routeName = '/pickwindows';

  @override
  State<PickWindowsScreen> createState() => _PickWindowsScreenState();
}

class _PickWindowsScreenState extends State<PickWindowsScreen> {
  bool _isLoading = true;
  String? _error;
  List<WindowInfo> _windows = [];
  String? _role;
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _loadWindows();
  }

  Future<void> _loadWindows() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final user = SupabaseService.client.auth.currentUser;
      if (user == null) {
        throw 'You must log in first.';
      }

      final profile = await SupabaseService.client
          .from('profiles')
          .select('role,avatar_url,avatar_path')
          .eq('id', user.id)
          .single();

      final role = profile['role'] as String?;
      final avatarPath = profile['avatar_path'] as String?;
      String? avatarUrl = profile['avatar_url'] as String?;
      if (role == null) {
        throw 'No role found for this account.';
      }

      final data = await SupabaseService.client
          .from('windows')
          .select('id,name,service_id,services(name,prefix)')
          .order('name');

      var items = (data as List<dynamic>)
          .map((row) => WindowInfo.fromMap(row as Map<String, dynamic>))
          .toList();

      if (role == 'medical') {
        items = items.where((w) => w.serviceName == 'Clinic').toList();
      } else if (role == 'cashier') {
        items = items.where((w) => w.serviceName == 'Cashier').toList();
      } else if (role == 'registrar') {
        items = items.where((w) => w.serviceName == 'Registrar').toList();
      }

      items.sort((a, b) {
        final an = _windowNumberValue(a.name);
        final bn = _windowNumberValue(b.name);
        return an.compareTo(bn);
      });

      avatarUrl = await _resolveAvatarUrl(avatarPath);

      setState(() {
        _role = role;
        _avatarUrl = avatarUrl;
        _windows = items;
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
        leadingWidth: 60,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12, top: 6, bottom: 6),
          child: GestureDetector(
            onTap: () => ClickGuard.run(() async {
              await Navigator.pushNamed(context, ProfileScreen.routeName);
              if (mounted) {
                _loadWindows();
              }
            }),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: SizedBox(
                width: 36,
                height: 36,
                child: ClipOval(
                  child: _avatarUrl == null || _avatarUrl!.isEmpty
                      ? GlassPanel(
                          borderRadius: 999,
                          padding: EdgeInsets.zero,
                          child: Center(
                            child: Text(
                              _roleInitial(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        )
                      : Image.network(
                          _avatarUrl!,
                          fit: BoxFit.cover,
                        ),
                ),
              ),
            ),
          ),
        ),
        title: GlassTitlePill(
          text: '${_roleLabel()} - Pick Window',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => ClickGuard.run(
                () => Navigator.pushNamed(context, DataHubScreen.routeName),
              ),
              child: GlassPanel(
                borderRadius: 16,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: const Text(
                  'Manage',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
      body: GlassPage(
        padTop: false,
        child: Padding(
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + kToolbarHeight + 16,
          ),
          child: Column(
            children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 108,
                      child: GlassPanel(
                        borderRadius: 24,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 18,
                        ),
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _roleLabel(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 46,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.5,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Icon(
                                _roleIcon(),
                                color: Colors.white,
                                size: 48,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SizedBox(
                      height: 108,
                      child: GlassPanel(
                        borderRadius: 24,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 18,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LiveDateTimeText(
                              label: '',
                              showDate: true,
                              showTime: false,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            _LiveClockSeconds(
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 39),
                child: GlassPanel(
                  borderRadius: 28,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 20,
                  ),
                  child: _buildContent(context),
                ),
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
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
            onPressed: () => ClickGuard.run(_loadWindows),
            child: const Text('Retry'),
          ),
        ],
      );
    }

    if (_windows.isEmpty) {
      return const Center(child: Text('No windows found.'));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return Wrap(
          spacing: 24,
          runSpacing: 20,
          alignment: WrapAlignment.center,
          children: _windows
              .map(
                (window) => SizedBox(
                  width: (constraints.maxWidth - 48) / 3,
                  child: _WindowPickCard(
                    label: _windowNumber(window.name),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ControlWindowScreen(window: window),
                        ),
                      );
                    },
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  String _roleLabel() {
    if (_role == null || _role!.isEmpty) return 'STAFF';
    switch (_role) {
      case 'medical':
        return 'CLINIC';
      case 'cashier':
        return 'CASHIER';
      case 'registrar':
        return 'REGISTRAR';
      default:
        return _role!.toUpperCase();
    }
  }

  String _roleInitial() {
    switch (_role) {
      case 'medical':
        return 'M';
      case 'cashier':
        return 'C';
      case 'registrar':
        return 'R';
      case 'student':
        return 'S';
      default:
        return 'S';
    }
  }

  Future<String?> _resolveAvatarUrl(String? path) async {
    if (path == null || path.isEmpty) return null;
    try {
      return await SupabaseService.client.storage
          .from('uploads')
          .createSignedUrl(path, 3600);
    } catch (_) {
      return null;
    }
  }

  IconData _roleIcon() {
    switch (_role) {
      case 'medical':
        return Icons.medical_services_rounded;
      case 'cashier':
        return Icons.payments_rounded;
      case 'registrar':
        return Icons.folder_copy_rounded;
      default:
        return Icons.badge_rounded;
    }
  }

  String _windowNumber(String name) {
    final match = RegExp(r'\d+').firstMatch(name);
    return match?.group(0) ?? name;
  }

  int _windowNumberValue(String name) {
    final match = RegExp(r'\d+').firstMatch(name);
    return int.tryParse(match?.group(0) ?? '') ?? 0;
  }
}

class _WindowPickCard extends StatelessWidget {
  const _WindowPickCard({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => ClickGuard.run(onTap),
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 16,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            const Icon(Icons.groups_rounded, size: 74, color: Colors.black),
            const SizedBox(height: 8),
            const Text(
              'Window:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveClockSeconds extends StatelessWidget {
  const _LiveClockSeconds({required this.style});

  final TextStyle style;

  String _formatClock(DateTime dateTime) {
    int hour = dateTime.hour;
    final minutes = dateTime.minute.toString().padLeft(2, '0');
    final seconds = dateTime.second.toString().padLeft(2, '0');
    final isPm = hour >= 12;
    if (hour == 0) hour = 12;
    if (hour > 12) hour -= 12;
    final suffix = isPm ? 'PM' : 'AM';
    return '$hour:$minutes:$seconds $suffix';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DateTime>(
      stream: Stream<DateTime>.periodic(
        const Duration(seconds: 1),
        (_) => DateTime.now(),
      ),
      builder: (context, snapshot) {
        final now = snapshot.data ?? DateTime.now();
        return Text(
          _formatClock(now),
          style: style,
        );
      },
    );
  }
}
