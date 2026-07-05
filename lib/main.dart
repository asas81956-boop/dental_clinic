import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/env.dart';
import 'core/theme/app_theme.dart';
import 'router/app_router.dart';
import 'services/notification_service.dart';
import 'providers/theme_provider.dart'; // ✅ إضافة: الوضع الليلي

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ تهيئة Supabase
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
  );

  // شغّل Notifications على Mobile فقط
  if (!kIsWeb) {
    await NotificationService.initialize();
    await NotificationService.scheduleDailyDebtCheck();
  }

  runApp(const ProviderScope(child: DentalClinicApp()));
}

class DentalClinicApp extends ConsumerWidget {
  const DentalClinicApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider); // ✅ إضافة: مراقبة الوضع الليلي

    return MaterialApp.router(
      title: 'DentaCloud',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode, // ✅ إضافة: تبديل الوضع
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(), // ✅ إضافة: ثيم ليلي
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
