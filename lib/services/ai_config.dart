import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

/// Manages the AI server URL dynamically for all platforms.
///
/// Priority:
/// 1. User-defined URL (saved in SharedPreferences)
/// 2. Auto-detected URL based on platform
/// 3. Auto-discovery by pinging common local IPs
///
/// UPDATED: Now supports Supabase Edge Functions URL as primary
class AiConfig {
  static const String _prefsKey = 'ai_server_url';
  static const String _prefsUseSupabaseKey = 'use_supabase_functions';

  static String? _cachedUrl;
  static bool? _cachedUseSupabase;
  static String? _lastError;

  /// Get the Supabase Edge Functions base URL
  /// This is the PRIMARY method for production
  static String getSupabaseFunctionsUrl() {
    // Replace with your actual Supabase project URL
    // Example: 'https://your-project.supabase.co/functions/v1'
    return 'https://your-project.supabase.co/functions/v1';
  }

  /// Check if we should use Supabase Edge Functions (recommended)
  static Future<bool> getUseSupabase() async {
    if (_cachedUseSupabase != null) return _cachedUseSupabase!;

    final prefs = await SharedPreferences.getInstance();
    _cachedUseSupabase = prefs.getBool(_prefsUseSupabaseKey) ?? true;
    return _cachedUseSupabase!;
  }

  /// Set whether to use Supabase Edge Functions
  static Future<void> setUseSupabase(bool value) async {
    _cachedUseSupabase = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsUseSupabaseKey, value);
  }

  /// Get the best available base URL for AI endpoints
  ///
  /// If useSupabase is true (default), returns Supabase Functions URL
  /// Otherwise falls back to custom/local server
  static Future<String> getBaseUrl() async {
    if (_cachedUrl != null) return _cachedUrl!;

    final useSupabase = await getUseSupabase();

    if (useSupabase) {
      _cachedUrl = getSupabaseFunctionsUrl();
      return _cachedUrl!;
    }

    // 1. Check user preference (for custom/local server)
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefsKey);
    if (saved != null && saved.isNotEmpty) {
      _cachedUrl = saved;
      return saved;
    }

    // 2. Platform defaults
    final platformDefault = _getPlatformDefault();
    if (platformDefault != null) {
      _cachedUrl = platformDefault;
      return platformDefault;
    }

    // 3. Auto-discovery (mobile/desktop on same WiFi)
    final discovered = await _discoverServer();
    if (discovered != null) {
      _cachedUrl = discovered;
      return discovered;
    }

    // Fallback
    return 'http://localhost:3000/api';
  }

  /// Get specific function URL
  static Future<String> getFunctionUrl(String functionName) async {
    final baseUrl = await getBaseUrl();
    return '$baseUrl/$functionName';
  }

  /// Force a specific URL (e.g., user inputs their PC IP)
  static Future<void> setBaseUrl(String url) async {
    final clean = url.endsWith('/api') ? url : '$url/api';
    _cachedUrl = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, clean);
  }

  /// Clear saved URL and rediscover
  static Future<void> reset() async {
    _cachedUrl = null;
    _cachedUseSupabase = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
    await prefs.remove(_prefsUseSupabaseKey);
  }

  static String? _getPlatformDefault() {
    if (kIsWeb) return 'http://localhost:3000/api';
    if (Platform.isAndroid) {
      return 'http://10.0.2.2:3000/api';
    }
    if (Platform.isIOS) {
      return 'http://localhost:3000/api';
    }
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      return 'http://localhost:3000/api';
    }
    return null;
  }

  /// Try to discover server on common local IPs
  static Future<String?> _discoverServer() async {
    if (kIsWeb) return null;

    final candidates = <String>[];
    for (final subnet in ['192.168.1', '192.168.0', '192.168.8', '10.0.0']) {
      for (int i = 1; i <= 254; i++) {
        candidates.add('http://$subnet.$i:3000/api');
      }
    }
    final limited = candidates.take(20).toList();

    for (final url in limited) {
      try {
        final response = await http
            .get(Uri.parse(url.replaceFirst('/api', '/health')))
            .timeout(const Duration(milliseconds: 800));
        if (response.statusCode == 200) {
          return url;
        }
      } catch (_) {
        // ignore
      }
    }
    return null;
  }

  static String? get lastError => _lastError;

  /// Set last error for debugging
  static void setLastError(String error) {
    _lastError = error;
  }
}
