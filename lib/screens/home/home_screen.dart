// ═══════════════════════════════════════════════════════════
// SETUP REQUIRED FOR THE 3D MODEL CARD:
// 1. Add to pubspec.yaml (under dependencies):
//      model_viewer_plus: ^1.9.3
//    then run: flutter pub get
// 2. Export your model as .glb (recommended) or .gltf and place it at:
//      assets/models/jaw_model.glb
// 3. Register the assets folder in pubspec.yaml:
//      flutter:
//        assets:
//          - assets/models/
// ═══════════════════════════════════════════════════════════
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/notification_badge.dart';
import '../../widgets/notifications_panel.dart';
import '../../widgets/quick_actions_bar.dart';

// ═══════════════════════════════════════════════════════════
// HOME SCREEN - DENTALCARE DASHBOARD v4.1
// ✅ FULLY RESPONSIVE - Mobile / Tablet / Desktop
// ✅ Real revenue per currency with fl_chart style
// ✅ Modern 3D card with gradient effects
// ✅ Modern appointment cards with status colors
// ✅ Smooth animations
// ═══════════════════════════════════════════════════════════

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with TickerProviderStateMixin {
  Map<String, dynamic> _stats = {
    'todayAppointments': 0,
    'todayPatients': 0,
    'todayRevenue': 0.0,
    'medicalFiles': 0,
    'pendingInvoices': 0,
    'followUpAppointments': 0,
    'newPatientsToday': 0,
    'completedAppointments': 0,
    'cancelledAppointments': 0,
    'pendingAppointments': 0,
  };
  List<Map<String, dynamic>> _todayAppointmentsList = [];

  // ── REVENUE BY CURRENCY ────────────────────────────────────
  final Map<String, double> _todayRevenue = {'SYP': 0.0, 'USD': 0.0};
  final Map<String, double> _yesterdayRevenue = {'SYP': 0.0, 'USD': 0.0};
  final Map<String, double> _thisWeekRevenue = {'SYP': 0.0, 'USD': 0.0};
  final Map<String, double> _lastWeekRevenue = {'SYP': 0.0, 'USD': 0.0};
  final Map<String, int> _todayInvoiceCount = {'SYP': 0, 'USD': 0};
  List<Map<String, dynamic>> _weeklyRevenue = [];

  bool _loading = true;
  int _selectedNavIndex = 0;
  // Index of the revenue chart point currently tapped (shows exact tooltip)
  int? _selectedRevenueDayIndex;
  final AuthService _authService = AuthService();

  Map<String, dynamic> _trends = {
    'appointments': {'value': '0%', 'up': true},
    'patients': {'value': '0%', 'up': true},
    'revenue': {'value': '0%', 'up': true},
    'files': {'value': '0%', 'up': true},
  };

  final List<Map<String, String>> _currencies = [
    {'code': 'SYP', 'symbol': 'ل.س', 'label': 'ل.س'},
    {'code': 'USD', 'symbol': '\$', 'label': 'USD'},
  ];
  int _selectedCurrencyIndex = 0;
  String _revenueChangePercent = '0%';
  bool _revenueUp = true;

  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _load();
  }

  void _initAnimations() {
    _fadeController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _slideController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero).animate(
            CurvedAnimation(
                parent: _slideController, curve: Curves.easeOutCubic));
    _fadeController.forward();
    _slideController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════
  // CURRENCY HELPERS
  // ═══════════════════════════════════════════════════════════

  String _normalizeCurrency(dynamic raw) {
    if (raw == null) return 'SYP';
    final s = raw.toString().toUpperCase().trim();
    if (s.isEmpty) return 'SYP';
    if (s.contains('USD') ||
        s.contains('\$') ||
        s.contains('DOLLAR') ||
        s.contains('دولار') ||
        s == 'US' ||
        s == 'US\$' ||
        s == 'DOLAR') {
      return 'USD';
    }
    return 'SYP';
  }

  String get _activeCurrencyCode =>
      _currencies[_selectedCurrencyIndex]['code']!;

  String _formatCurrency(double amount) {
    final symbol = _currencies[_selectedCurrencyIndex]['symbol']!;
    if (symbol == '\$') {
      if (amount >= 1000) return '\$${(amount / 1000).toStringAsFixed(1)}K';
      return '\$${amount.toStringAsFixed(amount >= 100 ? 0 : 2)}';
    }
    return '${_formatNumberWithCommas(amount.round())} $symbol';
  }

  String _formatRawNumber(double amount) {
    final symbol = _currencies[_selectedCurrencyIndex]['symbol']!;
    if (symbol == '\$') {
      if (amount >= 1000) return '\$${(amount / 1000).toStringAsFixed(1)}K';
      return '\$${amount.toStringAsFixed(amount >= 100 ? 0 : 2)}';
    }
    return _formatNumberWithCommas(amount.round());
  }

  /// Full-precision formatter (no "K" abbreviation) — used for the revenue
  /// chart tooltip so the exact real figure is always visible on tap.
  String _formatCurrencyExact(double amount) {
    final symbol = _currencies[_selectedCurrencyIndex]['symbol']!;
    if (symbol == '\$') {
      return '\$${_formatNumberWithCommas(amount.round())}';
    }
    return '${_formatNumberWithCommas(amount.round())} $symbol';
  }

  String _formatNumberWithCommas(int n) {
    final str = n.toString();
    if (str.length <= 3) return str;
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write(',');
      buffer.write(str[i]);
    }
    return buffer.toString();
  }

  Map<String, double> _calculateRevenueByCurrency(List invoices) {
    final result = <String, double>{'SYP': 0.0, 'USD': 0.0};
    for (final inv in invoices) {
      final curr = _normalizeCurrency(inv['currency']);
      final paid = (inv['paid_amount'] ?? 0).toDouble();
      final total = (inv['total_amount'] ?? 0).toDouble();
      final amount = paid > 0 ? paid : total;
      result[curr] = (result[curr] ?? 0.0) + amount;
    }
    return result;
  }

  Map<String, int> _countInvoicesByCurrency(List invoices) {
    final result = <String, int>{'SYP': 0, 'USD': 0};
    for (final inv in invoices) {
      result[_normalizeCurrency(inv['currency'])] =
          (result[_normalizeCurrency(inv['currency'])] ?? 0) + 1;
    }
    return result;
  }

  // ═══════════════════════════════════════════════════════════
  // DATA LOADING
  // ═══════════════════════════════════════════════════════════
  Future<void> _load() async {
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;

    final client = Supabase.instance.client;
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final weekAgo = todayDate.subtract(const Duration(days: 6));
    final yesterday = todayDate.subtract(const Duration(days: 1));
    final twoWeeksAgo = weekAgo.subtract(const Duration(days: 7));
    final thisMonth = DateTime(now.year, now.month, 1);
    final lastMonth = DateTime(now.year, now.month - 1, 1);

    if (mounted) setState(() => _loading = true);

    try {
      final queryId =
          await _authService.doctorQueryId(user.authId, user.doctorId);

      final futures = await Future.wait<dynamic>([
        client
            .from('appointments')
            .select(
                'id, appointment_date, status, notes, patient_id, patients!appointments_patient_id_fkey(id, first_name, last_name, avatar_url, phone)')
            .eq('doctor_id', queryId)
            .gte('appointment_date', todayDate.toIso8601String())
            .lt('appointment_date',
                todayDate.add(const Duration(days: 1)).toIso8601String())
            .order('appointment_date'),
        client
            .from('appointments')
            .select('id')
            .eq('doctor_id', queryId)
            .gte('appointment_date', yesterday.toIso8601String())
            .lt('appointment_date', todayDate.toIso8601String())
            .neq('status', 'cancelled')
            .count(CountOption.exact),
        client
            .from('invoices')
            .select('total_amount, paid_amount, status, created_at, currency')
            .eq('doctor_id', queryId)
            .gte('created_at', todayDate.toIso8601String())
            .lt('created_at',
                todayDate.add(const Duration(days: 1)).toIso8601String()),
        client
            .from('invoices')
            .select('total_amount, paid_amount, status, currency')
            .eq('doctor_id', queryId)
            .gte('created_at', yesterday.toIso8601String())
            .lt('created_at', todayDate.toIso8601String()),
        client
            .from('invoices')
            .select('total_amount, paid_amount, status, created_at, currency')
            .eq('doctor_id', queryId)
            .gte('created_at', weekAgo.toIso8601String()),
        client
            .from('invoices')
            .select('total_amount, paid_amount, status, currency')
            .eq('doctor_id', queryId)
            .gte('created_at', twoWeeksAgo.toIso8601String())
            .lt('created_at', weekAgo.toIso8601String()),
        client
            .from('medical_files')
            .select('id')
            .eq('doctor_id', queryId)
            .count(CountOption.exact),
        client
            .from('medical_files')
            .select('id')
            .eq('doctor_id', queryId)
            .gte('created_at', thisMonth.toIso8601String())
            .count(CountOption.exact),
        client
            .from('medical_files')
            .select('id')
            .eq('doctor_id', queryId)
            .gte('created_at', lastMonth.toIso8601String())
            .lt('created_at', thisMonth.toIso8601String())
            .count(CountOption.exact),
        client
            .from('invoices')
            .select('id')
            .eq('doctor_id', queryId)
            .eq('status', 'pending')
            .count(CountOption.exact),
        client
            .from('appointments')
            .select('id')
            .eq('doctor_id', queryId)
            .gte('appointment_date', todayDate.toIso8601String())
            .lt('appointment_date',
                todayDate.add(const Duration(days: 7)).toIso8601String())
            .neq('status', 'cancelled')
            .count(CountOption.exact),
        client
            .from('patients')
            .select('id')
            .eq('doctor_id', queryId)
            .gte('created_at', todayDate.toIso8601String())
            .count(CountOption.exact),
      ]);

      final allAppts = (futures[0] as List).cast<Map<String, dynamic>>();
      final activeAppts =
          allAppts.where((a) => a['status'] != 'cancelled').toList();
      final todayPatientIds = activeAppts.map((a) => a['patient_id']).toSet();

      final yesterdayAppts = futures[1] as dynamic;
      final todayInvoices = (futures[2] as List).cast<Map<String, dynamic>>();
      final yesterdayInvoices =
          (futures[3] as List).cast<Map<String, dynamic>>();
      final thisWeekInvoices =
          (futures[4] as List).cast<Map<String, dynamic>>();
      final lastWeekInvoices =
          (futures[5] as List).cast<Map<String, dynamic>>();
      final filesCount = (futures[6] as dynamic).count ?? 0;
      final thisMonthFiles = (futures[7] as dynamic).count ?? 0;
      final lastMonthFiles = (futures[8] as dynamic).count ?? 0;
      final pendingInv = (futures[9] as dynamic).count ?? 0;
      final followUp = (futures[10] as dynamic).count ?? 0;
      final newPatients = (futures[11] as dynamic).count ?? 0;

      final todayRev = _calculateRevenueByCurrency(todayInvoices);
      final yesterdayRev = _calculateRevenueByCurrency(yesterdayInvoices);
      final thisWeekRev = _calculateRevenueByCurrency(thisWeekInvoices);
      final lastWeekRev = _calculateRevenueByCurrency(lastWeekInvoices);
      _todayInvoiceCount.clear();
      _todayInvoiceCount.addAll(_countInvoicesByCurrency(todayInvoices));

      // ── Trends ──────────────────────────────────────────────
      final tAppts = activeAppts.length;
      final yAppts = yesterdayAppts.count ?? 0;
      if (yAppts > 0) {
        final pct = ((tAppts - yAppts) / yAppts * 100);
        _trends['appointments'] = {
          'value': '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(0)}%',
          'up': pct >= 0
        };
      } else if (tAppts > 0) {
        _trends['appointments'] = {'value': '+100%', 'up': true};
      }
      _trends['patients'] = _trends['appointments']!;

      final activeCode = _activeCurrencyCode;
      final todayR = todayRev[activeCode] ?? 0.0;
      final yR = yesterdayRev[activeCode] ?? 0.0;
      if (yR > 0) {
        final pct = ((todayR - yR) / yR * 100);
        _trends['revenue'] = {
          'value': '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(0)}%',
          'up': pct >= 0
        };
      } else if (todayR > 0) {
        _trends['revenue'] = {'value': '+100%', 'up': true};
      } else {
        _trends['revenue'] = {'value': '0%', 'up': false};
      }

      if (lastMonthFiles > 0) {
        final pct = ((thisMonthFiles - lastMonthFiles) / lastMonthFiles * 100);
        _trends['files'] = {
          'value': '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(0)}%',
          'up': pct >= 0
        };
      } else if (thisMonthFiles > 0) {
        _trends['files'] = {'value': '+100%', 'up': true};
      }

      final tw = thisWeekRev[activeCode] ?? 0.0;
      final lw = lastWeekRev[activeCode] ?? 0.0;
      if (lw > 0) {
        final pct = ((tw - lw) / lw * 100);
        _revenueUp = pct >= 0;
        _revenueChangePercent =
            '${_revenueUp ? '+' : ''}${pct.toStringAsFixed(1)}%';
      } else if (tw > 0) {
        _revenueUp = true;
        _revenueChangePercent = '+100%';
      } else {
        _revenueUp = false;
        _revenueChangePercent = '0%';
      }

      // ── 7-day per-currency breakdown ─────────────────────────
      List<Map<String, dynamic>> weeklyData = [];
      for (int i = 0; i < 7; i++) {
        final day = weekAgo.add(Duration(days: i));
        final dayInvoices = thisWeekInvoices.where((inv) {
          final invDate = DateTime.parse(inv['created_at']);
          return invDate.year == day.year &&
              invDate.month == day.month &&
              invDate.day == day.day;
        }).toList();
        final dayRev = _calculateRevenueByCurrency(dayInvoices);
        weeklyData.add({
          'day': _getDayNameArabic(day.weekday),
          'SYP': dayRev['SYP'] ?? 0.0,
          'USD': dayRev['USD'] ?? 0.0,
        });
      }

      final completed =
          activeAppts.where((a) => a['status'] == 'completed').length;
      final cancelled =
          allAppts.where((a) => a['status'] == 'cancelled').length;
      final pending = activeAppts.where((a) => a['status'] == 'pending').length;

      if (mounted) {
        setState(() {
          _todayRevenue
            ..clear()
            ..addAll(todayRev);
          _yesterdayRevenue
            ..clear()
            ..addAll(yesterdayRev);
          _thisWeekRevenue
            ..clear()
            ..addAll(thisWeekRev);
          _lastWeekRevenue
            ..clear()
            ..addAll(lastWeekRev);
          _weeklyRevenue = weeklyData;
          _stats = {
            'todayAppointments': activeAppts.length,
            'todayPatients': todayPatientIds.length,
            'todayRevenue': todayR,
            'medicalFiles': filesCount,
            'pendingInvoices': pendingInv,
            'followUpAppointments': followUp,
            'newPatientsToday': newPatients,
            'completedAppointments': completed,
            'cancelledAppointments': cancelled,
            'pendingAppointments': pending,
          };
          _todayAppointmentsList = activeAppts;
          _loading = false;
        });
        _fadeController.reset();
        _slideController.reset();
        _fadeController.forward();
        _slideController.forward();
      }
    } catch (e, stackTrace) {
      debugPrint('Error loading dashboard: $e');
      debugPrint('Stack trace: $stackTrace');
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('فشل تحميل البيانات. يرجى المحاولة مرة أخرى.'),
            backgroundColor: Colors.red.shade600,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  String _getDayNameArabic(int weekday) {
    const days = {
      1: 'الإثنين',
      2: 'الثلاثاء',
      3: 'الأربعاء',
      4: 'الخميس',
      5: 'الجمعة',
      6: 'السبت',
      7: 'الأحد'
    };
    return days[weekday] ?? '';
  }

  void _showNotificationsPanel(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.2),
      barrierDismissible: true,
      builder: (context) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(color: Colors.transparent),
            ),
          ),
          Positioned(
            top: 80,
            left: 24,
            child: Material(
              color: Colors.transparent,
              child: NotificationsPanel(),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).valueOrNull;
    final name = user?.fullName.split(' ').first ?? 'دكتور';
    final now = DateTime.now();
    final dateStr = DateFormat('EEEE، d MMMM yyyy', 'ar').format(now);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // ═══════════════════════════════════════════════════════════
    // RESPONSIVE: Detect screen size
    // ═══════════════════════════════════════════════════════════
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
      // ═══════════════════════════════════════════════════════════
      // RESPONSIVE: Drawer for mobile only
      // ═══════════════════════════════════════════════════════════
      drawer: isMobile
          ? Drawer(
              width: 260,
              backgroundColor: Colors.transparent,
              elevation: 0,
              child: _buildSidebar(user, name, isDark),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        color: const Color(0xFF6C5DD3),
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        child: Row(
          textDirection: ui.TextDirection.ltr,
          children: [
            // ═══════════════════════════════════════════════════════════
            // RESPONSIVE: Sidebar only on tablet/desktop
            // ═══════════════════════════════════════════════════════════
            if (!isMobile) _buildSidebar(user, name, isDark),
            Expanded(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return _buildDashboardContent(
                          constraints, dateStr, isDark, isMobile);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // RESPONSIVE LAYOUT - FIXED: No more fixed heights!
  // ═══════════════════════════════════════════════════════════
  Widget _buildDashboardContent(
      BoxConstraints constraints, String dateStr, bool isDark, bool isMobile) {
    final availableWidth = constraints.maxWidth;
    final isCompact = availableWidth < 600;
    final isMedium = availableWidth >= 600 && availableWidth < 1100;
    final isWide = availableWidth >= 1100;

    // ═══════════════════════════════════════════════════════════
    // RESPONSIVE: Dynamic padding based on screen size
    // ═══════════════════════════════════════════════════════════
    final horizontalPadding = isMobile ? 16.0 : 24.0;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        // ═══════════════════════════════════════════════════════════
        // RESPONSIVE: Mobile AppBar with drawer button
        // ═══════════════════════════════════════════════════════════
        if (isMobile) _buildMobileAppBar(dateStr, isDark),
        // Top Bar for tablet/desktop
        if (!isMobile) _buildTopBar(dateStr, isDark),
        const SizedBox(height: 16),
        // KPI Row
        Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: _buildKpiRow(isDark),
        ),
        const SizedBox(height: 16),
        // Quick Actions
        Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          // ═══════════════════════════════════════════════════════════
          // RESPONSIVE: ConstrainedBox instead of fixed height
          // ═══════════════════════════════════════════════════════════
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 90),
            child: QuickActionsBar(isDark: isDark),
          ),
        ),
        const SizedBox(height: 16),
        // Main Content - Responsive Grid
        Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: _buildMainContentGrid(isCompact, isMedium, isWide, isDark),
        ),
        const SizedBox(height: 16),
        // Bottom Tasks
        Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: _buildBottomTasksCompact(isDark),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════
  // RESPONSIVE: Mobile AppBar with drawer button
  // ═══════════════════════════════════════════════════════════
  Widget _buildMobileAppBar(String dateStr, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        textDirection: ui.TextDirection.rtl,
        children: [
          // AI Button (compact)
          InkWell(
            onTap: () => context.go('/ai'),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6C5DD3), Color(0xFF8B5CF6)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.auto_awesome_rounded,
                  color: Colors.white, size: 18),
            ),
          ),
          const SizedBox(width: 8),
          // Title & Date
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'DentalCare',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                  ),
                ),
                Text(
                  dateStr,
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Drawer button
          Builder(
            builder: (context) => IconButton(
              icon: Icon(
                Icons.menu_rounded,
                color: isDark ? Colors.white : Colors.grey.shade900,
              ),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // MAIN CONTENT GRID - Responsive & No Overflow
  // ═══════════════════════════════════════════════════════════
  Widget _buildMainContentGrid(
      bool isCompact, bool isMedium, bool isWide, bool isDark) {
    // ═══════════════════════════════════════════════════════════
    // RESPONSIVE: Mobile — Column with AspectRatio instead of fixed heights
    // ═══════════════════════════════════════════════════════════
    if (isCompact) {
      return Column(
        children: [
          SizedBox(
            height: 420,
            child: _buildAppointmentsCard(isDark),
          ),
          const SizedBox(height: 16),
          // ═══════════════════════════════════════════════════════════
          // RESPONSIVE: AspectRatio instead of fixed height
          // ═══════════════════════════════════════════════════════════
          AspectRatio(
            aspectRatio: 16 / 12,
            child: _buildRevenueChartCard(isDark),
          ),
          const SizedBox(height: 16),
          AspectRatio(
            aspectRatio: 1,
            child: _buildJawImageCard(isDark),
          ),
        ],
      );
    }

    // For medium screens: appointments + chart on top, 3D model below
    if (isMedium) {
      return Column(
        children: [
          SizedBox(
            height: 420,
            child: Row(
              textDirection: ui.TextDirection.rtl,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 4, child: _buildAppointmentsCard(isDark)),
                const SizedBox(width: 16),
                Expanded(flex: 5, child: _buildRevenueChartCard(isDark)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AspectRatio(
            aspectRatio: 16 / 7,
            child: _buildJawImageCard(isDark),
          ),
        ],
      );
    }

    // For wide screens: all in one row
    return SizedBox(
      height: 480,
      child: Row(
        textDirection: ui.TextDirection.rtl,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: _buildAppointmentsCard(isDark)),
          const SizedBox(width: 16),
          Expanded(flex: 4, child: _buildRevenueChartCard(isDark)),
          const SizedBox(width: 16),
          Expanded(flex: 3, child: _buildJawImageCard(isDark)),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // SIDEBAR - FIXED: Scrollable to prevent overflow
  // ═══════════════════════════════════════════════════════════
  Widget _buildSidebar(dynamic user, String name, bool isDark) {
    final navItems = [
      _NavItem(Icons.home_rounded, 'اليوم', '/'),
      _NavItem(Icons.calendar_today_rounded, 'المواعيد', '/appointments'),
      _NavItem(Icons.people_alt_rounded, 'المرضى', '/patients'),
      _NavItem(Icons.event_note_rounded, 'سجل المواعيد', '/appointments-log'),
      _NavItem(Icons.folder_outlined, 'الملفات الطبية', '/medical-files'),
      _NavItem(Icons.bar_chart_rounded, 'التقارير', '/reports'),
      _NavItem(Icons.settings_rounded, 'الإعدادات', '/settings'),
      _NavItem(Icons.account_balance_wallet_rounded, 'المالية', '/billing'),
      if (user?.role == 'admin' || user?.email == 'asas81956@gmail.com')
        _NavItem(Icons.admin_panel_settings_rounded, 'إدارة المستخدمين',
            '/admin-control'),
    ];

    final bgColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.grey.shade300 : Colors.grey.shade600;
    final borderColor = isDark ? const Color(0xFF334155) : Colors.grey.shade200;

    return Container(
      width: 260,
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(right: BorderSide(color: borderColor, width: 1)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 20,
              offset: const Offset(0, 0))
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFF6C5DD3), Color(0xFF8B5CF6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                          color: const Color(0xFF6C5DD3).withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 4))
                    ],
                  ),
                  child: const Icon(Icons.local_hospital_rounded,
                      color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('DentalCare',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color:
                                isDark ? Colors.white : const Color(0xFF1A1A2E),
                            letterSpacing: -0.5)),
                    Text('Clinic Management',
                        style: TextStyle(
                            fontSize: 11,
                            color: textColor,
                            fontWeight: FontWeight.w500)),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, indent: 24, endIndent: 24, color: borderColor),
          const SizedBox(height: 16),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: navItems.asMap().entries.map((entry) {
                  final index = entry.key;
                  final item = entry.value;
                  final isSelected = _selectedNavIndex == index;
                  return Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        onTap: () {
                          setState(() => _selectedNavIndex = index);
                          context.go(item.route);
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 13),
                          decoration: BoxDecoration(
                            gradient: isSelected
                                ? const LinearGradient(
                                    colors: [
                                        Color(0xFF6C5DD3),
                                        Color(0xFF8B5CF6)
                                      ],
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight)
                                : null,
                            color: isSelected ? null : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(item.icon,
                                  color: isSelected ? Colors.white : textColor,
                                  size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(item.title,
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: isSelected
                                            ? Colors.white
                                            : textColor),
                                    overflow: TextOverflow.ellipsis),
                              ),
                              if (isSelected)
                                Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Divider(height: 1, indent: 24, endIndent: 24, color: borderColor),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor:
                      const Color(0xFF6C5DD3).withValues(alpha: 0.1),
                  child: Text(name.isNotEmpty ? name[0] : 'د',
                      style: const TextStyle(
                          color: Color(0xFF6C5DD3),
                          fontWeight: FontWeight.bold,
                          fontSize: 14)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('د. $name',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color:
                                  isDark ? Colors.white : Colors.grey.shade900),
                          overflow: TextOverflow.ellipsis),
                      Text(user?.role == 'admin' ? 'مدير النظام' : 'طبيب',
                          style: TextStyle(fontSize: 11, color: textColor)),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.logout_rounded,
                      color: Colors.red.shade300, size: 20),
                  tooltip: 'تسجيل الخروج',
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        title: const Text('تسجيل الخروج',
                            textDirection: ui.TextDirection.rtl,
                            style: TextStyle(fontWeight: FontWeight.w700)),
                        content: const Text('هل أنت متأكد من تسجيل الخروج؟',
                            textDirection: ui.TextDirection.rtl),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: Text('إلغاء',
                                  style:
                                      TextStyle(color: Colors.grey.shade600))),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red.shade500,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                                elevation: 0),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('خروج'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true && mounted) {
                      await Supabase.instance.client.auth.signOut();
                      if (mounted) context.go('/login');
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // TOP BAR - FIXED: Flexible layout to prevent overflow
  // ═══════════════════════════════════════════════════════════
  Widget _buildTopBar(String dateStr, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 600;

          return Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.end,
            children: [
              // Date badge
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: isDark
                          ? const Color(0xFF334155)
                          : Colors.grey.shade200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.calendar_today_rounded,
                        color: const Color(0xFF6C5DD3), size: 16),
                    const SizedBox(width: 8),
                    Text(dateStr,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.grey.shade300
                                : Colors.grey.shade700)),
                  ],
                ),
              ),

              // ═══════════════════════════════════════════════════════════
              // RESPONSIVE: Search bar — full width on mobile
              // ═══════════════════════════════════════════════════════════
              if (!isCompact)
                Container(
                  width: math.min(400, constraints.maxWidth * 0.3),
                  height: 44,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: isDark
                            ? const Color(0xFF334155)
                            : Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      Icon(Icons.search, color: Colors.grey.shade400, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          textAlign: TextAlign.right,
                          textDirection: ui.TextDirection.rtl,
                          style: TextStyle(
                              color:
                                  isDark ? Colors.white : Colors.grey.shade900,
                              fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'بحث...',
                            hintStyle: TextStyle(
                                color: isDark
                                    ? Colors.grey.shade600
                                    : Colors.grey.shade400,
                                fontSize: 13),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                // ═══════════════════════════════════════════════════════════
                // RESPONSIVE: Full-width search on mobile
                // ═══════════════════════════════════════════════════════════
                Container(
                  width: double.infinity,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: isDark
                            ? const Color(0xFF334155)
                            : Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      Icon(Icons.search, color: Colors.grey.shade400, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          textAlign: TextAlign.right,
                          textDirection: ui.TextDirection.rtl,
                          style: TextStyle(
                              color:
                                  isDark ? Colors.white : Colors.grey.shade900,
                              fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'بحث...',
                            hintStyle: TextStyle(
                                color: isDark
                                    ? Colors.grey.shade600
                                    : Colors.grey.shade400,
                                fontSize: 13),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // Notification badge
              NotificationBadge(
                onTap: () => _showNotificationsPanel(context),
              ),

              // Theme toggle
              IconButton(
                icon: Icon(
                    isDark ? Icons.dark_mode_rounded : Icons.wb_sunny_outlined,
                    color: isDark ? Colors.amber : Colors.grey.shade500,
                    size: 22),
                tooltip: isDark ? 'الوضع النهاري' : 'الوضع الليلي',
                onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
              ),

              // AI Button
              InkWell(
                onTap: () => context.go('/ai'),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFF6C5DD3), Color(0xFF8B5CF6)]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome_rounded,
                          color: Colors.white, size: 16),
                      const SizedBox(width: 6),
                      Text('AI',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // KPI ROW - FIXED: Wrap instead of Row to prevent overflow
  // ═══════════════════════════════════════════════════════════
  Widget _buildKpiRow(bool isDark) {
    if (_loading) {
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (int i = 0; i < 4; i++)
            SizedBox(width: 200, height: 100, child: _buildShimmerCard(isDark)),
        ],
      );
    }

    final activeCode = _activeCurrencyCode;
    final todayR = _todayRevenue[activeCode] ?? 0.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        // ═══════════════════════════════════════════════════════════
        // RESPONSIVE: 2 cards per row on mobile, 4 on desktop
        // ═══════════════════════════════════════════════════════════
        final cardWidth = constraints.maxWidth > 900
            ? (constraints.maxWidth - 36) / 4
            : (constraints.maxWidth - 12) / 2;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: cardWidth,
              child: _buildKpiCard(
                  'المواعيد',
                  '${_stats['todayAppointments']}',
                  Icons.calendar_month_rounded,
                  const Color(0xFF6C5DD3),
                  _trends['appointments']['value'],
                  _trends['appointments']['up'],
                  0,
                  isDark),
            ),
            SizedBox(
              width: cardWidth,
              child: _buildKpiCard(
                  'المرضى',
                  '${_stats['todayPatients']}',
                  Icons.person_outline_rounded,
                  const Color(0xFF10B981),
                  _trends['patients']['value'],
                  _trends['patients']['up'],
                  1,
                  isDark),
            ),
            SizedBox(
              width: cardWidth,
              child: _buildKpiCard(
                  'الإيرادات',
                  _formatRawNumber(todayR),
                  Icons.attach_money_rounded,
                  const Color(0xFFF59E0B),
                  _trends['revenue']['value'],
                  _trends['revenue']['up'],
                  2,
                  isDark),
            ),
            SizedBox(
              width: cardWidth,
              child: _buildKpiCard(
                  'الملفات',
                  '${_stats['medicalFiles']}',
                  Icons.description_outlined,
                  const Color(0xFF3B82F6),
                  _trends['files']['value'],
                  _trends['files']['up'],
                  3,
                  isDark),
            ),
          ],
        );
      },
    );
  }

  Widget _buildKpiCard(String label, String value, IconData icon, Color color,
      String trend, bool isUp, int index, bool isDark) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 400 + (index * 100)),
      curve: Curves.easeOutCubic,
      builder: (context, animation, child) {
        return Opacity(
          opacity: animation,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - animation)),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: isDark
                        ? const Color(0xFF334155)
                        : Colors.grey.shade100),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2))
                ],
              ),
              child: Row(
                textDirection: ui.TextDirection.rtl,
                children: [
                  Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12)),
                      child: Icon(icon, color: color, size: 20)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(value,
                            style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? Colors.white
                                    : Colors.grey.shade900,
                                letterSpacing: -0.5)),
                        const SizedBox(height: 2),
                        Text(label,
                            style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? Colors.grey.shade500
                                    : Colors.grey.shade500,
                                fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                        color: isUp ? Colors.green.shade50 : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                            isUp
                                ? Icons.arrow_upward_rounded
                                : Icons.arrow_downward_rounded,
                            color: isUp
                                ? Colors.green.shade600
                                : Colors.red.shade600,
                            size: 10),
                        const SizedBox(width: 2),
                        Text(trend,
                            style: TextStyle(
                                color: isUp
                                    ? Colors.green.shade600
                                    : Colors.red.shade600,
                                fontSize: 10,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildShimmerCard(bool isDark) {
    return Container(
      decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(16)),
      child: Center(
          child: CircularProgressIndicator(
              strokeWidth: 2, color: Colors.grey.shade300)),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // APPOINTMENTS CARD - FIXED: Modern design with status colors
  // ═══════════════════════════════════════════════════════════
  Widget _buildAppointmentsCard(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isDark ? const Color(0xFF334155) : Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 16,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              textDirection: ui.TextDirection.rtl,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6C5DD3).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.calendar_today_rounded,
                      color: Color(0xFF6C5DD3), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('مواعيد اليوم',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : Colors.grey.shade900)),
                      Text('${_todayAppointmentsList.length} موعد مجدول',
                          style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? Colors.grey.shade500
                                  : Colors.grey.shade500)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // عرض المواعيد button - more prominent
                FilledButton.icon(
                  onPressed: () {
                    setState(() => _selectedNavIndex = 1);
                    context.go('/appointments');
                  },
                  icon: const Icon(Icons.arrow_forward_rounded, size: 14),
                  label: const Text('عرض الكل', style: TextStyle(fontSize: 11)),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF6C5DD3),
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
          Divider(
              height: 1,
              color: isDark ? const Color(0xFF334155) : Colors.grey.shade100),
          // List
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : _todayAppointmentsList.isEmpty
                    ? _buildEmptyAppointments(isDark)
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _todayAppointmentsList.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) =>
                            _buildModernAppointmentRow(
                                _todayAppointmentsList[index], index, isDark),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyAppointments(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF6C5DD3)
                      .withValues(alpha: isDark ? 0.14 : 0.08),
                  const Color(0xFF6C5DD3)
                      .withValues(alpha: isDark ? 0.05 : 0.03),
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.event_available_rounded,
                color: Color(0xFF6C5DD3), size: 36),
          ),
          const SizedBox(height: 12),
          Text('لا يوجد مواعيد اليوم',
              style: TextStyle(
                  color: isDark ? Colors.grey.shade500 : Colors.grey.shade500,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('يمكنك إضافة موعد جديد من صفحة المواعيد',
              style: TextStyle(
                  color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
                  fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildModernAppointmentRow(
      Map<String, dynamic> appt, int index, bool isDark) {
    final patientData = appt['patients'] as Map<String, dynamic>?;
    final fname = patientData?['first_name'] ?? '';
    final lname = patientData?['last_name'] ?? '';
    final patientName =
        '$fname $lname'.trim().isNotEmpty ? '$fname $lname' : 'مريض غير معروف';
    final rawDate = appt['appointment_date'] as String? ?? '';
    String timeStr = 'غير محدد';
    if (rawDate.contains('T'))
      timeStr = rawDate.split('T').last.substring(0, 5);
    final status = appt['status']?.toString() ?? 'pending';

    // Status configuration
    final statusConfig = {
          'completed': {
            'color': const Color(0xFF10B981),
            'bgColor': const Color(0xFF10B981).withValues(alpha: 0.08),
            'icon': Icons.check_circle_rounded,
            'label': 'مكتمل',
          },
          'cancelled': {
            'color': const Color(0xFFEF4444),
            'bgColor': const Color(0xFFEF4444).withValues(alpha: 0.08),
            'icon': Icons.cancel_rounded,
            'label': 'ملغى',
          },
          'pending': {
            'color': const Color(0xFFF59E0B),
            'bgColor': const Color(0xFFF59E0B).withValues(alpha: 0.08),
            'icon': Icons.schedule_rounded,
            'label': 'معلق',
          },
        }[status] ??
        {
          'color': const Color(0xFF6B7280),
          'bgColor': const Color(0xFF6B7280).withValues(alpha: 0.08),
          'icon': Icons.help_outline,
          'label': 'غير معروف',
        };

    final colors = [
      const Color(0xFF6C5DD3),
      const Color(0xFF10B981),
      const Color(0xFFF59E0B),
      const Color(0xFF3B82F6),
      const Color(0xFFEC4899),
      const Color(0xFF06B6D4)
    ];
    final avatarColor = colors[index % colors.length];

    final statusColor = statusConfig['color'] as Color;

    return InkWell(
      onTap: () {
        if (patientData != null)
          context.go('/patients/details', extra: patientData);
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF25324A) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : Colors.grey.shade100,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.12 : 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          textDirection: ui.TextDirection.rtl,
          children: [
            // Left accent bar reflecting status color
            Container(
              width: 4,
              height: 58,
              decoration: BoxDecoration(
                color: statusColor,
                borderRadius:
                    const BorderRadius.horizontal(right: Radius.circular(16)),
              ),
            ),
            Expanded(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  textDirection: ui.TextDirection.rtl,
                  children: [
                    // Avatar
                    Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                avatarColor.withValues(alpha: 0.85),
                                avatarColor,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: avatarColor.withValues(alpha: 0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ]),
                        child: Center(
                            child: Text(
                                patientName.isNotEmpty ? patientName[0] : 'م',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold)))),
                    const SizedBox(width: 12),
                    // Info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(patientName,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? Colors.white
                                      : Colors.grey.shade900)),
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(statusConfig['icon'] as IconData,
                                    size: 11, color: statusColor),
                                const SizedBox(width: 4),
                                Text(statusConfig['label'] as String,
                                    style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: statusColor)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Time badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isDark
                              ? [
                                  const Color(0xFF334155),
                                  const Color(0xFF2A374D),
                                ]
                              : [
                                  const Color(0xFF6C5DD3)
                                      .withValues(alpha: 0.08),
                                  const Color(0xFF6C5DD3)
                                      .withValues(alpha: 0.04),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(timeStr,
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.grey.shade200
                                  : const Color(0xFF6C5DD3))),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // REVENUE CHART CARD - FIXED: Better CustomPainter with tooltips
  // ═══════════════════════════════════════════════════════════
  Widget _buildRevenueChartCard(bool isDark) {
    final activeCode = _activeCurrencyCode;
    final weeklyTotal = (_thisWeekRevenue[activeCode] ?? 0.0);
    final invoiceCount = _todayInvoiceCount[activeCode] ?? 0;
    final otherCode = activeCode == 'SYP' ? 'USD' : 'SYP';
    final otherTotal = _thisWeekRevenue[otherCode] ?? 0.0;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isDark ? const Color(0xFF334155) : Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 16,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              textDirection: ui.TextDirection.rtl,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('الإيرادات (آخر 7 أيام)',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : Colors.grey.shade900)),
                      const SizedBox(height: 4),
                      Text(
                        otherTotal > 0
                            ? '${invoiceCount > 0 ? "$invoiceCount فاتورة اليوم • " : ""}$otherCode: ${_formatCurrency(_thisWeekRevenue[otherCode] ?? 0)}'
                            : 'عن الأسبوع الماضي${invoiceCount > 0 ? " • $invoiceCount فاتورة اليوم" : ""}',
                        style: TextStyle(
                            fontSize: 11,
                            color: isDark
                                ? Colors.grey.shade600
                                : Colors.grey.shade400),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Currency toggle
                ..._currencies.asMap().entries.map((entry) {
                  final i = entry.key;
                  final c = entry.value;
                  final code = c['code']!;
                  final label = c['label']!;
                  final count = _todayInvoiceCount[code] ?? 0;
                  final isSelected = _selectedCurrencyIndex == i;
                  final hasValue = (_thisWeekRevenue[code] ?? 0) > 0;
                  return Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Tooltip(
                      message: hasValue
                          ? '${_formatCurrency(_thisWeekRevenue[code] ?? 0)} هذا الأسبوع'
                          : 'لا توجد فواتير $label',
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedCurrencyIndex = i;
                            final tw = _thisWeekRevenue[code] ?? 0.0;
                            final lw = _lastWeekRevenue[code] ?? 0.0;
                            if (lw > 0) {
                              final pct = ((tw - lw) / lw * 100);
                              _revenueUp = pct >= 0;
                              _revenueChangePercent =
                                  '${_revenueUp ? '+' : ''}${pct.toStringAsFixed(1)}%';
                            } else if (tw > 0) {
                              _revenueUp = true;
                              _revenueChangePercent = '+100%';
                            } else {
                              _revenueUp = false;
                              _revenueChangePercent = '0%';
                            }
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFF6C5DD3)
                                    .withValues(alpha: 0.12)
                                : Colors.transparent,
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFF6C5DD3)
                                  : (isDark
                                      ? const Color(0xFF334155)
                                      : Colors.grey.shade300),
                              width: isSelected ? 1.5 : 1,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(label,
                                  style: TextStyle(
                                      color: isSelected
                                          ? const Color(0xFF6C5DD3)
                                          : (isDark
                                              ? Colors.grey.shade400
                                              : Colors.grey.shade600),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800)),
                              if (count > 0) ...[
                                const SizedBox(width: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                      color: const Color(0xFF6C5DD3)
                                          .withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6)),
                                  child: Text('$count',
                                      style: const TextStyle(
                                          color: Color(0xFF6C5DD3),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),

          // Total + change
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              textDirection: ui.TextDirection.rtl,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(_formatCurrency(weeklyTotal),
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                        letterSpacing: -1)),
                const SizedBox(width: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: _revenueUp
                          ? Colors.green.shade50
                          : Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                          _revenueUp
                              ? Icons.trending_up_rounded
                              : Icons.trending_down_rounded,
                          color: _revenueUp
                              ? Colors.green.shade600
                              : Colors.red.shade600,
                          size: 12),
                      const SizedBox(width: 4),
                      Text(_revenueChangePercent,
                          style: TextStyle(
                              color: _revenueUp
                                  ? Colors.green.shade600
                                  : Colors.red.shade600,
                              fontSize: 11,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Chart
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 12, right: 8, bottom: 8),
              child: _buildModernLineChart(isDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernLineChart(bool isDark) {
    if (_weeklyRevenue.isEmpty || _loading) {
      return Center(
          child: Text('لا توجد بيانات',
              style: TextStyle(
                  color:
                      isDark ? Colors.grey.shade500 : Colors.grey.shade400)));
    }
    final code = _activeCurrencyCode;
    final dayValues =
        _weeklyRevenue.map((e) => (e[code] as num).toDouble()).toList();
    if (dayValues.every((v) => v == 0)) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.bar_chart_rounded,
                color: Colors.grey.shade300, size: 36),
            const SizedBox(height: 6),
            Text('لا توجد إيرادات $code هذا الأسبوع',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade500,
                    fontSize: 12)),
          ],
        ),
      );
    }
    final maxRevenue = dayValues.reduce((a, b) => a > b ? a : b);
    final chartData = _weeklyRevenue
        .map((e) => {'day': e['day'], 'revenue': (e[code] as num).toDouble()})
        .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        void handleTap(Offset localPosition) {
          const leftPad = 56.0, rightPad = 12.0;
          final chartWidth = constraints.maxWidth - leftPad - rightPad;
          if (chartWidth <= 0 || chartData.length < 2) return;
          final relX =
              ((localPosition.dx - leftPad) / chartWidth).clamp(0.0, 1.0);
          final idx = (relX * (chartData.length - 1))
              .round()
              .clamp(0, chartData.length - 1);
          setState(() {
            _selectedRevenueDayIndex =
                _selectedRevenueDayIndex == idx ? null : idx;
          });
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => handleTap(details.localPosition),
          child: CustomPaint(
            size: Size(constraints.maxWidth, constraints.maxHeight),
            painter: ModernLineChartPainter(
              data: chartData,
              maxValue: maxRevenue > 0 ? maxRevenue : 1,
              lineColor: const Color(0xFF6C5DD3),
              fillColor: const Color(0xFF6C5DD3).withValues(alpha: 0.08),
              isDark: isDark,
              formatNumber: _formatRawNumber,
              formatExact: _formatCurrencyExact,
              selectedIndex: _selectedRevenueDayIndex,
            ),
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════
  // 3D JAW IMAGE CARD - FIXED: Modern gradient design
  // ═══════════════════════════════════════════════════════════
  // Path to the real glTF/GLB model asset. Drop your exported jaw/tooth
  // model file here and register it under `flutter > assets` in
  // pubspec.yaml (see note above the class for the exact steps).
  static const String _jawModelAsset = 'assets/models/jaw_model.glb';

  Widget _buildJawImageCard(bool isDark) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? const Color(0xFF334155).withValues(alpha: 0.6)
              : Colors.grey.shade100,
        ),
        boxShadow: [
          BoxShadow(
            color:
                const Color(0xFF6C5DD3).withValues(alpha: isDark ? 0.10 : 0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
              : [Colors.white, const Color(0xFFF3F1FC)],
        ),
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 14, 10),
                child: Row(
                  textDirection: ui.TextDirection.rtl,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF6C5DD3), Color(0xFF8B7FF0)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFF6C5DD3).withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.view_in_ar_rounded,
                          color: Colors.white, size: 16),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('الفك والأسنان',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: isDark
                                      ? Colors.white
                                      : Colors.grey.shade900)),
                          Text('نموذج تفاعلي ثلاثي الأبعاد',
                              style: TextStyle(
                                  fontSize: 10.5,
                                  color: isDark
                                      ? Colors.grey.shade500
                                      : Colors.grey.shade500)),
                        ],
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: (isDark ? Colors.white : const Color(0xFF6C5DD3))
                            .withValues(alpha: isDark ? 0.06 : 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _openFullscreen3DViewer(isDark),
                        icon: Icon(Icons.open_in_full_rounded,
                            size: 15,
                            color: isDark
                                ? Colors.grey.shade300
                                : const Color(0xFF6C5DD3)),
                        tooltip: 'ملء الشاشة',
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : const Color(0xFF6C5DD3).withValues(alpha: 0.08),
                        ),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _Jaw3DViewer(
                            src: _jawModelAsset,
                            isDark: isDark,
                            autoRotate: true,
                            cameraControls: true,
                          ),
                          // Subtle radial glow behind the model for depth
                          IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: Alignment.center,
                                  radius: 0.9,
                                  colors: [
                                    Colors.transparent,
                                    (isDark
                                            ? const Color(0xFF0F172A)
                                            : const Color(0xFFF3F1FC))
                                        .withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // Drag-to-rotate hint chip
                          Positioned(
                            bottom: 10,
                            right: 10,
                            child: IgnorePointer(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: (isDark ? Colors.black : Colors.white)
                                      .withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white
                                        .withValues(alpha: isDark ? 0.08 : 0.6),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.threesixty_rounded,
                                        size: 12,
                                        color: isDark
                                            ? Colors.grey.shade300
                                            : Colors.grey.shade700),
                                    const SizedBox(width: 4),
                                    Text('اسحب للتدوير',
                                        style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: isDark
                                                ? Colors.grey.shade300
                                                : Colors.grey.shade700)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openFullscreen3DViewer(bool isDark) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: SizedBox(
                width: double.infinity,
                height: 520,
                child: _Jaw3DViewer(
                  src: _jawModelAsset,
                  isDark: isDark,
                  autoRotate: false,
                  cameraControls: true,
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
              child: IconButton(
                onPressed: () => Navigator.pop(ctx),
                style: IconButton.styleFrom(
                    backgroundColor: Colors.black54,
                    foregroundColor: Colors.white),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // BOTTOM TASKS
  // ═══════════════════════════════════════════════════════════
  Widget _buildBottomTasksCompact(bool isDark) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 600;
        if (isCompact) {
          return Column(
            children: [
              _buildTaskCard(
                  Icons.payments_rounded,
                  'فواتير مستحقة',
                  '${_stats['pendingInvoices'] ?? 0} فاتورة',
                  const Color(0xFF6C5DD3),
                  const Color(0xFFEEF2FF),
                  () => context.go('/billing'),
                  isDark),
              // ═══════════════════════════════════════════════════════════
              // RESPONSIVE: Increased spacing on mobile
              // ═══════════════════════════════════════════════════════════
              const SizedBox(height: 12),
              _buildTaskCard(
                  Icons.calendar_today_rounded,
                  'متابعة قريبة',
                  '${_stats['followUpAppointments'] ?? 0} موعد',
                  const Color(0xFF10B981),
                  const Color(0xFFECFDF5),
                  () => context.go('/appointments'),
                  isDark),
              const SizedBox(height: 12),
              _buildTaskCard(
                  Icons.people_alt_rounded,
                  'مرضى جدد',
                  '${_stats['newPatientsToday'] ?? 0} اليوم',
                  const Color(0xFF3B82F6),
                  const Color(0xFFEFF6FF),
                  () => context.go('/patients'),
                  isDark),
            ],
          );
        }
        return Row(
          textDirection: ui.TextDirection.rtl,
          children: [
            Expanded(
              child: _buildTaskCard(
                  Icons.payments_rounded,
                  'فواتير مستحقة',
                  '${_stats['pendingInvoices'] ?? 0} فاتورة',
                  const Color(0xFF6C5DD3),
                  const Color(0xFFEEF2FF),
                  () => context.go('/billing'),
                  isDark),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTaskCard(
                  Icons.calendar_today_rounded,
                  'متابعة قريبة',
                  '${_stats['followUpAppointments'] ?? 0} موعد',
                  const Color(0xFF10B981),
                  const Color(0xFFECFDF5),
                  () => context.go('/appointments'),
                  isDark),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTaskCard(
                  Icons.people_alt_rounded,
                  'مرضى جدد',
                  '${_stats['newPatientsToday'] ?? 0} اليوم',
                  const Color(0xFF3B82F6),
                  const Color(0xFFEFF6FF),
                  () => context.go('/patients'),
                  isDark),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTaskCard(IconData icon, String title, String subtitle,
      Color iconColor, Color bgColor, VoidCallback onTap, bool isDark) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: isDark ? const Color(0xFF334155) : Colors.grey.shade100),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2))
          ],
        ),
        child: Row(
          textDirection: ui.TextDirection.rtl,
          children: [
            Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: bgColor, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: iconColor, size: 20)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.grey.shade900)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? Colors.grey.shade500
                              : Colors.grey.shade500)),
                ],
              ),
            ),
            Icon(Icons.chevron_left,
                color: isDark ? Colors.grey.shade600 : Colors.grey.shade400),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// MODERN LINE CHART PAINTER - Enhanced with better visuals
// ═══════════════════════════════════════════════════════════
class ModernLineChartPainter extends CustomPainter {
  final List<Map<String, dynamic>> data;
  final double maxValue;
  final Color lineColor;
  final Color fillColor;
  final bool isDark;
  final String Function(double) formatNumber;
  // Full-precision formatter used only inside the tooltip, so the doctor
  // always sees the *real* exact amount, never a rounded/abbreviated one.
  final String Function(double)? formatExact;
  // Index of the point the user tapped — draws a guide line + tooltip.
  final int? selectedIndex;

  ModernLineChartPainter({
    required this.data,
    required this.maxValue,
    required this.lineColor,
    required this.fillColor,
    this.isDark = false,
    required this.formatNumber,
    this.formatExact,
    this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    const padding = EdgeInsets.only(left: 52, right: 8, top: 18, bottom: 28);
    final chartWidth = size.width - padding.left - padding.right;
    final chartHeight = size.height - padding.top - padding.bottom;
    if (chartWidth <= 0 || chartHeight <= 0) return;

    final gridColor = isDark ? const Color(0xFF334155) : Colors.grey.shade100;
    final labelColor = isDark ? Colors.grey.shade600 : Colors.grey.shade400;
    final labelStyle = TextStyle(color: labelColor, fontSize: 9);

    // ── Grid + Y-axis labels (single pass, no redundant repaints) ────────
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int i = 0; i <= 3; i++) {
      final y = padding.top + (chartHeight * i / 3);
      canvas.drawLine(Offset(padding.left, y),
          Offset(size.width - padding.right, y), gridPaint);

      final value = maxValue * (1 - i / 3);
      final tp = TextPainter(
        text: TextSpan(text: formatNumber(value), style: labelStyle),
        textDirection: ui.TextDirection.rtl,
        textAlign: TextAlign.right,
      )..layout();
      tp.paint(canvas, Offset(padding.left - tp.width - 6, y - tp.height / 2));
    }

    // ── Points ─────────────────────────────────────────────────────────
    final points = <Offset>[];
    for (int i = 0; i < data.length; i++) {
      final x = data.length > 1
          ? padding.left + (chartWidth * i / (data.length - 1))
          : padding.left + chartWidth / 2;
      final revenue = (data[i]['revenue'] as num).toDouble();
      final y = padding.top + chartHeight - (chartHeight * revenue / maxValue);
      points.add(Offset(x, y.clamp(padding.top, padding.top + chartHeight)));
    }

    Path _smoothPath() {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (int i = 1; i < points.length; i++) {
        final prev = points[i - 1];
        final curr = points[i];
        final midX = prev.dx + (curr.dx - prev.dx) / 2;
        path.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
      }
      return path;
    }

    // ── Fill gradient under the curve ─────────────────────────────────
    if (points.length > 1) {
      final fillPath = _smoothPath()
        ..lineTo(points.last.dx, padding.top + chartHeight)
        ..lineTo(points.first.dx, padding.top + chartHeight)
        ..close();
      canvas.drawPath(
        fillPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              lineColor.withValues(alpha: 0.16),
              lineColor.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromLTRB(padding.left, padding.top,
              size.width - padding.right, padding.top + chartHeight)),
      );
    }

    // ── Single clean line (one pass — no duplicate shadow path) ───────
    if (points.length > 1) {
      canvas.drawPath(
        _smoothPath(),
        Paint()
          ..color = lineColor
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // ── Data points: small dots everywhere, a fuller marker only on the
    //    last (today) point and the tapped point — avoids per-point
    //    4-layer overdraw across every single point. ───────────────────
    for (int i = 0; i < points.length; i++) {
      final isToday = i == points.length - 1;
      final isSelected = i == selectedIndex;
      final point = points[i];

      if (isSelected || isToday) {
        canvas.drawCircle(
            point, 7, Paint()..color = lineColor.withValues(alpha: 0.16));
        canvas.drawCircle(point, 4.5,
            Paint()..color = isDark ? const Color(0xFF1E293B) : Colors.white);
        canvas.drawCircle(point, 3, Paint()..color = lineColor);
      } else {
        canvas.drawCircle(point, 2.5,
            Paint()..color = isDark ? const Color(0xFF1E293B) : Colors.white);
        canvas.drawCircle(
            point,
            2.5,
            Paint()
              ..color = lineColor.withValues(alpha: 0.55)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4);
      }
    }

    // ── X-axis day labels ──────────────────────────────────────────────
    for (int i = 0; i < data.length; i++) {
      final isSelected = i == selectedIndex;
      final tp = TextPainter(
        text: TextSpan(
          text: data[i]['day'] as String,
          style: labelStyle.copyWith(
            color: isSelected ? lineColor : labelColor,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        textDirection: ui.TextDirection.rtl,
        textAlign: TextAlign.center,
      )..layout();
      tp.paint(canvas, Offset(points[i].dx - tp.width / 2, size.height - 20));
    }

    // ── Tooltip for the tapped point — shows the *exact* real amount ──
    if (selectedIndex != null &&
        selectedIndex! >= 0 &&
        selectedIndex! < points.length) {
      final i = selectedIndex!;
      final point = points[i];
      final revenue = (data[i]['revenue'] as num).toDouble();
      final exactText = (formatExact ?? formatNumber)(revenue);

      // Vertical guide line (neutral color — never red)
      canvas.drawLine(
        Offset(point.dx, padding.top),
        Offset(point.dx, padding.top + chartHeight),
        Paint()
          ..color = lineColor.withValues(alpha: 0.25)
          ..strokeWidth = 1,
      );

      final tp = TextPainter(
        text: TextSpan(
          text: exactText,
          style: const TextStyle(
              color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
        ),
        textDirection: ui.TextDirection.rtl,
      )..layout();

      const hPad = 10.0, vPad = 6.0;
      final boxW = tp.width + hPad * 2;
      final boxH = tp.height + vPad * 2;
      double boxLeft = point.dx - boxW / 2;
      boxLeft = boxLeft.clamp(0.0, size.width - boxW);
      double boxTop = point.dy - boxH - 12;
      if (boxTop < 0) boxTop = point.dy + 12; // flip below if no room above

      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(boxLeft, boxTop, boxW, boxH),
        const Radius.circular(8),
      );
      canvas.drawRRect(
          rrect,
          Paint()
            ..color =
                isDark ? const Color(0xFF0F172A) : const Color(0xFF1A1A2E));
      tp.paint(canvas, Offset(boxLeft + hPad, boxTop + vPad));
    }
  }

  @override
  bool shouldRepaint(covariant ModernLineChartPainter oldDelegate) {
    if (oldDelegate.selectedIndex != selectedIndex) return true;
    if (oldDelegate.isDark != isDark) return true;
    if (oldDelegate.data.length != data.length) return true;
    for (int i = 0; i < data.length; i++) {
      if ((oldDelegate.data[i]['revenue'] as num).toDouble() !=
          (data[i]['revenue'] as num).toDouble()) return true;
    }
    return false;
  }
}

// ═══════════════════════════════════════════════════════════
// MODERN DONUT CHART PAINTER - Enhanced
// ═══════════════════════════════════════════════════════════
class ModernDonutChartPainter extends CustomPainter {
  final double completionRate;
  final int completed;
  final int cancelled;
  final int pending;
  final bool isDark;

  ModernDonutChartPainter({
    required this.completionRate,
    required this.completed,
    required this.cancelled,
    required this.pending,
    this.isDark = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 10;
    const strokeWidth = 12.0;
    // Small visual gap between segments so each arc reads as a distinct
    // rounded piece instead of fusing into a straight-looking line.
    const gapAngle = 0.07; // ~4°
    // Minimum sweep so a tiny non-zero value (e.g. 1 cancelled out of 50)
    // still renders as a visible rounded arc rather than a flat red sliver.
    const minSweep = 0.22; // ~12.6°

    // Track background
    final bgPaint = Paint()
      ..color = isDark ? const Color(0xFF334155) : Colors.grey.shade100
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, bgPaint);

    final total = completed + cancelled + pending;
    if (total == 0) return;

    // Build the segment list (value, color), skipping empty ones.
    final segments = <MapEntry<int, Color>>[
      if (completed > 0) MapEntry(completed, const Color(0xFF10B981)),
      if (pending > 0) MapEntry(pending, const Color(0xFFF59E0B)),
      if (cancelled > 0) MapEntry(cancelled, const Color(0xFFEF4444)),
    ];
    if (segments.isEmpty) return;

    // Pre-compute raw sweep angles, then clamp tiny ones to [minSweep] and
    // proportionally shrink the rest so everything still sums to a full
    // circle (minus gaps). This keeps the chart accurate *and* legible.
    final rawSweeps =
        segments.map((s) => (s.key / total) * (2 * math.pi)).toList();
    final totalGap = gapAngle * segments.length;
    final available = (2 * math.pi) - totalGap;

    final boosted = rawSweeps.map((s) => math.max(s, minSweep)).toList();
    final boostedSum = boosted.fold<double>(0, (a, b) => a + b);
    final scale = boostedSum > available ? available / boostedSum : 1.0;
    final finalSweeps = boosted.map((s) => s * scale).toList();

    double startAngle = -math.pi / 2;
    for (int i = 0; i < segments.length; i++) {
      final paint = Paint()
        ..color = segments[i].value
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius),
          startAngle, finalSweeps[i], false, paint);
      startAngle += finalSweeps[i] + gapAngle;
    }
  }

  @override
  bool shouldRepaint(covariant ModernDonutChartPainter oldDelegate) {
    return oldDelegate.completionRate != completionRate ||
        oldDelegate.completed != completed ||
        oldDelegate.cancelled != cancelled ||
        oldDelegate.pending != pending ||
        oldDelegate.isDark != isDark;
  }
}

// ═══════════════════════════════════════════════════════════
// NAV ITEM MODEL
// ═══════════════════════════════════════════════════════════
class _NavItem {
  final IconData icon;
  final String title;
  final String route;
  _NavItem(this.icon, this.title, this.route);
}

// ═══════════════════════════════════════════════════════════
// REAL INTERACTIVE 3D MODEL VIEWER
// Wraps `model_viewer_plus` (glTF/GLB) with a clean loading state and a
// friendly fallback if the model asset hasn't been added yet — drag to
// rotate, pinch to zoom, exactly like a real product 3D viewer.
// ═══════════════════════════════════════════════════════════

// ═══════════════════════════════════════════════════════════
// REAL INTERACTIVE 3D MODEL VIEWER - مع fallback + زر إعادة المحاولة
// ═══════════════════════════════════════════════════════════
class _Jaw3DViewer extends StatefulWidget {
  final String src;
  final bool isDark;
  final bool autoRotate;
  final bool cameraControls;

  const _Jaw3DViewer({
    required this.src,
    required this.isDark,
    this.autoRotate = true,
    this.cameraControls = true,
  });

  @override
  State<_Jaw3DViewer> createState() => _Jaw3DViewerState();
}

class _Jaw3DViewerState extends State<_Jaw3DViewer> {
  bool _showFallback = false;
  bool _isLoading = true;
  bool _isRetrying = false;

  @override
  void initState() {
    super.initState();
    // ═══════════════════════════════════════════════════════════
    // RESPONSIVE: Show fallback immediately on mobile
    // Using addPostFrameCallback to avoid MediaQuery error
    // ═══════════════════════════════════════════════════════════
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final screenWidth = MediaQuery.of(context).size.width;
        if (screenWidth < 600) {
          setState(() => _showFallback = true);
        } else {
          _startFallbackTimer();
        }
      }
    });
  }

  void _startFallbackTimer() {
    _isLoading = true;
    _showFallback = false;
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted && _isLoading) {
        setState(() => _showFallback = true);
      }
    });
  }

  void _retry() {
    setState(() {
      _isRetrying = true;
      _showFallback = false;
    });
    // إعادة تهيئة المؤقت
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        setState(() => _isRetrying = false);
        _startFallbackTimer();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // إذا فشل الموديل → اعرض الصورة الاحتياطية مع زر إعادة المحاولة
    if (_showFallback && !_isRetrying) {
      return _buildFallbackView();
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // الموديل 3D
        if (!_isRetrying)
          ModelViewer(
            backgroundColor: Colors.transparent,
            src: widget.src,
            alt: 'نموذج الفك والأسنان ثلاثي الأبعاد',
            ar: false,
            autoRotate: widget.autoRotate,
            autoRotateDelay: 0,
            rotationPerSecond: '18deg',
            cameraControls: widget.cameraControls,
            disableZoom: false,
            loading: Loading.eager,
          ),

        // مؤشر التحميل
        if (_isLoading && !_showFallback)
          Container(
            color: widget.isDark
                ? const Color(0xFF0F172A)
                : const Color(0xFFF8FAFC),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    strokeWidth: 2,
                    color: const Color(0xFF6C5DD3),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'جاري تحميل النموذج...',
                    style: TextStyle(
                      color: widget.isDark
                          ? Colors.grey.shade400
                          : Colors.grey.shade600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFallbackView() {
    return Container(
      color: widget.isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            textDirection: ui.TextDirection.rtl,
            children: [
              // الصورة الاحتياطية
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFF6C5DD3)
                          .withValues(alpha: widget.isDark ? 0.15 : 0.08),
                      const Color(0xFF8B5CF6)
                          .withValues(alpha: widget.isDark ? 0.08 : 0.04),
                    ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Image.asset(
                  'assets/images/teeth_interactive.png',
                  fit: BoxFit.contain,
                  height: 100,
                  errorBuilder: (context, error, stackTrace) => Icon(
                    Icons.view_in_ar_rounded,
                    size: 64,
                    color: widget.isDark
                        ? Colors.grey.shade500
                        : Colors.grey.shade400,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'معاينة الفك والأسنان',
                textDirection: ui.TextDirection.rtl,
                style: TextStyle(
                  color: widget.isDark ? Colors.white : Colors.grey.shade900,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'تعذر تحميل النموذج ثلاثي الأبعاد على هذا الجهاز',
                textDirection: ui.TextDirection.rtl,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: widget.isDark
                      ? Colors.grey.shade500
                      : Colors.grey.shade500,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              // زر إعادة المحاولة
              FilledButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text(
                  'إعادة المحاولة',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF6C5DD3),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
