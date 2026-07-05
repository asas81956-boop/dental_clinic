// lib/screens/admin/admin_control_screen.dart

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';

// ═══════════════════════════════════════════════════
// ✅ صفحة إدارة المستخدمين - محمية بالكامل
// ═══════════════════════════════════════════════════
class AdminControlScreen extends ConsumerStatefulWidget {
  const AdminControlScreen({super.key});

  @override
  ConsumerState<AdminControlScreen> createState() => _AdminControlScreenState();
}

class _AdminControlScreenState extends ConsumerState<AdminControlScreen>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  final AuthService _authService = AuthService();

  // بيانات
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _pendingRequests = [];
  Map<String, int> _stats = {};
  bool _loadingUsers = true;
  bool _loadingRequests = true;

  // تحكم الواجهة
  int _selectedTab = 0; // 0 = المستخدمين, 1 = الطلبات المعلقة
  String _filterStatus = 'all';
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _filteredUsers = [];

  late AnimationController _animationController;
  late TabController _tabController;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() => _selectedTab = _tabController.index);
    });
    _loadAllData();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════
  // 🔄 جلب كل البيانات
  // ═══════════════════════════════════════════════════
  Future<void> _loadAllData() async {
    await Future.wait([
      _loadUsers(),
      _loadPendingRequests(),
      _loadStats(),
    ]);
  }

  Future<void> _loadUsers() async {
    if (!mounted) return;
    setState(() => _loadingUsers = true);
    try {
      final users = await _authService.getAllUsers();
      if (mounted) {
        setState(() {
          _users = users;
          _applyFilter();
          _loadingUsers = false;
        });
        _animationController.forward(from: 0);
      }
    } catch (e) {
      debugPrint('❌ Error loading users: $e');
      if (mounted) setState(() => _loadingUsers = false);
    }
  }

  Future<void> _loadPendingRequests() async {
    if (!mounted) return;
    setState(() => _loadingRequests = true);
    try {
      final requests = await _authService.getPendingRequests();
      if (mounted) {
        setState(() {
          _pendingRequests = requests;
          _loadingRequests = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Error loading pending requests: $e');
      if (mounted) setState(() => _loadingRequests = false);
    }
  }

  Future<void> _loadStats() async {
    try {
      final stats = await _authService.getUsersStats();
      if (mounted) setState(() => _stats = stats);
    } catch (e) {
      debugPrint('❌ Error loading stats: $e');
    }
  }

  void _applyFilter() {
    final query = _searchController.text.toLowerCase();
    _filteredUsers = _users.where((user) {
      if (_filterStatus != 'all' && user['status'] != _filterStatus)
        return false;
      if (query.isNotEmpty) {
        final name = (user['full_name'] ?? '').toString().toLowerCase();
        final email = (user['email'] ?? '').toString().toLowerCase();
        final clinic = (user['clinic_name'] ?? '').toString().toLowerCase();
        return name.contains(query) ||
            email.contains(query) ||
            clinic.contains(query);
      }
      return true;
    }).toList();
  }

  // ═══════════════════════════════════════════════════
  // ✅ الموافقة على طلب
  // ═══════════════════════════════════════════════════
  Future<void> _approveRequest(String requestId) async {
    try {
      await _authService.approveRequest(requestId);
      _showSuccessSnackBar('✅ تم الموافقة على الطلب بنجاح');
      await _loadAllData(); // تحديث الكل
    } catch (e) {
      _showErrorSnackBar('❌ فشل الموافقة: $e');
    }
  }

  // ═══════════════════════════════════════════════════
  // ❌ رفض طلب
  // ═══════════════════════════════════════════════════
  Future<void> _rejectRequest(String requestId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الرفض'),
        content: const Text('هل أنت متأكد من رفض هذا الطلب؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('رفض'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _authService.rejectRequest(requestId);
      _showSuccessSnackBar('❌ تم رفض الطلب');
      await _loadAllData();
    } catch (e) {
      _showErrorSnackBar('فشل الرفض: $e');
    }
  }

  // ═══════════════════════════════════════════════════
  // 🔄 تحديث حالة مستخدم
  // ═══════════════════════════════════════════════════
  Future<void> _updateStatus(String userId, String newStatus) async {
    try {
      await _authService.updateUserStatus(userId, newStatus);
      setState(() {
        final index = _users.indexWhere((u) => u['id'] == userId);
        if (index != -1) _users[index]['status'] = newStatus;
        _applyFilter();
      });
      _showSuccessSnackBar(_getStatusMessage(newStatus));
    } catch (e) {
      _showErrorSnackBar('فشل تحديث الحالة: $e');
    }
  }

  // ═══════════════════════════════════════════════════
  // 🗑️ حذف نهائي
  // ═══════════════════════════════════════════════════
  Future<void> _deleteUser(
      String userId, String authId, String userName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الحذف النهائي'),
        content:
            Text('هل أنت متأكد من حذف "$userName" نهائياً؟\nلا يمكن التراجع.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _authService.deleteUserPermanently(userId, authId);
      setState(() {
        _users.removeWhere((u) => u['id'] == userId);
        _applyFilter();
      });
      _showSuccessSnackBar('🗑️ تم الحذف نهائياً');
    } catch (e) {
      _showErrorSnackBar('فشل الحذف: $e');
    }
  }

  String _getStatusMessage(String status) {
    return switch (status) {
      'active' => '✅ تم التفعيل',
      'suspended' => '⏸️ تم التعليق',
      'banned' => '🚫 تم الحظر',
      'pending' => '⏳ تم إرجاع الحالة للانتظار',
      _ => 'تم التحديث',
    };
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ═══════════════════════════════════════════════════
  // 🔒 حماية الصفحة: redirect إذا مش أدمن
  // ═══════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    super.build(context); // ضروري مع AutomaticKeepAliveClientMixin

    // ✅ حماية: إذا مش أدمن، اخرج فوراً
    final authState = ref.watch(authStateProvider);
    final user = authState.valueOrNull;

    if (authState.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (user == null || !user.isAdmin) {
      // اخرج بعد ما يبني الـ frame
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/');
      });
      return const Scaffold(
        body: Center(
          child: Text(
            '⛔ وصول مرفوض',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: RefreshIndicator(
        onRefresh: _loadAllData,
        color: AppColors.primary,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeader()),
            SliverToBoxAdapter(child: _buildStatsSection()),
            SliverToBoxAdapter(child: _buildTabBar()),
            if (_selectedTab == 0) ...[
              SliverToBoxAdapter(child: _buildSearchAndFilter()),
              _loadingUsers
                  ? const SliverToBoxAdapter(
                      child: Center(
                          child: Padding(
                              padding: EdgeInsets.all(40),
                              child: CircularProgressIndicator())))
                  : _filteredUsers.isEmpty
                      ? SliverToBoxAdapter(
                          child: _buildEmptyState(
                              'لا يوجد مستخدمين', 'جرب تغيير الفلتر'))
                      : SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => _buildAnimatedUserCard(
                                  _filteredUsers[index], index),
                              childCount: _filteredUsers.length,
                            ),
                          ),
                        ),
            ] else ...[
              _loadingRequests
                  ? const SliverToBoxAdapter(
                      child: Center(
                          child: Padding(
                              padding: EdgeInsets.all(40),
                              child: CircularProgressIndicator())))
                  : _pendingRequests.isEmpty
                      ? SliverToBoxAdapter(
                          child: _buildEmptyState('لا يوجد طلبات معلقة',
                              'جميع الطلبات تمت معالجتها'))
                      : SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => _buildAnimatedRequestCard(
                                  _pendingRequests[index], index),
                              childCount: _pendingRequests.length,
                            ),
                          ),
                        ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════
  // HEADER
  // ═══════════════════════════════════════════════════
  Widget _buildHeader() {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.admin_panel_settings_rounded,
                    color: Colors.white, size: 28),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'إدارة المستخدمين',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'الموافقة على التسجيلات وإدارة الحسابات',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════
  // STATS
  // ═══════════════════════════════════════════════════
  Widget _buildStatsSection() {
    final items = [
      _StatItem('الكل', _stats['total'] ?? 0, Colors.blue, Icons.people),
      _StatItem('بالانتظار', _stats['pending'] ?? 0, Colors.orange,
          Icons.hourglass_top),
      _StatItem('نشط', _stats['active'] ?? 0, Colors.green, Icons.check_circle),
      _StatItem(
          'معلق', _stats['suspended'] ?? 0, Colors.amber, Icons.pause_circle),
      _StatItem('محظور', _stats['banned'] ?? 0, Colors.red, Icons.block),
    ];

    return Container(
      height: 110,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final item = items[index];
          final isSelected = _filterStatus == _getStatusFromLabel(item.label) ||
              (_filterStatus == 'all' && item.label == 'الكل');

          return GestureDetector(
            onTap: () {
              setState(() {
                _filterStatus = _getStatusFromLabel(item.label);
                _applyFilter();
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 100,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isSelected ? item.color : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color:
                        item.color.withValues(alpha: isSelected ? 0.3 : 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(item.icon,
                      color: isSelected ? Colors.white : item.color, size: 24),
                  const SizedBox(height: 8),
                  Text('${item.count}',
                      style: TextStyle(
                          color:
                              isSelected ? Colors.white : Colors.grey.shade900,
                          fontSize: 20,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(height: 2),
                  Text(item.label,
                      style: TextStyle(
                          color: isSelected
                              ? Colors.white70
                              : Colors.grey.shade500,
                          fontSize: 11,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _getStatusFromLabel(String label) {
    return switch (label) {
      'الكل' => 'all',
      'بالانتظار' => 'pending',
      'نشط' => 'active',
      'معلق' => 'suspended',
      'محظور' => 'banned',
      _ => 'all',
    };
  }

  // ═══════════════════════════════════════════════════
  // TAB BAR
  // ═══════════════════════════════════════════════════
  Widget _buildTabBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.grey.shade200,
                blurRadius: 8,
                offset: const Offset(0, 2))
          ],
        ),
        child: TabBar(
          controller: _tabController,
          indicator: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(12),
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.grey.shade600,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          unselectedLabelStyle:
              const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          padding: const EdgeInsets.all(4),
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.people_outline, size: 18),
                  const SizedBox(width: 6),
                  const Text('المستخدمين'),
                  if (_stats['total'] != null && _stats['total']! > 0)
                    Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: _selectedTab == 0
                            ? Colors.white.withValues(alpha: 0.3)
                            : AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('${_stats['total']}',
                          style: TextStyle(
                            fontSize: 11,
                            color: _selectedTab == 0
                                ? Colors.white
                                : AppColors.primary,
                            fontWeight: FontWeight.w700,
                          )),
                    ),
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.hourglass_top, size: 18),
                  const SizedBox(width: 6),
                  const Text('طلبات التسجيل'),
                  if (_pendingRequests.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: _selectedTab == 1
                            ? Colors.white.withValues(alpha: 0.3)
                            : Colors.orange.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('${_pendingRequests.length}',
                          style: TextStyle(
                            fontSize: 11,
                            color: _selectedTab == 1
                                ? Colors.white
                                : Colors.orange.shade700,
                            fontWeight: FontWeight.w700,
                          )),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════
  // SEARCH & FILTER (للمستخدمين فقط)
  // ═══════════════════════════════════════════════════
  Widget _buildSearchAndFilter() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: Colors.grey.shade200,
                    blurRadius: 8,
                    offset: const Offset(0, 2))
              ],
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() => _applyFilter()),
              textAlign: TextAlign.right,
              decoration: InputDecoration(
                hintText: 'البحث بالاسم، الإيميل، أو العيادة...',
                hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                prefixIcon: Icon(Icons.search, color: Colors.grey.shade400),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _applyFilter());
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('الكل', 'all'),
                const SizedBox(width: 8),
                _buildFilterChip('بالانتظار ⏳', 'pending'),
                const SizedBox(width: 8),
                _buildFilterChip('نشط ✅', 'active'),
                const SizedBox(width: 8),
                _buildFilterChip('معلق ⏸️', 'suspended'),
                const SizedBox(width: 8),
                _buildFilterChip('محظور 🚫', 'banned'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String status) {
    final isSelected = _filterStatus == status;
    return FilterChip(
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _filterStatus = selected ? status : 'all';
          _applyFilter();
        });
      },
      backgroundColor: Colors.white,
      selectedColor: AppColors.primary.withValues(alpha: 0.1),
      checkmarkColor: AppColors.primary,
      side: BorderSide(
          color: isSelected ? AppColors.primary : Colors.grey.shade200),
      label: Text(label,
          style: TextStyle(
            color: isSelected ? AppColors.primary : Colors.grey.shade600,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          )),
    );
  }

  // ═══════════════════════════════════════════════════
  // USER CARD (مستخدم معتمد)
  // ═══════════════════════════════════════════════════
  Widget _buildAnimatedUserCard(Map<String, dynamic> user, int index) {
    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        final delay = index * 0.05;
        final value = ((_animationController.value - delay).clamp(0.0, 1.0)) /
            (1 - delay).clamp(0.1, 1.0);
        return Opacity(
          opacity: value,
          child: Transform.translate(
              offset: Offset(0, 30 * (1 - value)), child: child),
        );
      },
      child: _buildUserCard(user),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> user) {
    final name = user['full_name']?.toString() ?? 'غير معروف';
    final email = user['email']?.toString() ?? '';
    final phone = user['phone']?.toString() ?? '';
    final clinic = user['clinic_name']?.toString() ?? '';
    final status = user['status']?.toString() ?? 'pending';
    final createdAt = user['created_at']?.toString() ?? '';
    final userId = user['id'].toString();
    final authId = user['auth_id']?.toString() ?? '';
    final statusConfig = _getStatusConfig(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.grey.shade100,
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: statusConfig.gradientColors,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                      child: Text(name.isNotEmpty ? name[0] : '?',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800))),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: Text(name,
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.grey.shade900))),
                          _buildStatusBadge(status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _buildInfoRow(Icons.email_outlined, email),
                      if (phone.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        _buildInfoRow(Icons.phone_outlined, phone)
                      ],
                      if (clinic.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        _buildInfoRow(Icons.local_hospital_outlined, clinic)
                      ],
                      const SizedBox(height: 6),
                      Text('التسجيل: ${_formatDate(createdAt)}',
                          style: TextStyle(
                              color: Colors.grey.shade400, fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: Colors.grey.shade100),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (status != 'active')
                  _buildActionButton(
                      'تفعيل ✅',
                      Colors.green,
                      Icons.check_circle_outline,
                      () => _updateStatus(userId, 'active')),
                if (status != 'suspended')
                  _buildActionButton(
                      'تعليق ⏸️',
                      Colors.amber.shade700,
                      Icons.pause_circle_outline,
                      () => _updateStatus(userId, 'suspended')),
                if (status != 'banned')
                  _buildActionButton('حظر 🚫', Colors.red, Icons.block,
                      () => _updateStatus(userId, 'banned')),
                if (status != 'pending')
                  _buildActionButton(
                      'إرجاع للانتظار ⏳',
                      Colors.orange,
                      Icons.hourglass_empty,
                      () => _updateStatus(userId, 'pending')),
                _buildActionButton(
                    'حذف نهائي 🗑️',
                    Colors.grey.shade600,
                    Icons.delete_forever,
                    () => _deleteUser(userId, authId, name),
                    isDanger: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════
  // REQUEST CARD (طلب معلق - pending approval)
  // ═══════════════════════════════════════════════════
  Widget _buildAnimatedRequestCard(Map<String, dynamic> request, int index) {
    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        final delay = index * 0.05;
        final value = ((_animationController.value - delay).clamp(0.0, 1.0)) /
            (1 - delay).clamp(0.1, 1.0);
        return Opacity(
          opacity: value,
          child: Transform.translate(
              offset: Offset(0, 30 * (1 - value)), child: child),
        );
      },
      child: _buildRequestCard(request),
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> request) {
    final name = request['full_name']?.toString() ?? 'غير معروف';
    final email = request['email']?.toString() ?? '';
    final phone = request['phone']?.toString() ?? '';
    final clinic = request['clinic_name']?.toString() ?? '';
    final license = request['license_number']?.toString() ?? '';
    final specialization = request['specialization']?.toString() ?? '';
    final createdAt = request['created_at']?.toString() ?? '';
    final requestId = request['id'].toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.orange.shade200, width: 1.5),
        boxShadow: [
          BoxShadow(
              color: Colors.orange.shade50,
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        children: [
          // شريط علوي برتقالي
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(18)),
            ),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: Colors.orange.shade100,
                      borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.hourglass_top,
                          size: 14, color: Colors.orange.shade700),
                      const SizedBox(width: 4),
                      Text('في الانتظار',
                          style: TextStyle(
                              color: Colors.orange.shade700,
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const Spacer(),
                Text('${_formatDate(createdAt)}',
                    style:
                        TextStyle(color: Colors.grey.shade500, fontSize: 12)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                      Colors.orange.shade300,
                      Colors.orange.shade500
                    ], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                      child: Text(name.isNotEmpty ? name[0] : '?',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800))),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.grey.shade900)),
                      const SizedBox(height: 6),
                      _buildInfoRow(Icons.email_outlined, email),
                      if (phone.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        _buildInfoRow(Icons.phone_outlined, phone)
                      ],
                      if (clinic.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        _buildInfoRow(Icons.local_hospital_outlined, clinic)
                      ],
                      if (specialization.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        _buildInfoRow(
                            Icons.medical_services_outlined, specialization)
                      ],
                      if (license.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        _buildInfoRow(Icons.badge_outlined, 'رخصة: $license')
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: Colors.orange.shade100),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    'رفض ❌',
                    Colors.red,
                    Icons.close,
                    () => _rejectRequest(requestId),
                    isDanger: true,
                    expand: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildActionButton(
                    'موافقة ✅',
                    Colors.green,
                    Icons.check,
                    () => _approveRequest(requestId),
                    expand: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════
  // HELPERS
  // ═══════════════════════════════════════════════════
  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 13, color: Colors.grey.shade400),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: TextStyle(
                  color: Colors.grey.shade500,
                  fontSize: 12,
                  fontWeight: FontWeight.w500),
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  Widget _buildStatusBadge(String status) {
    final config = _getStatusConfig(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: config.bgColor, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(config.icon, size: 12, color: config.color),
          const SizedBox(width: 4),
          Text(config.label,
              style: TextStyle(
                  color: config.color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _buildActionButton(
    String label,
    Color color,
    IconData icon,
    VoidCallback onPressed, {
    bool isDanger = false,
    bool expand = false,
  }) {
    return Material(
      color: isDanger ? Colors.grey.shade50 : color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: expand ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          alignment: expand ? Alignment.center : null,
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment:
                expand ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(icon,
                  size: 16, color: isDanger ? Colors.grey.shade600 : color),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                    color: isDanger ? Colors.grey.shade600 : color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  )),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(String title, String subtitle) {
    return Container(
      margin: const EdgeInsets.all(40),
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(24)),
      child: Column(
        children: [
          Icon(Icons.search_off_rounded, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(title,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade500)),
          const SizedBox(height: 4),
          Text(subtitle,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade400)),
        ],
      ),
    );
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('yyyy/MM/dd').format(date);
    } catch (_) {
      return dateStr;
    }
  }

  _StatusConfig _getStatusConfig(String status) {
    return switch (status) {
      'active' => _StatusConfig(
          label: 'نشط',
          color: Colors.green.shade700,
          bgColor: Colors.green.shade50,
          icon: Icons.check_circle,
          gradientColors: [Colors.green.shade400, Colors.green.shade600]),
      'pending' => _StatusConfig(
          label: 'بالانتظار',
          color: Colors.orange.shade700,
          bgColor: Colors.orange.shade50,
          icon: Icons.hourglass_top,
          gradientColors: [Colors.orange.shade400, Colors.orange.shade600]),
      'suspended' => _StatusConfig(
          label: 'معلق',
          color: Colors.amber.shade700,
          bgColor: Colors.amber.shade50,
          icon: Icons.pause_circle,
          gradientColors: [Colors.amber.shade400, Colors.amber.shade600]),
      'banned' => _StatusConfig(
          label: 'محظور',
          color: Colors.red.shade700,
          bgColor: Colors.red.shade50,
          icon: Icons.block,
          gradientColors: [Colors.red.shade400, Colors.red.shade600]),
      _ => _StatusConfig(
          label: 'غير معروف',
          color: Colors.grey.shade700,
          bgColor: Colors.grey.shade50,
          icon: Icons.help,
          gradientColors: [Colors.grey.shade400, Colors.grey.shade600]),
    };
  }
}

// ═══════════════════════════════════════════════════
// MODELS
// ═══════════════════════════════════════════════════
class _StatItem {
  final String label;
  final int count;
  final Color color;
  final IconData icon;
  _StatItem(this.label, this.count, this.color, this.icon);
}

class _StatusConfig {
  final String label;
  final Color color;
  final Color bgColor;
  final IconData icon;
  final List<Color> gradientColors;
  _StatusConfig(
      {required this.label,
      required this.color,
      required this.bgColor,
      required this.icon,
      required this.gradientColors});
}
