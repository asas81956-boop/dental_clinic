import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/auth_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _navigateAfterDelay();
  }

  Future<void> _navigateAfterDelay() async {
    // انتظر 2 ثانية (الشعار)
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;

    // استمع لـ authStateProvider
    _listenToAuthState();
  }

  void _listenToAuthState() {
    // استخدم addPostFrameCallback عشان الـ ref يكون جاهز
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authState = ref.read(authStateProvider);

      if (authState.isLoading) {
        // لسه يحمّل، انتظر شوي وكرر
        Future.delayed(const Duration(milliseconds: 300), _listenToAuthState);
        return;
      }

      final user = authState.valueOrNull;

      if (user == null) {
        // مش مسجل دخول
        context.go('/login');
        return;
      }

      // ✅ مسجل دخول - تحقق من الحالة
      if (!user.isAdmin && !user.isApproved) {
        context.go('/pending-approval');
        return;
      }

      if (!user.isAdmin && !user.isActive) {
        context.go('/suspended');
        return;
      }

      // كل شي تمام
      context.go('/');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.local_hospital_rounded,
                color: Colors.white,
                size: 50,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'DentalCare',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'نظام إدارة عيادات الأسنان الذكي',
              style: TextStyle(
                fontSize: 14,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 40),
            const CircularProgressIndicator(
              color: Color(0xFF6366F1),
              strokeWidth: 3,
            ),
          ],
        ),
      ),
    );
  }
}
