import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/supabase_service.dart';
import '../style.dart';
import '../widgets/common_widgets.dart';
import 'dashboard.dart';
import 'pickwindows.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  static const String routeName = '/login';

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  String? _error;
  StreamSubscription<AuthState>? _authSub;
  bool _didNavigate = false;

  @override
  void initState() {
    super.initState();
    _redirectIfLoggedIn();
    _authSub = SupabaseService.client.auth.onAuthStateChange.listen((event) {
      if (event.session?.user != null && !_didNavigate) {
        _redirectIfLoggedIn();
      }
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> _redirectIfLoggedIn() async {
    final user = SupabaseService.client.auth.currentUser;
    if (user == null || _didNavigate) return;
    try {
      final role = await _ensureViewerRole(user.id);
      if (!mounted) return;
      _navigateByRole(role);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  Future<String> _ensureViewerRole(String userId) async {
    const dbRole = 'viewer';
    final profile = await SupabaseService.client
        .from('profiles')
        .select('role')
        .eq('id', userId)
        .maybeSingle();

    final existingRole = profile?['role'] as String?;
    if (existingRole != null && existingRole.isNotEmpty) {
      return existingRole;
    }

    try {
      await SupabaseService.client.from('profiles').insert({
        'id': userId,
        'role': dbRole,
      });
    } on PostgrestException catch (error) {
      if (!error.message.toLowerCase().contains('duplicate')) {
        rethrow;
      }
    }

    return dbRole;
  }

  void _navigateByRole(String role) {
    if (!mounted || _didNavigate) return;
    _didNavigate = true;
    final isViewerOrStudent = role == 'student' || role == 'viewer';
    final route = isViewerOrStudent
        ? DashboardScreen.routeName
        : PickWindowsScreen.routeName;
    Navigator.pushReplacementNamed(context, route);
  }

  Future<void> _signIn() async {
    const missingCredentials = 'Email and password are required.';
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();

      if (email.isEmpty || password.isEmpty) {
        throw missingCredentials;
      }

      final authResponse = await SupabaseService.client.auth
          .signInWithPassword(email: email, password: password);

      final user = authResponse.user ?? SupabaseService.client.auth.currentUser;
      if (user == null) throw 'Login failed.';

      final role = await _ensureViewerRole(user.id);
      if (!mounted) return;
      _navigateByRole(role);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted && !_didNavigate) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await SupabaseService.client.auth.signOut();
      final launchMode = kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.inAppWebView;
      await SupabaseService.client.auth.signInWithOAuth(
        OAuthProvider.google,
        authScreenLaunchMode: launchMode,
        redirectTo: 'uniqueue://auth-callback',
        queryParams: const {'prompt': 'select_account'},
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted && !_didNavigate) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _signInAsGuest() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await SupabaseService.client.auth.signInAnonymously();
      final user = response.user ?? SupabaseService.client.auth.currentUser;
      if (user == null) throw 'Unable to create a guest session.';

      final role = await _ensureViewerRole(user.id);
      if (!mounted) return;
      _navigateByRole(role);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted && !_didNavigate) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GlassBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.center,
                    child: Text(
                      'UniQueue',
                      style: TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  AppTextField(
                    label: 'Email',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    label: 'Password',
                    controller: _passwordController,
                    obscureText: true,
                  ),
                  const SizedBox(height: 20),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ErrorPanel(message: _error!),
                    ),
                  ElevatedButton(
                    onPressed: _isLoading ? null : () => ClickGuard.run(_signIn),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentBlue,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    child: const Text(
                      'Log In',
                      style: TextStyle(fontSize: 16, letterSpacing: 0.5),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _isLoading
                        ? null
                        : () => ClickGuard.run(_signInWithGoogle),
                    icon: const Icon(Icons.login),
                    label: const Text('Google Log In'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      side: BorderSide(
                        color: AppColors.primary.withAlpha(opacityToAlpha(0.7)),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed:
                        _isLoading ? null : () => ClickGuard.run(_signInAsGuest),
                    child: const Text(
                      'Guest Log In',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
