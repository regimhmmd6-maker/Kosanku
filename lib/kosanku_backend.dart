import 'package:supabase_flutter/supabase_flutter.dart';

/// Compile-time Supabase configuration. The publishable key is safe for
/// client use only when Row Level Security and database policies are enabled.
class KosankuBackend {
  static const projectUrl = String.fromEnvironment('SUPABASE_URL');
  static const publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get enabled =>
      projectUrl.isNotEmpty && publishableKey.isNotEmpty;

  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> initialize() async {
    if (!enabled) return;
    await Supabase.initialize(
      url: projectUrl,
      publishableKey: publishableKey,
    );
  }
}
