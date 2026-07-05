import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_provider.dart';
import '../services/auth_service.dart';

final searchQueryProvider = StateProvider<String>((ref) => '');

final searchResultsProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, query) async {
  if (query.trim().length < 2) return [];

  final client = Supabase.instance.client;
  final user = ref.read(authStateProvider).valueOrNull;
  if (user == null) return [];

  final authService = AuthService();
  final queryId = await authService.doctorQueryId(user.authId, user.doctorId);

  // Search patients
  final patients = await client
      .from('patients')
      .select('id, first_name, last_name, phone, created_at')
      .eq('doctor_id', queryId)
      .or('first_name.ilike.%$query%,last_name.ilike.%$query%,phone.ilike.%$query%')
      .limit(5);

  // Search appointments with patient info
  final appointments = await client
      .from('appointments')
      .select('id, appointment_date, status, notes, patients(id, first_name, last_name, phone)')
      .eq('doctor_id', queryId)
      .or('patients.first_name.ilike.%$query%,patients.last_name.ilike.%$query%,patients.phone.ilike.%$query%')
      .limit(5);

  return [
    ...(patients as List).map((p) => {...p, 'type': 'patient'}),
    ...(appointments as List).map((a) => {...a, 'type': 'appointment'}),
  ];
});
