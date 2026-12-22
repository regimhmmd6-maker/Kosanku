import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase client configuration supplied at build time with --dart-define.
/// The publishable key is intended for client applications; never use a
/// service_role or secret key in a mobile app.
class KosankuBackend {
  static const projectUrl = String.fromEnvironment('SUPABASE_URL');
  static const publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get enabled =>
      projectUrl.startsWith('https://') && publishableKey.isNotEmpty;

  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> initialize() async {
    if (!enabled) return;
    await Supabase.initialize(
      url: projectUrl,
      publishableKey: publishableKey,
    );
  }
}
