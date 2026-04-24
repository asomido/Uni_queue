import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static const String url = 'https://nskdisybhsgzqcfaympz.supabase.co';
  static const String anonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im5za2Rpc3liaHNnenFjZmF5bXB6Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQ2OTQzODAsImV4cCI6MjA5MDI3MDM4MH0.LOSG1nFEb4T-Se6GHjZ3rlEc5xSFYZmUTdHbwSshp3k';

  static Future<void> init() async {
    await Supabase.initialize(
      url: SupabaseService.url,
      anonKey: SupabaseService.anonKey,
    );
  }

  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> ensureAnonymousSession() async {
    final session = client.auth.currentSession;
    if (session == null) {
      try {
        await client.auth.signInAnonymously();
      } catch (_) {
        // Anonymous auth might be disabled; app can still run without it.
      }
    }
  }
}

