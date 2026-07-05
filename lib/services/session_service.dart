import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'; // ✅ لـ debugPrint

// ✅ Session Service - للتحقق من الجلسة والتوكن
// تستخدمها عشان تتأكد التوكن صحيح وما انتهت الجلسة

class SessionService {
  final _dio = Dio();

  // ضع URL الـ Backend تاعك هنا
  static const String _baseUrl = 'https://api.dentacloud.com';
  static const String _validateSessionEndpoint = '/auth/validate-session';

  SessionService() {
    // Setup Dio
    _dio.options.baseUrl = _baseUrl;
    _dio.options.connectTimeout = const Duration(seconds: 10);
    _dio.options.receiveTimeout = const Duration(seconds: 10);
  }

  // ✅ تحقق من صحة الجلسة
  Future<bool> validateSession(String token) async {
    try {
      debugPrint('🔍 التحقق من صحة الجلسة...');

      final response = await _dio.post(
        _validateSessionEndpoint,
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );

      if (response.statusCode == 200) {
        final data = response.data;
        final isValid = data['isValid'] ?? false;

        if (isValid) {
          debugPrint('✅ الجلسة صحيحة');
          return true;
        } else {
          debugPrint('❌ الجلسة غير صحيحة');
          return false;
        }
      } else {
        debugPrint('❌ حالة الـ Response غير متوقعة: ${response.statusCode}');
        return false;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        // غير مصرح (Unauthorized) - التوكن منتهي
        debugPrint('❌ التوكن انتهى أو غير صحيح');
        return false;
      } else if (e.response?.statusCode == 403) {
        // ممنوع (Forbidden) - المستخدم ما عنده صلاحيات
        debugPrint('❌ المستخدم ما عنده صلاحيات');
        return false;
      } else {
        debugPrint('❌ خطأ في الاتصال: $e');
        return false;
      }
    } catch (e) {
      debugPrint('❌ خطأ غير متوقع: $e');
      return false;
    }
  }

  // ✅ تحديث التوكن (Refresh Token)
  Future<String?> refreshToken(String refreshToken) async {
    try {
      debugPrint('🔄 محاولة تحديث التوكن...');

      final response = await _dio.post(
        '/auth/refresh-token',
        data: {
          'refreshToken': refreshToken,
        },
      );

      if (response.statusCode == 200) {
        final newToken = response.data['token'];
        debugPrint('✅ تم تحديث التوكن بنجاح');
        return newToken;
      } else {
        debugPrint('❌ فشل تحديث التوكن');
        return null;
      }
    } catch (e) {
      debugPrint('❌ خطأ في تحديث التوكن: $e');
      return null;
    }
  }

  // ✅ تحقق من حالة المستخدم
  Future<String?> getUserStatus(String userId, String token) async {
    try {
      debugPrint('👤 جلب حالة المستخدم...');

      final response = await _dio.get(
        '/users/$userId/status',
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
          },
        ),
      );

      if (response.statusCode == 200) {
        final status =
            response.data['status']; // approved, pending, rejected, deleted
        debugPrint('✅ حالة المستخدم: $status');
        return status;
      } else {
        return null;
      }
    } catch (e) {
      debugPrint('❌ خطأ في جلب الحالة: $e');
      return null;
    }
  }

  // ✅ نهاية الجلسة (Logout)
  Future<void> endSession(String token) async {
    try {
      debugPrint('🚪 إنهاء الجلسة...');

      await _dio.post(
        '/auth/logout',
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
          },
        ),
      );

      debugPrint('✅ تم إنهاء الجلسة');
    } catch (e) {
      debugPrint('⚠️ خطأ في إنهاء الجلسة: $e');
      // لا نرمي Exception هنا - حتى لو فشل الـ Logout في السيرفر
      // نحذف البيانات محلياً
    }
  }

  // ✅ تحقق من صلاحيات المستخدم
  Future<bool> hasPermission(String token, String permission) async {
    try {
      debugPrint('🔐 التحقق من الصلاحيات...');

      final response = await _dio.post(
        '/auth/check-permission',
        data: {
          'permission': permission,
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
          },
        ),
      );

      if (response.statusCode == 200) {
        final hasPermission = response.data['hasPermission'] ?? false;
        debugPrint('✅ الصلاحيات: $hasPermission');
        return hasPermission;
      } else {
        return false;
      }
    } catch (e) {
      debugPrint('❌ خطأ في التحقق من الصلاحيات: $e');
      return false;
    }
  }

  // ✅ الحصول على وقت انتهاء الجلسة
  Future<DateTime?> getSessionExpiryTime(String token) async {
    try {
      final response = await _dio.get(
        '/auth/session-info',
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
          },
        ),
      );

      if (response.statusCode == 200) {
        final expiryTime = response.data['expiresAt'];
        if (expiryTime != null) {
          return DateTime.parse(expiryTime);
        }
      }
      return null;
    } catch (e) {
      debugPrint('❌ خطأ في جلب معلومات الجلسة: $e');
      return null;
    }
  }
}
