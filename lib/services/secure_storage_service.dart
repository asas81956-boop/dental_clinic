import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart'; // ✅ لـ debugPrint

// ✅ هذي Service لحفظ البيانات الحساسة بشكل آمن
// تستخدمها عشان تحفظ التوكن والـ User ID بدون ما تخاف على الأمان

class SecureStorageService {
  static const String _tokenKey = 'auth_token';
  static const String _userIdKey = 'user_id';
  static const String _userEmailKey = 'user_email';
  static const String _userDataKey = 'user_data';

  // استخدم FlutterSecureStorage (محفوظ في Keychain/Keystore)
  final _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      keyCipherAlgorithm:
          KeyCipherAlgorithm.RSA_ECB_OAEPwithSHA_256andMGF1Padding,
      storageCipherAlgorithm: StorageCipherAlgorithm.AES_GCM_NoPadding,
      resetOnError: true,
    ),
  );

  // ✅ احفظ التوكن
  Future<void> saveToken(String token) async {
    try {
      await _secureStorage.write(
        key: _tokenKey,
        value: token,
      );
      debugPrint('✅ تم حفظ التوكن بنجاح');
    } catch (e) {
      debugPrint('❌ خطأ في حفظ التوكن: $e');
      rethrow;
    }
  }

  // ✅ احصل على التوكن
  Future<String?> getToken() async {
    try {
      final token = await _secureStorage.read(key: _tokenKey);
      debugPrint('✅ تم جلب التوكن: ${token?.substring(0, 10)}...');
      return token;
    } catch (e) {
      debugPrint('❌ خطأ في جلب التوكن: $e');
      return null;
    }
  }

  // ✅ احذف التوكن (عند Logout)
  Future<void> deleteToken() async {
    try {
      await _secureStorage.delete(key: _tokenKey);
      debugPrint('✅ تم حذف التوكن');
    } catch (e) {
      debugPrint('❌ خطأ في حذف التوكن: $e');
    }
  }

  // ✅ احفظ User ID
  Future<void> saveUserId(String userId) async {
    try {
      await _secureStorage.write(
        key: _userIdKey,
        value: userId,
      );
      debugPrint('✅ تم حفظ User ID: $userId');
    } catch (e) {
      debugPrint('❌ خطأ في حفظ User ID: $e');
      rethrow;
    }
  }

  // ✅ احصل على User ID
  Future<String?> getUserId() async {
    try {
      final userId = await _secureStorage.read(key: _userIdKey);
      return userId;
    } catch (e) {
      debugPrint('❌ خطأ في جلب User ID: $e');
      return null;
    }
  }

  // ✅ احفظ بريد المستخدم
  Future<void> saveUserEmail(String email) async {
    try {
      await _secureStorage.write(
        key: _userEmailKey,
        value: email,
      );
      debugPrint('✅ تم حفظ البريد: $email');
    } catch (e) {
      debugPrint('❌ خطأ في حفظ البريد: $e');
    }
  }

  // ✅ احصل على بريد المستخدم
  Future<String?> getUserEmail() async {
    try {
      final email = await _secureStorage.read(key: _userEmailKey);
      return email;
    } catch (e) {
      debugPrint('❌ خطأ في جلب البريد: $e');
      return null;
    }
  }

  // ✅ احفظ كل بيانات المستخدم
  Future<void> saveUserData(String jsonData) async {
    try {
      await _secureStorage.write(
        key: _userDataKey,
        value: jsonData,
      );
      debugPrint('✅ تم حفظ بيانات المستخدم');
    } catch (e) {
      debugPrint('❌ خطأ في حفظ البيانات: $e');
    }
  }

  // ✅ احصل على كل بيانات المستخدم
  Future<String?> getUserData() async {
    try {
      final data = await _secureStorage.read(key: _userDataKey);
      return data;
    } catch (e) {
      debugPrint('❌ خطأ في جلب البيانات: $e');
      return null;
    }
  }

  // ✅ احذف كل البيانات (Logout كامل)
  Future<void> clearAll() async {
    try {
      await _secureStorage.deleteAll();
      debugPrint('✅ تم حذف كل البيانات');
    } catch (e) {
      debugPrint('❌ خطأ في حذف البيانات: $e');
    }
  }

  // ✅ تحقق هل يوجد توكن
  Future<bool> hasToken() async {
    try {
      final token = await _secureStorage.read(key: _tokenKey);
      return token != null && token.isNotEmpty;
    } catch (e) {
      return false;
    }
  }
}
