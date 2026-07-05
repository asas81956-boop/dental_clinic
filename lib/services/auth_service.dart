// lib/services/auth_service.dart

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env.dart';
import '../models/app_user.dart';

class AuthService {
  SupabaseClient get _client => Supabase.instance.client;

  /// ═══════════════════════════════════════════════════
  /// جلب بيانات المستخدم الحالي + التحقق من الصلاحيات
  /// ═══════════════════════════════════════════════════
  Future<AppUser?> currentUser() async {
    final session = _client.auth.currentSession;
    if (session == null) return null;

    final authId = session.user.id;
    final email = session.user.email ?? '';

    final doctor = await _client
        .from('doctors')
        .select()
        .eq('auth_id', authId)
        .maybeSingle();

    if (doctor == null) return null;

    final status = (doctor['status'] as String? ?? 'pending').toLowerCase();
    final isAdmin = email.toLowerCase() == Env.adminEmail.toLowerCase();

    return AppUser(
      authId: authId,
      doctorId: doctor['id'] as String?,
      email: email,
      fullName: doctor['full_name'] as String? ?? '',
      clinicName: doctor['clinic_name'] as String? ?? '',
      isAdmin: isAdmin,
      isApproved:
          status == 'active' || status == 'suspended' || status == 'banned',
      isActive: status == 'active',
      role: isAdmin ? 'admin' : 'doctor',
    );
  }

  /// ═══════════════════════════════════════════════════
  /// تسجيل الدخول مع فحص الموافقة
  /// ═══════════════════════════════════════════════════
  Future<AppUser?> login(String email, String password) async {
    try {
      debugPrint('🔐 محاولة تسجيل الدخول: $email');

      final res = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      if (res.user == null) throw Exception('فشل تسجيل الدخول');

      debugPrint('✅ تسجيل الدخول في Authentication نجح');

      final user = await currentUser();

      // 1. الحساب موجود بس ما تم نقله لجدول الأطباء (pending approval)
      if (user == null) {
        debugPrint('⚠️ المستخدم موجود في Auth لكن لا يوجد في جدول doctors');

        // ⭐ فحص إذا في طلب معلق
        final pendingReq = await _client
            .from('registration_requests')
            .select('id')
            .eq('email', email.toLowerCase())
            .maybeSingle();

        await logout(); // تسجيل خروج فوراً

        if (pendingReq != null) {
          throw Exception('pending_approval: حسابك في انتظار موافقة الإدارة');
        }

        throw Exception(
            'account_not_found: الحساب غير مكتمل، تواصل مع الإدارة');
      }

      debugPrint('👤 تم جلب بيانات المستخدم بنجاح');

      // 2. فحص الأمان (ما عدا الأدمن)
      if (!user.isAdmin) {
        if (!user.isApproved) {
          debugPrint('⏳ الحساب غير موافق عليه');
          await logout();
          throw Exception(
              'pending_approval: لم يتم الموافقة على تفعيل حسابك بعد من قبل الإدارة');
        }
        if (!user.isActive) {
          debugPrint('⏸️ الحساب معلق');
          await logout();
          throw Exception(
              'account_suspended: تم تعليق حسابك مؤقتاً، تواصل مع الإدارة');
        }
      }

      debugPrint('✅ تسجيل الدخول ناجح');
      return user;
    } catch (e) {
      debugPrint('❌ خطأ في تسجيل الدخول: $e');
      rethrow;
    }
  }

  /// ═══════════════════════════════════════════════════
  /// تسجيل جديد → طلب معلق في registration_requests
  /// ═══════════════════════════════════════════════════
  Future<void> signup({
    required String email,
    required String password,
    required String fullName,
    required String clinicName,
    required String phone,
    required String specialization,
    required String licenseNumber,
  }) async {
    try {
      debugPrint('📝 جاري إنشاء حساب...');

      // 1. إنشاء حساب في Auth
      final auth = await _client.auth.signUp(
        email: email,
        password: password,
      );

      if (auth.user == null) {
        throw Exception('فشل إنشاء الحساب');
      }

      debugPrint('✅ تم إنشاء الحساب: ${auth.user!.id}');

      // ⭐⭐⭐ 2. سجل خروج فوراً قبل أي شي!
      // Supabase Auth بيعمل auto sign-in بعد signUp
      await _client.auth.signOut();
      debugPrint('✅ تم تسجيل الخروج فوراً');

      // 3. أضف الطلب لـ registration_requests
      await _client.from('registration_requests').insert({
        'auth_id': auth.user!.id,
        'full_name': fullName,
        'email': email.toLowerCase(),
        'phone': phone,
        'clinic_name': clinicName,
        'specialization': specialization,
        'license_number': licenseNumber,
        'status': 'pending',
      });

      debugPrint('✅ تم حفظ الطلب');
    } catch (e) {
      debugPrint('❌ خطأ: $e');
      throw Exception('فشل التسجيل: $e');
    }
  }

  /// ═══════════════════════════════════════════════════
  /// تسجيل الخروج
  /// ═══════════════════════════════════════════════════
  Future<void> logout() async {
    try {
      debugPrint('🚪 جاري تسجيل الخروج...');
      await _client.auth.signOut();
      debugPrint('✅ تم تسجيل الخروج بنجاح');
    } catch (e) {
      debugPrint('❌ خطأ في تسجيل الخروج: $e');
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════
  // إدارة المستخدمين - للأدمن فقط
  // ═══════════════════════════════════════════════════

  Future<List<Map<String, dynamic>>> getAllUsers() async {
    try {
      debugPrint('🔍 جاري جلب جميع المستخدمين من doctors...');
      final response = await _client.from('doctors').select('''
            id,
            auth_id,
            full_name,
            email,
            phone,
            clinic_name,
            specialization,
            license_number,
            status,
            created_at,
            updated_at,
            is_verified
          ''').order('created_at', ascending: false);

      debugPrint('✅ تم جلب ${response.length} مستخدم');
      return List<Map<String, dynamic>>.from(response ?? []);
    } catch (e) {
      debugPrint('❌ خطأ في جلب المستخدمين: $e');
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getPendingRequests() async {
    try {
      debugPrint('⏳ جاري جلب الطلبات المعلقة...');
      final response = await _client.from('registration_requests').select('''
            id,
            auth_id,
            full_name,
            email,
            phone,
            clinic_name,
            specialization,
            license_number,
            status,
            created_at
          ''').eq('status', 'pending').order('created_at', ascending: false);

      debugPrint('✅ تم جلب ${response.length} طلب معلق');
      return List<Map<String, dynamic>>.from(response ?? []);
    } catch (e) {
      debugPrint('❌ خطأ في جلب الطلبات: $e');
      rethrow;
    }
  }

  /// ✅ الموافقة على طلب + نقل لجدول الأطباء
  Future<void> approveRequest(String requestId) async {
    try {
      debugPrint('✅ جاري الموافقة على الطلب: $requestId');

      // 1. جلب بيانات الطلب
      final request = await _client
          .from('registration_requests')
          .select()
          .eq('id', requestId)
          .single();

      final authId = request['auth_id'] as String?;
      if (authId == null) throw Exception('الطلب لا يحتوي على auth_id');

      debugPrint('📋 تم جلب بيانات الطلب: $authId');

      // 2. تحقق من أن المستخدم لا يوجد بالفعل في doctors
      final existingDoctor = await _client
          .from('doctors')
          .select('id')
          .eq('auth_id', authId)
          .maybeSingle();

      if (existingDoctor != null) {
        debugPrint('⚠️ المستخدم موجود بالفعل في جدول doctors');
        throw Exception('هذا المستخدم موجود بالفعل في النظام');
      }

      // 3. إضافة للأطباء
      await _client.from('doctors').insert({
        'auth_id': authId,
        'full_name': request['full_name'],
        'email': (request['email'] as String).toLowerCase(),
        'phone': request['phone'],
        'clinic_name': request['clinic_name'],
        'specialization': request['specialization'],
        'license_number': request['license_number'],
        'status': 'active',
        'created_at': DateTime.now().toIso8601String(),
        'is_verified': true,
        'verification_date': DateTime.now().toIso8601String(),
      });

      debugPrint('✅ تم إضافة الطبيب لجدول doctors');

      // 4. تحديث حالة الطلب
      await _client
          .from('registration_requests')
          .update({'status': 'approved'}).eq('id', requestId);

      debugPrint('✅ تم تحديث حالة الطلب إلى approved');
    } catch (e) {
      debugPrint('❌ خطأ في الموافقة على الطلب: $e');
      rethrow;
    }
  }

  Future<void> rejectRequest(String requestId) async {
    try {
      debugPrint('❌ جاري رفض الطلب: $requestId');
      await _client
          .from('registration_requests')
          .update({'status': 'rejected'}).eq('id', requestId);
      debugPrint('✅ تم رفض الطلب بنجاح');
    } catch (e) {
      debugPrint('❌ خطأ في رفض الطلب: $e');
      rethrow;
    }
  }

  Future<void> updateUserStatus(String doctorId, String newStatus) async {
    try {
      debugPrint('🔄 جاري تحديث حالة المستخدم $doctorId إلى $newStatus');
      final validStatuses = [
        'pending',
        'active',
        'suspended',
        'banned',
        'deleted'
      ];
      if (!validStatuses.contains(newStatus)) {
        throw Exception('حالة غير صحيحة: $newStatus');
      }

      await _client.from('doctors').update({
        'status': newStatus,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', doctorId);

      debugPrint('✅ تم تحديث الحالة بنجاح');
    } catch (e) {
      debugPrint('❌ خطأ في تحديث الحالة: $e');
      rethrow;
    }
  }

  Future<void> deleteUserPermanently(String doctorId, String authId) async {
    try {
      debugPrint('🗑️ جاري حذف المستخدم $doctorId نهائياً...');
      await _client.from('doctors').delete().eq('id', doctorId);
      debugPrint('✅ تم حذف المستخدم من جدول doctors');

      try {
        await _client.functions.invoke(
          'delete-auth-user',
          body: {'auth_id': authId},
        );
        debugPrint('✅ تم حذف المستخدم من Authentication');
      } catch (e) {
        debugPrint('⚠️ لم يتم حذف المستخدم من Auth: $e');
      }
    } catch (e) {
      debugPrint('❌ خطأ في الحذف: $e');
      rethrow;
    }
  }

  Future<Map<String, int>> getUsersStats() async {
    try {
      debugPrint('📊 جاري حساب الإحصائيات...');
      final doctorsResponse = await _client.from('doctors').select('status');
      final doctorsList =
          List<Map<String, dynamic>>.from(doctorsResponse ?? []);

      final pendingResponse = await _client
          .from('registration_requests')
          .select()
          .eq('status', 'pending');
      final pendingList =
          List<Map<String, dynamic>>.from(pendingResponse ?? []);

      return {
        'total': doctorsList.length,
        'pending': pendingList.length,
        'active': doctorsList.where((u) => u['status'] == 'active').length,
        'suspended':
            doctorsList.where((u) => u['status'] == 'suspended').length,
        'banned': doctorsList.where((u) => u['status'] == 'banned').length,
        'deleted': doctorsList.where((u) => u['status'] == 'deleted').length,
      };
    } catch (e) {
      debugPrint('❌ خطأ في حساب الإحصائيات: $e');
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getUsersByStatus(String status) async {
    try {
      debugPrint('🔍 جاري جلب المستخدمين بحالة: $status');
      final response = await _client
          .from('doctors')
          .select()
          .eq('status', status)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(response ?? []);
    } catch (e) {
      debugPrint('❌ خطأ في جلب المستخدمين: $e');
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    try {
      debugPrint('🔍 جاري البحث عن: $query');
      final response = await _client.from('doctors').select().or(
          'full_name.ilike.%$query%,email.ilike.%$query%,clinic_name.ilike.%$query%');
      return List<Map<String, dynamic>>.from(response ?? []);
    } catch (e) {
      debugPrint('❌ خطأ في البحث: $e');
      rethrow;
    }
  }

  Future<bool> emailExists(String email) async {
    try {
      final request = await _client
          .from('registration_requests')
          .select('id')
          .eq('email', email.toLowerCase())
          .maybeSingle();
      if (request != null) return true;

      final doctor = await _client
          .from('doctors')
          .select('id')
          .eq('email', email.toLowerCase())
          .maybeSingle();
      return doctor != null;
    } catch (e) {
      debugPrint('❌ خطأ في التحقق من البريد: $e');
      return false;
    }
  }

  Future<int> getPendingRequestsCount() async {
    try {
      final response = await _client
          .from('registration_requests')
          .select('id')
          .eq('status', 'pending');
      return (response ?? []).length;
    } catch (e) {
      debugPrint('❌ خطأ في حساب الطلبات المعلقة: $e');
      return 0;
    }
  }

  Future<String> doctorQueryId(String authId, String? doctorId) async {
    if (doctorId != null && doctorId.isNotEmpty) return doctorId;

    try {
      final row = await _client
          .from('doctors')
          .select('id')
          .eq('auth_id', authId)
          .maybeSingle();
      return row?['id'] as String? ?? authId;
    } catch (e) {
      debugPrint('⚠️ خطأ في جلب معرف الطبيب: $e');
      return authId;
    }
  }
}
