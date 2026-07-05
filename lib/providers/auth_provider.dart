import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

final authStateStreamProvider = StreamProvider<AuthState>((ref) {
  return Supabase.instance.client.auth.onAuthStateChange;
});

final authSessionProvider = Provider<Session?>((ref) {
  final authState = ref.watch(authStateStreamProvider);
  return authState.valueOrNull?.session;
});

final authUserProvider = Provider<User?>((ref) {
  final session = ref.watch(authSessionProvider);
  return session?.user;
});

final currentAppUserProvider = FutureProvider<AppUser?>((ref) async {
  final authService = ref.watch(authServiceProvider);
  return authService.currentUser();
});

final authStateProvider =
    StateNotifierProvider<AuthNotifier, AsyncValue<AppUser?>>((ref) {
  return AuthNotifier(ref);
});

class AuthNotifier extends StateNotifier<AsyncValue<AppUser?>> {
  AuthNotifier(this.ref) : super(const AsyncValue.loading()) {
    _init();
    _listenToAuthChanges();
  }

  final Ref ref;
  final AuthService _authService = AuthService();
  StreamSubscription<AuthState>? _authSub;

  void _listenToAuthChanges() {
    _authSub =
        Supabase.instance.client.auth.onAuthStateChange.listen((event) async {
      debugPrint('🔄 AuthState changed: ${event.event}');

      if (event.event == AuthChangeEvent.signedIn) {
        try {
          final authId = event.session?.user.id;

          // ⭐⭐⭐ فحص مهم: إذا المستخدم pending (جديد مسجل)، ما نعمل SELECT على doctors
          // عشان ما يصير infinite recursion
          if (authId != null) {
            final pendingReq = await Supabase.instance.client
                .from('registration_requests')
                .select('id')
                .eq('auth_id', authId)
                .maybeSingle();

            if (pendingReq != null) {
              debugPrint('⛔ مستخدم pending - تسجيل خروج تلقائي');
              await _authService.logout();
              state = const AsyncValue.data(null);
              return;
            }
          }

          final user = await _authService.currentUser();

          if (user != null && !user.isAdmin && !user.isApproved) {
            debugPrint('⛔ مستخدم غير موافق عليه - تسجيل خروج تلقائي');
            await _authService.logout();
            state = const AsyncValue.data(null);
            return;
          }

          if (user != null && !user.isAdmin && !user.isActive) {
            debugPrint('⛔ حساب معلق - تسجيل خروج تلقائي');
            await _authService.logout();
            state = const AsyncValue.data(null);
            return;
          }

          state = AsyncValue.data(user);
        } catch (e, st) {
          state = AsyncValue.error(e, st);
        }
      } else if (event.event == AuthChangeEvent.signedOut) {
        state = const AsyncValue.data(null);
      } else if (event.event == AuthChangeEvent.userUpdated) {
        try {
          final user = await _authService.currentUser();

          if (user != null && !user.isAdmin && !user.isApproved) {
            await _authService.logout();
            state = const AsyncValue.data(null);
            return;
          }
          if (user != null && !user.isAdmin && !user.isActive) {
            await _authService.logout();
            state = const AsyncValue.data(null);
            return;
          }

          state = AsyncValue.data(user);
        } catch (e, st) {
          state = AsyncValue.error(e, st);
        }
      }
    });
  }

  Future<void> _init() async {
    try {
      final session = Supabase.instance.client.auth.currentSession;

      // ⭐ فحص: إذا في session، نتأكد المستخدم مش pending
      if (session != null) {
        final pendingReq = await Supabase.instance.client
            .from('registration_requests')
            .select('id')
            .eq('auth_id', session.user.id)
            .maybeSingle();

        if (pendingReq != null) {
          debugPrint('⛔ مستخدم pending عند بدء التطبيق - تسجيل خروج');
          await _authService.logout();
          state = const AsyncValue.data(null);
          return;
        }
      }

      final user = await _authService.currentUser();

      if (user != null && !user.isAdmin && !user.isApproved) {
        debugPrint('⛔ مستخدم غير موافق عليه عند بدء التطبيق - تسجيل خروج');
        await _authService.logout();
        state = const AsyncValue.data(null);
        return;
      }
      if (user != null && !user.isAdmin && !user.isActive) {
        debugPrint('⛔ حساب معلق عند بدء التطبيق - تسجيل خروج');
        await _authService.logout();
        state = const AsyncValue.data(null);
        return;
      }

      state = AsyncValue.data(user);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> login(String email, String password) async {
    state = const AsyncValue.loading();
    try {
      final user = await _authService.login(email, password);
      state = AsyncValue.data(user);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> logout() async {
    await _authService.logout();
    state = const AsyncValue.data(null);
  }

  Future<void> refresh() => _init();

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
