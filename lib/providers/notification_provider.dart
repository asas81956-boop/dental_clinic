import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_provider.dart';

// ═══════════════════════════════════════════════════════════
// NOTIFICATION PROVIDERS (FIXED - No .eq() on StreamBuilder)
// ═══════════════════════════════════════════════════════════

/// Stream للإشعارات غير المقروءة (Real-time)
final unreadCountProvider = StreamProvider<int>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(0);

  final doctorId = user.doctorId ?? user.authId;

  // ✅ FIXED: stream() مع eq() واحد فقط
  return Supabase.instance.client
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('doctor_id', doctorId)
      .map((data) {
        // فلترة is_read يدوياً
        final unread = data.where((n) => n['is_read'] == false).toList();
        return unread.length;
      });
});

/// Stream لكل الإشعارات (Real-time)
final notificationsProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value([]);

  final doctorId = user.doctorId ?? user.authId;

  // ✅ FIXED: stream() + eq() واحد فقط
  return Supabase.instance.client
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('doctor_id', doctorId)
      .order('created_at', ascending: false)
      .map((data) => data.cast<Map<String, dynamic>>());
});

/// Future لتعليم الإشعار كمقروء
final markAsReadProvider = FutureProvider.family<void, String>((ref, id) async {
  await Supabase.instance.client
      .from('notifications')
      .update({'is_read': true}).eq('id', id);
});
