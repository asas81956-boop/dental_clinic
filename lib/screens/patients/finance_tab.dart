import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/billing/billing_core.dart';

// ═══════════════════════════════════════════════════════════════════
// FINANCE TAB — مالية المريض (نسخة العملتين ل.س / $)
// ═══════════════════════════════════════════════════════════════════

final patientCurrencyFilterProvider =
    StateProvider<BillingCurrency>((ref) => BillingCurrency.syp);

class FinanceTab extends ConsumerStatefulWidget {
  final Map<String, dynamic> patient;
  const FinanceTab({super.key, required this.patient});

  @override
  ConsumerState<FinanceTab> createState() => FinanceTabState();
}

class FinanceTabState extends ConsumerState<FinanceTab>
    with TickerProviderStateMixin {
  List<Invoice> invoices = [];
  List<BillingPayment> payments = [];
  bool loadingFinance = true;

  late AnimationController animationController;
  late Animation<double> fadeAnimation;

  @override
  void initState() {
    super.initState();
    animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    fadeAnimation = CurvedAnimation(
      parent: animationController,
      curve: Curves.easeOutCubic,
    );
    loadFinanceData();
  }

  @override
  void dispose() {
    animationController.dispose();
    super.dispose();
  }

  Future<void> loadFinanceData() async {
    try {
      final futures = await Future.wait([
        Supabase.instance.client
            .from('invoices')
            .select('*')
            .eq('patient_id', widget.patient['id'])
            .order('created_at', ascending: false),
        Supabase.instance.client
            .from('payments')
            .select('*')
            .eq('patient_id', widget.patient['id'])
            .order('created_at', ascending: false),
      ]);

      final invoicesData = futures[0] as List<dynamic>;
      final paymentsData = futures[1] as List<dynamic>;

      if (!mounted) return;

      setState(() {
        invoices = List<Map<String, dynamic>>.from(invoicesData)
            .map(Invoice.fromMap)
            .toList();
        payments = List<Map<String, dynamic>>.from(paymentsData)
            .map(BillingPayment.fromMap)
            .toList();
        loadingFinance = false;
      });
      animationController.forward(from: 0);
    } catch (e) {
      if (!mounted) return;
      setState(() => loadingFinance = false);
      showErrorSnackBar('خطأ في تحميل البيانات المالية: $e');
    }
  }

  List<Invoice> _invoicesFor(BillingCurrency c) =>
      invoices.where((i) => i.hasCurrency(c)).toList();

  double _totalAmount(BillingCurrency c) =>
      _invoicesFor(c).fold(0.0, (s, i) => s + i.amountFor(c));
  double _totalPaid(BillingCurrency c) =>
      _invoicesFor(c).fold(0.0, (s, i) => s + i.paidFor(c));
  double _totalRemaining(BillingCurrency c) => _totalAmount(c) - _totalPaid(c);

  void showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(children: [
          const Icon(Icons.error_outline, color: Colors.white),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ]),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void showSuccessSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(children: [
          const Icon(Icons.check_circle, color: Colors.white),
          const SizedBox(width: 8),
          Text(message),
        ]),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return '';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${formatBillingDate(dt)} - $h:$m';
  }

  Widget _buildStatsCards(BillingCurrency c) {
    final remaining = _totalRemaining(c);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: StatGradientCard(
                  title: 'إجمالي الإيرادات',
                  value: _totalAmount(c),
                  currency: c,
                  icon: Icons.account_balance_wallet,
                  gradient: const [Color(0xFF0891B2), Color(0xFF22D3EE)],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatGradientCard(
                  title: 'المبلغ المدفوع',
                  value: _totalPaid(c),
                  currency: c,
                  icon: Icons.payments,
                  gradient: const [Color(0xFF059669), Color(0xFF34D399)],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          StatGradientCard(
            title: 'المبلغ المتبقي',
            value: remaining,
            currency: c,
            icon: Icons.pending_actions,
            isFullWidth: true,
            gradient: remaining > 0
                ? const [Color(0xFFEA580C), Color(0xFFFB923C)]
                : const [Color(0xFF059669), Color(0xFF34D399)],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color.withOpacity(0.15),
        foregroundColor: color,
        padding: const EdgeInsets.symmetric(vertical: 14),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color.withOpacity(0.3)),
        ),
      ),
      icon: Icon(icon, size: 20),
      label: Text(label,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
    );
  }

  Widget _buildToolbar(BillingCurrency activeCurrency) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: _buildActionButton(
              label: 'فاتورة جديدة',
              icon: Icons.add_chart,
              color: const Color(0xFF22D3EE),
              onPressed: () => showNewInvoiceDialog(activeCurrency),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildActionButton(
              label: 'سداد نقدي',
              icon: Icons.payments,
              color: const Color(0xFF34D399),
              onPressed: showQuickPaymentDialog,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceCard(Invoice inv, BillingCurrency c) {
    final status = inv.statusFor(c);
    final otherCurrency =
        c == BillingCurrency.syp ? BillingCurrency.usd : BillingCurrency.syp;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withOpacity(0.08),
            Colors.white.withOpacity(0.03),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: status.color.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: status.color.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => showInvoiceDetails(inv),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      StatusPill(status: status),
                      const SizedBox(width: 8),
                      if (inv.hasCurrency(otherCurrency))
                        OtherCurrencyHint(
                          other: otherCurrency,
                          amount: inv.amountFor(otherCurrency),
                        ),
                      const Spacer(),
                      Text(
                        inv.displayNumber,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.4),
                          fontSize: 12,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AmountColumn(
                          label: 'الإجمالي',
                          value: inv.amountFor(c),
                          currency: c,
                          color: const Color(0xFF22D3EE),
                        ),
                      ),
                      Container(
                          width: 1,
                          height: 40,
                          color: Colors.white.withOpacity(0.1)),
                      Expanded(
                        child: AmountColumn(
                          label: 'المدفوع',
                          value: inv.paidFor(c),
                          currency: c,
                          color: const Color(0xFF34D399),
                        ),
                      ),
                      Container(
                          width: 1,
                          height: 40,
                          color: Colors.white.withOpacity(0.1)),
                      Expanded(
                        child: AmountColumn(
                          label: 'المتبقي',
                          value: inv.remainingFor(c),
                          currency: c,
                          color: status == InvoiceStatus.paid
                              ? const Color(0xFF34D399)
                              : const Color(0xFFFB923C),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: inv.amountFor(c) > 0
                          ? (inv.paidFor(c) / inv.amountFor(c)).clamp(0.0, 1.0)
                          : 0,
                      backgroundColor: Colors.white.withOpacity(0.1),
                      valueColor: AlwaysStoppedAnimation<Color>(status.color),
                      minHeight: 6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.calendar_today,
                          size: 14, color: Colors.white.withOpacity(0.4)),
                      const SizedBox(width: 4),
                      Text(
                        formatBillingDate(inv.createdAt),
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.4), fontSize: 12),
                      ),
                      const Spacer(),
                      if (status != InvoiceStatus.paid)
                        TextButton.icon(
                          onPressed: () => showPaymentDialog(inv),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('دفعة'),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF22D3EE),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      IconButton(
                        icon: Icon(Icons.more_vert,
                            color: Colors.white.withOpacity(0.5), size: 20),
                        onPressed: () => showInvoiceOptions(inv),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, Color valueColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Text(label,
              style: TextStyle(
                  color: Colors.white.withOpacity(0.6), fontSize: 14)),
          const Spacer(),
          Text(value,
              style: TextStyle(
                  color: valueColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  void showInvoiceOptions(Invoice inv) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF1E293B),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text('خيارات الفاتورة',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
              ),
              ListTile(
                leading: const Icon(Icons.visibility, color: Color(0xFF22D3EE)),
                title: const Text('عرض التفاصيل',
                    style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  showInvoiceDetails(inv);
                },
              ),
              ListTile(
                leading:
                    const Icon(Icons.delete_outline, color: Color(0xFFEF4444)),
                title: const Text('حذف الفاتورة',
                    style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  showDeleteConfirmation(inv);
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  void showInvoiceDetails(Invoice inv) {
    final invoicePayments =
        payments.where((p) => p.invoiceId == inv.id).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        builder: (_, controller) => Container(
          decoration: const BoxDecoration(
            color: Color(0xFF1E293B),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                            colors: [Color(0xFF0891B2), Color(0xFF22D3EE)]),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.receipt_long,
                          color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('فاتورة ${inv.displayNumber}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold)),
                          Text(formatBillingDate(inv.createdAt),
                              style: TextStyle(
                                  color: Colors.white.withOpacity(0.6),
                                  fontSize: 14)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white12),
              Expanded(
                child: ListView(
                  controller: controller,
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (inv.hasSyp) ...[
                      Text('ل.س — ليرة سورية',
                          style: TextStyle(
                              color: BillingCurrency.syp.accent,
                              fontWeight: FontWeight.bold,
                              fontSize: 13)),
                      _buildDetailRow(
                          'الإجمالي',
                          formatMoneySmart(inv.amountSyp, BillingCurrency.syp),
                          const Color(0xFF22D3EE)),
                      _buildDetailRow(
                          'المدفوع',
                          formatMoneySmart(inv.paidSyp, BillingCurrency.syp),
                          const Color(0xFF34D399)),
                      _buildDetailRow(
                          'المتبقي',
                          formatMoneySmart(
                              inv.remainingSyp, BillingCurrency.syp),
                          inv.remainingSyp > 0
                              ? const Color(0xFFFB923C)
                              : const Color(0xFF34D399)),
                      const SizedBox(height: 12),
                    ],
                    if (inv.hasUsd) ...[
                      Text(r'$ — دولار أمريكي',
                          style: TextStyle(
                              color: BillingCurrency.usd.accent,
                              fontWeight: FontWeight.bold,
                              fontSize: 13)),
                      _buildDetailRow(
                          'الإجمالي',
                          formatMoneySmart(inv.amountUsd, BillingCurrency.usd),
                          const Color(0xFF22D3EE)),
                      _buildDetailRow(
                          'المدفوع',
                          formatMoneySmart(inv.paidUsd, BillingCurrency.usd),
                          const Color(0xFF34D399)),
                      _buildDetailRow(
                          'المتبقي',
                          formatMoneySmart(
                              inv.remainingUsd, BillingCurrency.usd),
                          inv.remainingUsd > 0
                              ? const Color(0xFFFB923C)
                              : const Color(0xFF34D399)),
                      const SizedBox(height: 12),
                    ],
                    if ((inv.notes ?? '').isNotEmpty)
                      _buildDetailRow('ملاحظات', inv.notes!, Colors.white70),
                    if (invoicePayments.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text('سجل الدفعات:',
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.8),
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      ...invoicePayments.map((p) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.1)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.payment,
                                    color: Color(0xFF34D399), size: 20),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        children: [
                                          if (p.amountSyp > 0)
                                            Text(
                                                formatMoneySmart(p.amountSyp,
                                                    BillingCurrency.syp),
                                                style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight:
                                                        FontWeight.bold)),
                                          if (p.amountUsd > 0)
                                            Text(
                                                formatMoneySmart(p.amountUsd,
                                                    BillingCurrency.usd),
                                                style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight:
                                                        FontWeight.bold)),
                                        ],
                                      ),
                                      Text(_formatDateTime(p.createdAt),
                                          style: TextStyle(
                                              color:
                                                  Colors.white.withOpacity(0.5),
                                              fontSize: 12)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void showDeleteConfirmation(Invoice inv) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(children: [
          Icon(Icons.warning_amber, color: Color(0xFFFB923C)),
          SizedBox(width: 8),
          Text('تأكيد الحذف', style: TextStyle(color: Colors.white)),
        ]),
        content: const Text(
            'هل أنت متأكد من حذف هذه الفاتورة؟ لا يمكن التراجع عن هذا الإجراء.',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await Supabase.instance.client
                    .from('payments')
                    .delete()
                    .eq('invoice_id', inv.id);
                await Supabase.instance.client
                    .from('invoices')
                    .delete()
                    .eq('id', inv.id);
                if (mounted) {
                  showSuccessSnackBar('تم حذف الفاتورة بنجاح');
                  loadFinanceData();
                }
              } catch (e) {
                if (mounted) showErrorSnackBar('خطأ في حذف الفاتورة: $e');
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }

  Future<String?> _resolveDoctorId() async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) return null;
    try {
      final doctor = await Supabase.instance.client
          .from('doctors')
          .select('id')
          .eq('auth_id', session.user.id)
          .single();
      return doctor['id'] as String?;
    } catch (_) {
      return null;
    }
  }

  String _generateInvoiceNumber() {
    final now = DateTime.now();
    final y = now.year.toString();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final seq = (invoices.length + 1).toString().padLeft(3, '0');
    return 'INV-$y$m$d-$seq';
  }

  // ═══════════════════════════════════════════════════════════════
  // فاتورة جديدة — مرتبطة بالعملة النشطة
  // ═══════════════════════════════════════════════════════════════
  void showNewInvoiceDialog(BillingCurrency activeCurrency) {
    final amountController = TextEditingController();
    final notesController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            textDirection: TextDirection.rtl,
            children: [
              Icon(Icons.add_chart, color: activeCurrency.accent),
              const SizedBox(width: 8),
              Text(
                'فاتورة جديدة — ${activeCurrency.fullLabel}',
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ],
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InfoBanner(
                    text:
                        'سيتم إصدار الفاتورة بـ ${activeCurrency.fullLabel} مباشرة',
                    color: activeCurrency.accent,
                    icon: Icons.lightbulb_outline,
                  ),
                  const SizedBox(height: 16),
                  CurrencyAmountField(
                    controller: amountController,
                    currency: activeCurrency,
                    label: 'المبلغ بـ ${activeCurrency.fullLabel}',
                    autofocus: true,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: notesController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'ملاحظات (اختياري)',
                      hintStyle:
                          TextStyle(color: Colors.white.withOpacity(0.3)),
                      prefixIcon:
                          Icon(Icons.notes, color: activeCurrency.accent),
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.05),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: activeCurrency.accent)),
                    ),
                    maxLines: 3,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      final amount = parseAmount(amountController) ?? 0;
                      if (amount <= 0) {
                        showErrorSnackBar(
                            'أدخل مبلغاً صحيحاً بـ ${activeCurrency.fullLabel}');
                        return;
                      }

                      setDialogState(() => saving = true);
                      final doctorId = await _resolveDoctorId();
                      if (doctorId == null) {
                        setDialogState(() => saving = false);
                        showErrorSnackBar(
                            'خطأ: لم يتم العثور على الطبيب في النظام، يرجى تسجيل الدخول مرة أخرى');
                        return;
                      }

                      try {
                        final now = DateTime.now();
                        final dueDate = now.add(const Duration(days: 30));

                        final insertData = <String, dynamic>{
                          'patient_id': widget.patient['id'],
                          'doctor_id': doctorId,
                          'invoice_number': _generateInvoiceNumber(),
                          'status': 'unpaid',
                          'notes': notesController.text.isEmpty
                              ? null
                              : notesController.text,
                          'created_at': now.toIso8601String(),
                          'due_date': dueDate.toIso8601String(),
                        };

                        if (activeCurrency == BillingCurrency.syp) {
                          insertData['amount_syp'] = amount;
                          insertData['amount_usd'] = 0;
                          insertData['paid_syp'] = 0;
                          insertData['paid_usd'] = 0;
                        } else {
                          insertData['amount_syp'] = 0;
                          insertData['amount_usd'] = amount;
                          insertData['paid_syp'] = 0;
                          insertData['paid_usd'] = 0;
                        }
                        // ملاحظة: إذا طبّقت SQL fix (عمود GENERATED)، هذا السطر
                        // يصبح غير ضروري لكنه غير مضر - Supabase يتجاهله تلقائيًا
                        // إن كان العمود generated. إن لم تطبق SQL fix بعد، هذا
                        // السطر يمنع الخطأ.
                        insertData['total_amount'] = amount;

                        await Supabase.instance.client
                            .from('invoices')
                            .insert(insertData);

                        if (!mounted) return;
                        Navigator.pop(dialogCtx);
                        showSuccessSnackBar(
                            'تم إصدار الفاتورة بـ ${activeCurrency.fullLabel} بنجاح');
                        loadFinanceData();
                      } catch (e) {
                        setDialogState(() => saving = false);
                        showErrorSnackBar('خطأ في إصدار الفاتورة: $e');
                      }
                    },
              style: ElevatedButton.styleFrom(
                  backgroundColor: activeCurrency.accent,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))),
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black))
                  : const Text('إصدار',
                      style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void showPaymentDialog(Invoice inv) {
    final sypController = TextEditingController();
    final usdController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(children: [
            Icon(Icons.payments, color: Color(0xFF34D399)),
            SizedBox(width: 8),
            Text('تسجيل دفعة', style: TextStyle(color: Colors.white)),
          ]),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (inv.hasSyp) ...[
                    InfoBanner(
                      text:
                          'متبقي بالليرة: ${formatMoneySmart(inv.remainingSyp, BillingCurrency.syp)}',
                      color: BillingCurrency.syp.accent,
                    ),
                    const SizedBox(height: 10),
                    CurrencyAmountField(
                      controller: sypController,
                      currency: BillingCurrency.syp,
                      label: 'دفعة بالليرة (اختياري)',
                      autofocus: true,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (inv.hasUsd) ...[
                    InfoBanner(
                      text:
                          'متبقي بالدولار: ${formatMoneySmart(inv.remainingUsd, BillingCurrency.usd)}',
                      color: BillingCurrency.usd.accent,
                    ),
                    const SizedBox(height: 10),
                    CurrencyAmountField(
                      controller: usdController,
                      currency: BillingCurrency.usd,
                      label: 'دفعة بالدولار (اختياري)',
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      final sypPay = parseAmount(sypController) ?? 0;
                      final usdPay = parseAmount(usdController) ?? 0;
                      if (sypPay <= 0 && usdPay <= 0) {
                        showErrorSnackBar(
                            'أدخل قيمة دفعة بعملة واحدة على الأقل');
                        return;
                      }
                      if (sypPay > inv.remainingSyp) {
                        showErrorSnackBar(
                            'المبلغ بالليرة أكبر من المتبقي (${formatMoneySmart(inv.remainingSyp, BillingCurrency.syp)})');
                        return;
                      }
                      if (usdPay > inv.remainingUsd) {
                        showErrorSnackBar(
                            'المبلغ بالدولار أكبر من المتبقي (${formatMoneySmart(inv.remainingUsd, BillingCurrency.usd)})');
                        return;
                      }

                      setDialogState(() => saving = true);
                      try {
                        final newPaidSyp = inv.paidSyp + sypPay;
                        final newPaidUsd = inv.paidUsd + usdPay;
                        final fullyPaid =
                            (!inv.hasSyp || newPaidSyp >= inv.amountSyp) &&
                                (!inv.hasUsd || newPaidUsd >= inv.amountUsd);
                        final hasAnyPaid = newPaidSyp > 0 || newPaidUsd > 0;
                        final newStatus = fullyPaid
                            ? 'paid'
                            : (hasAnyPaid ? 'partial' : 'unpaid');

                        await Supabase.instance.client.from('invoices').update({
                          'paid_syp': newPaidSyp,
                          'paid_usd': newPaidUsd,
                          'status': newStatus,
                          'updated_at': DateTime.now().toIso8601String(),
                        }).eq('id', inv.id);

                        await Supabase.instance.client.from('payments').insert({
                          'patient_id': widget.patient['id'],
                          'invoice_id': inv.id,
                          'amount_syp': sypPay,
                          'amount_usd': usdPay,
                          'created_at': DateTime.now().toIso8601String(),
                        });

                        if (!mounted) return;
                        Navigator.pop(dialogCtx);
                        showSuccessSnackBar('تم تسجيل الدفعة بنجاح');
                        loadFinanceData();
                      } catch (e) {
                        setDialogState(() => saving = false);
                        showErrorSnackBar('خطأ في تسجيل الدفعة: $e');
                      }
                    },
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF34D399),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))),
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black))
                  : const Text('تأكيد',
                      style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void showQuickPaymentDialog() {
    if (invoices.isEmpty) {
      showErrorSnackBar('لا توجد فواتير للسداد');
      return;
    }
    final unpaidInvoices = invoices.where((inv) => !inv.isFullyPaid).toList();
    if (unpaidInvoices.isEmpty) {
      showSuccessSnackBar('جميع الفواتير مدفوعة بالكامل!');
      return;
    }

    Invoice? selectedInvoice = unpaidInvoices.first;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(children: [
            Icon(Icons.payments, color: Color(0xFF34D399)),
            SizedBox(width: 8),
            Text('اختر الفاتورة', style: TextStyle(color: Colors.white)),
          ]),
          content: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<Invoice>(
                isExpanded: true,
                value: selectedInvoice,
                dropdownColor: const Color(0xFF1E293B),
                style: const TextStyle(color: Colors.white),
                items: unpaidInvoices.map((inv) {
                  final parts = <String>[
                    if (inv.hasSyp)
                      'متبقي: ${formatMoneySmart(inv.remainingSyp, BillingCurrency.syp)}',
                    if (inv.hasUsd)
                      formatMoneySmart(inv.remainingUsd, BillingCurrency.usd),
                  ];
                  return DropdownMenuItem(
                    value: inv,
                    child: Text(
                        'فاتورة ${inv.displayNumber} - ${parts.join(' / ')}',
                        style: const TextStyle(fontSize: 13)),
                  );
                }).toList(),
                onChanged: (value) =>
                    setDialogState(() => selectedInvoice = value),
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogCtx);
                if (selectedInvoice != null)
                  showPaymentDialog(selectedInvoice!);
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF34D399),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))),
              child: const Text('متابعة',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(patientCurrencyFilterProvider);

    if (loadingFinance) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter),
        ),
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF22D3EE))),
              SizedBox(height: 16),
              Text('جاري تحميل البيانات المالية...',
                  style: TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 14,
                      fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      );
    }

    final visibleInvoices = _invoicesFor(c);

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter),
      ),
      child: FadeTransition(
        opacity: fadeAnimation,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: CurrencyFilterToggle(
                value: c,
                onChanged: (v) =>
                    ref.read(patientCurrencyFilterProvider.notifier).state = v,
              ),
            ),
            SliverToBoxAdapter(child: _buildStatsCards(c)),
            SliverToBoxAdapter(child: _buildToolbar(c)),
            if (visibleInvoices.isEmpty)
              SliverFillRemaining(
                child: BillingEmptyState(
                  title: invoices.isEmpty
                      ? 'لا توجد فواتير مسجلة'
                      : 'لا توجد فواتير بهذه العملة',
                  subtitle: invoices.isEmpty
                      ? 'اضغط على "فاتورة جديدة" لإنشاء أول فاتورة'
                      : 'جرّب التبديل إلى ${c == BillingCurrency.syp ? BillingCurrency.usd.fullLabel : BillingCurrency.syp.fullLabel}',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) => _buildInvoiceCard(visibleInvoices[i], c),
                    childCount: visibleInvoices.length,
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }
}
