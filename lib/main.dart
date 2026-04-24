// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/material.dart';

import 'screens/dashboard.dart';
import 'screens/datahub.dart';
import 'screens/login.dart';
import 'screens/pickwindows.dart';
import 'screens/profile.dart';
import 'screens/queueboard.dart';
import 'screens/services_list.dart';
import 'screens/storage_screen.dart';
import 'screens/ticket_detail.dart';
import 'screens/tickets_list.dart';
import 'services/supabase_service.dart';
import 'style.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    ErrorOverlay.report(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    ErrorOverlay.report(error, stack);
    return true;
  };
  await SupabaseService.init();
  await SupabaseService.ensureAnonymousSession();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'UniQueue',
      theme: AppTheme.themeData(),
      routes: {
        LoginScreen.routeName: (_) => const LoginScreen(),
        DashboardScreen.routeName: (_) => const DashboardScreen(),
        QueueBoardScreen.routeName: (_) => const QueueBoardScreen(),
        PickWindowsScreen.routeName: (_) => const PickWindowsScreen(),
        ProfileScreen.routeName: (_) => const ProfileScreen(),
        DataHubScreen.routeName: (_) => const DataHubScreen(),
        ServicesListScreen.routeName: (_) => const ServicesListScreen(),
        TicketsListScreen.routeName: (_) => const TicketsListScreen(),
        TicketDetailScreen.routeName: (_) => const TicketDetailScreen(),
        StorageScreen.routeName: (_) => const StorageScreen(),
      },
      initialRoute: LoginScreen.routeName,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.ltr,
        child: ErrorOverlay(child: child),
      ),
    );
  }
}

class ErrorOverlay extends StatefulWidget {
  const ErrorOverlay({super.key, required this.child});

  final Widget? child;

  static final _errors = StreamController<String>.broadcast();

  static void report(Object error, StackTrace? stack) {
    final message = error.toString();
    _errors.add(message);
  }

  @override
  State<ErrorOverlay> createState() => _ErrorOverlayState();
}

class _ErrorOverlayState extends State<ErrorOverlay> {
  String? _message;
  StreamSubscription<String>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = ErrorOverlay._errors.stream.listen((msg) {
      if (!mounted) return;
      setState(() => _message = msg);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          if (widget.child != null) widget.child!,
          if (_message != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                elevation: 6,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _message!,
                          style: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _message = null),
                        child: const Text(
                          'Dismiss',
                          style: TextStyle(color: Colors.black),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
