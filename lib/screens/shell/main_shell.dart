import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../providers/auth_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.child});
  final Widget child;

  // ═══════════════════════════════════════════════════
  // 🆕 أضفنا /ai للقائمة
  // ═══════════════════════════════════════════════════
  static const _routes = [
    '/',
    '/dashboard',
    '/patients',
    '/appointments',
    '/billing',
    '/ai', // ← جديد!
  ];

  int _index(String location) {
    // لو المسار يبدأ بـ /ai/ (زي /ai/xray-analysis) برضه نحطه عالـ AI
    if (location.startsWith('/ai')) return 5;

    final i =
        _routes.indexWhere((r) => location == r || location.startsWith('$r/'));
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).uri.path;
    final index = _index(location);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        // ═══════════════════════════════════════════════════
        // 🆕 SafeArea + resizeToAvoidBottomInset
        // ═══════════════════════════════════════════════════
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: child,
        ),

        // ═══════════════════════════════════════════════════
        // 🆕 أضفنا AI للـ BottomNav

        drawer: Drawer(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              DrawerHeader(
                decoration: const BoxDecoration(color: Color(0xFF0D9488)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      ref.watch(authStateProvider).valueOrNull?.fullName ??
                          'طبيب',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      ref.watch(authStateProvider).valueOrNull?.clinicName ??
                          '',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('تسجيل الخروج'),
                onTap: () async {
                  Navigator.pop(context);
                  await ref.read(authStateProvider.notifier).logout();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
