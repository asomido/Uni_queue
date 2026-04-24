import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/supabase_service.dart';
import '../style.dart';
import '../widgets/common_widgets.dart';
import 'login.dart';
import 'profile.dart';
import 'queueboard.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  static const String routeName = '/dashboard';

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with SingleTickerProviderStateMixin {
  User? _user;
  String? _role;
  String? _activeTicket;
  DateTime? _lastNotifiedCall;
  DateTime? _ticketCreatedAt;
  int _aheadCount = 0;
  String? _avatarUrl;
  String? _ticketServiceName;
  String? _ticketStatus;

  List<ServingItem> _serving = [];
  bool _isLoading = true;
  String? _error;

  RealtimeChannel? _channel;
  StreamSubscription<AuthState>? _authSub;
  late final AnimationController _flashController;
  late final Animation<double> _flashAnimation;

  bool get _isViewerOrStudent =>
      _role == 'student' || _role == 'viewer';

  @override
  void initState() {
    super.initState();
    _user = SupabaseService.client.auth.currentUser;
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _flashAnimation = CurvedAnimation(
      parent: _flashController,
      curve: Curves.easeInOut,
    );
    _subscribeToAuth();
    _subscribeToTickets();
    _initialLoad();
  }

  @override
  void dispose() {
    if (_channel != null) {
      SupabaseService.client.removeChannel(_channel!);
    }
    _authSub?.cancel();
    _flashController.dispose();
    super.dispose();
  }

  void _subscribeToAuth() {
    _authSub = SupabaseService.client.auth.onAuthStateChange.listen((event) {
      setState(() {
        _user = event.session?.user;
      });
      _loadProfile();
      _loadMyTicket();
    });
  }

  void _subscribeToTickets() {
    _channel = SupabaseService.client.channel('tickets-dashboard');
    _channel!
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'tickets',
          callback: (_) {
            if (mounted) {
              _loadServingOnly();
              _loadMyTicket();
            }
          },
        )
        .subscribe();
  }

  Future<void> _initialLoad() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await Future.wait([
        _loadProfile(),
        _loadMyTicket(),
        _loadServingOnly(),
      ]);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadProfile() async {
    final user = SupabaseService.client.auth.currentUser;
    _user = user;
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _role = null;
        _avatarUrl = null;
      });
      return;
    }

    final profile = await SupabaseService.client
        .from('profiles')
        .select('role,avatar_url,avatar_path')
        .eq('id', user.id)
        .maybeSingle();
    final avatarPath = profile?['avatar_path'] as String?;
    String? avatarUrl = profile?['avatar_url'] as String?;
    avatarUrl = await _resolveAvatarUrl(avatarPath);
    if (!mounted) return;
    setState(() {
      _role = profile?['role'] as String?;
      _avatarUrl = avatarUrl;
    });
  }

  Future<void> _loadMyTicket() async {
    final user = SupabaseService.client.auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _activeTicket = null;
      });
      return;
    }

      final myTicket = await SupabaseService.client
          .from('tickets')
          .select('code,status,called_at,created_at,number,service_id')
        .eq('user_id', user.id)
        .inFilter('status', ['waiting', 'serving'])
        .order('created_at', ascending: false)
        .limit(1);

    String? code;
    String? status;
    DateTime? calledAt;
    DateTime? createdAt;
    int? number;
    String? serviceId;

    final myList = myTicket as List<dynamic>;
    if (myList.isNotEmpty) {
      final row = myList.first as Map<String, dynamic>;
      code = row['code'] as String?;
      status = row['status'] as String?;
      final calledRaw = row['called_at'] as String?;
      if (calledRaw != null) {
        final parsed = DateTime.tryParse(calledRaw);
        calledAt = parsed?.toLocal();
      }
      final createdRaw = row['created_at'] as String?;
      if (createdRaw != null) {
        final parsed = DateTime.tryParse(createdRaw);
        createdAt = parsed?.toLocal();
      }
      number = row['number'] as int?;
      serviceId = row['service_id'] as String?;
    }

    String? serviceName;
    int aheadCount = 0;
    if (number != null && serviceId != null) {
      final serviceRow = await SupabaseService.client
          .from('services')
          .select('name')
          .eq('id', serviceId)
          .maybeSingle();
      serviceName = serviceRow?['name'] as String?;

      final aheadList = await SupabaseService.client
          .from('tickets')
          .select('id')
          .eq('service_id', serviceId)
          .eq('status', 'waiting')
          .lt('number', number);
      aheadCount = (aheadList as List<dynamic>).length;
    }

    if (!mounted) return;
    setState(() {
      _activeTicket = code;
      _ticketCreatedAt = createdAt;
      _aheadCount = aheadCount;
      _ticketServiceName = serviceName;
      _ticketStatus = status;
    });

    if (mounted && code != null && status == 'serving' && calledAt != null) {
      if (_lastNotifiedCall == null || calledAt.isAfter(_lastNotifiedCall!)) {
        _lastNotifiedCall = calledAt;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Your number $code is now being called.')),
        );
      }
    }
  }

  Future<void> _loadServingOnly() async {
    try {
      final servingData = await SupabaseService.client
          .from('tickets')
          .select('code,window_id,windows(name),services(name)')
          .eq('status', 'serving')
          .order('called_at', ascending: false);

      final items = <ServingItem>[];
      final seenWindowIds = <String>{};

      for (final row in servingData as List<dynamic>) {
        final windowId = row['window_id'] as String?;
        if (windowId == null || windowId.isEmpty) {
          continue;
        }
        if (seenWindowIds.contains(windowId)) {
          continue;
        }
        seenWindowIds.add(windowId);

        final service = row['services'] as Map<String, dynamic>?;
        final window = row['windows'] as Map<String, dynamic>?;
        final serviceName = service?['name'] as String? ?? 'Service';
        final windowName = window?['name'] as String?;

        items.add(
          ServingItem(
            serviceName: serviceName,
            code: row['code'] as String,
            windowName: windowName,
            isActive: true,
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _serving = items;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
      });
    }
  }

  void _openLoginDialog() {
    Navigator.pushNamed(context, LoginScreen.routeName);
  }

  void _openQueueBoard() {
    if (!_isViewerOrStudent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Student login required.')),
      );
      return;
    }
    Navigator.pushNamed(context, QueueBoardScreen.routeName);
  }

  String _formatWindow(String? windowName) {
    if (windowName == null || windowName.trim().isEmpty) {
      return '--';
    }
    final match = RegExp(r'\d+').firstMatch(windowName);
    if (match != null) {
      return match.group(0)!.padLeft(2, '0');
    }
    return windowName;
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

  String _roleInitial(String? role) {
    switch (role) {
      case 'medical':
        return 'M';
      case 'cashier':
        return 'C';
      case 'registrar':
        return 'R';
      case 'student':
      case 'viewer':
        return 'S';
      default:
    final fallback = (_user?.email ?? 'U').trim();
    if (fallback.isEmpty) return 'U';
    return fallback.substring(0, 1).toUpperCase();
    }
  }

  String _formatDate(DateTime? dateTime) {
    if (dateTime == null) return '--';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[dateTime.month - 1]} ${dateTime.day}, ${dateTime.year}';
  }

  String _formatTime(DateTime? dateTime) {
    if (dateTime == null) return '--';
    int hour = dateTime.hour;
    final minutes = dateTime.minute.toString().padLeft(2, '0');
    final isPm = hour >= 12;
    if (hour == 0) hour = 12;
    if (hour > 12) hour -= 12;
    final suffix = isPm ? 'PM' : 'AM';
    return '$hour:$minutes $suffix';
  }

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
    final isStudent = _isViewerOrStudent;
    final isLoggedIn = _user != null;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        centerTitle: true,
        leadingWidth: 60,
        leading: isLoggedIn
            ? Padding(
                padding: const EdgeInsets.only(left: 12, top: 6, bottom: 6),
                child: GestureDetector(
                  onTap: () => ClickGuard.run(() async {
                    await Navigator.pushNamed(
                      context,
                      ProfileScreen.routeName,
                    );
                    if (mounted) {
                      _loadProfile();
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
                                    _roleInitial(_role),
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
              )
            : TextButton(
                onPressed: () => ClickGuard.run(_openLoginDialog),
                child: const Text(
                  'Log In',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
        title: const GlassTitlePill(
          text: 'UniQueue',
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          if (isStudent)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => ClickGuard.run(_openQueueBoard),
                child: GlassPanel(
                  borderRadius: 16,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: const [
                      Icon(Icons.queue, color: Colors.white, size: 16),
                      SizedBox(width: 6),
                      Text(
                        'Queue Up',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      body: GlassPage(
        padTop: false,
        child: Column(
          children: [
            Expanded(child: _buildBody()),
          ],
        ),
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

    final primaryActive = _serving.firstWhere(
      (item) => item.isActive,
      orElse: () => _serving.isNotEmpty
          ? _serving.first
          : const ServingItem(
              serviceName: '',
              code: '--',
              windowName: null,
              isActive: false,
            ),
    );
    final primary = primaryActive.serviceName.isEmpty ? null : primaryActive;
    final primaryWindow = _formatWindow(primary?.windowName);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 72, 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildClockCard(),
              const SizedBox(height: 16),
              _buildNowCallingCard(primary, primaryWindow),
              const SizedBox(height: 16),
              _buildTicketCard(),
              const SizedBox(height: 20),
              _buildServingList(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClockCard() {
    return GlassPanel(
      borderRadius: 24,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            StreamBuilder<DateTime>(
              stream: Stream<DateTime>.periodic(
                const Duration(seconds: 1),
                (_) => DateTime.now(),
              ),
              builder: (context, snapshot) {
                final now = snapshot.data ?? DateTime.now();
                return Text(
                  _formatClock(now),
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Text(
              _formatDate(DateTime.now()),
              style: const TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNowCallingCard(ServingItem? primary, String primaryWindow) {
    return GlassPanel(
      borderRadius: 24,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text(
              'Now Calling',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              primary?.serviceName ?? '--',
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                'Window $primaryWindow',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 18,
                ),
              ),
            ),
            const SizedBox(height: 12),
            AnimatedBuilder(
              animation: _flashAnimation,
              builder: (context, _) {
                final color = Color.lerp(
                  Colors.red,
                  Colors.white,
                  _flashAnimation.value,
                );
                return Text(
                  primary?.code ?? '--',
                  style: TextStyle(
                    fontSize: 48,
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTicketCard() {
    return GlassPanel(
      borderRadius: 24,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: (_activeTicket != null && _activeTicket!.trim().isNotEmpty)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _activeTicket!,
                    style: const TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Date Issued: ${_formatDate(_ticketCreatedAt)}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  Text(
                    'Time Issued: ${_formatTime(_ticketCreatedAt)}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  Text(
                    'Service: ${_ticketServiceName ?? '--'}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _ticketStatus == 'serving'
                        ? 'You are being called'
                        : 'Ahead of you: $_aheadCount',
                    style: TextStyle(
                      color: _ticketStatus == 'serving'
                          ? Colors.yellowAccent
                          : Colors.white70,
                    ),
                  ),
                ],
              )
            : const Center(
                child: Text(
                  'No ticket yet',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildServingList() {
    if (_serving.isEmpty) {
      return GlassPanel(
        borderRadius: 24,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Center(
            child: Text(
              'Now Serving: --',
              style:
                  TextStyle(color: Colors.white.withAlpha(opacityToAlpha(0.7))),
            ),
          ),
        ),
      );
    }

    return GlassPanel(
      borderRadius: 24,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Now Serving',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            ..._serving.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: _ServingChip(
                  service: item.serviceName,
                  window: _formatWindow(item.windowName),
                  code: item.code,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServingChip extends StatelessWidget {
  const _ServingChip({
    required this.service,
    required this.window,
    required this.code,
  });

  final String service;
  final String window;
  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              service,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            'Window $window',
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(width: 16),
          Text(
            code,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class ServingItem {
  const ServingItem({
    required this.serviceName,
    required this.code,
    required this.windowName,
    required this.isActive,
  });

  final String serviceName;
  final String code;
  final String? windowName;
  final bool isActive;
}





