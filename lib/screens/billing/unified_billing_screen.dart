import 'dart:io';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'dart:convert';
import '../icd_cdt/icd_cdt_invoice_connector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../providers/auth_provider.dart';
import '../../services/clinic_message_templates.dart';
import '../../widgets/communication_bottom_sheet.dart';
import '../../services/billing/billing_core.dart';

// ═══════════════════════════════════════════════════════════════════
// UNIFIED BILLING & FINANCE SCREEN — نسخة العملتين (ل.س / $)
// ═══════════════════════════════════════════════════════════════════

class UnifiedBillingScreen extends ConsumerStatefulWidget {
  const UnifiedBillingScreen({super.key});

  @override
  ConsumerState<UnifiedBillingScreen> createState() =>
      _UnifiedBillingScreenState();
}

class _UnifiedBillingScreenState extends ConsumerState<UnifiedBillingScreen>
    with SingleTickerProviderStateMixin {
  // ─── Data ───
  List<Invoice> _invoices = [];
  List<Map<String, dynamic>> _patients = [];
  List<Invoice> _filtered = [];
  bool _loading = true;
  String _search = '';
  String _filterStatus = 'all';
  BillingCurrency _currencyFilter = BillingCurrency.syp;
  Map<String, dynamic> _stats = {};
  late AnimationController _animController;

  // ─── Colors ───
  static const Color _bgDark = BillingTheme.bgDark;
  static const Color _surfaceDark = BillingTheme.surfaceDark;
  static const Color _glassWhite = BillingTheme.glassWhite;
  static const Color _primaryPurple = BillingTheme.primary;
  static const Color _accentEmerald = BillingTheme.paid;
  static const Color _accentAmber = BillingTheme.partial;
  static const Color _accentRose = BillingTheme.overdue;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _loadData();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════
  // DATA LOADING
  // ═══════════════════════════════════════════════════════════
  Future<void> _loadData() async {
    try {
      final user = ref.read(authStateProvider).valueOrNull;
      if (user == null) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final authService = ref.read(authServiceProvider);
      final doctorId =
          await authService.doctorQueryId(user.authId, user.doctorId);
      final client = Supabase.instance.client;

      final [invData, patData] = await Future.wait([
        client
            .from('invoices')
            .select(
                'id, invoice_number, amount_syp, amount_usd, paid_syp, paid_usd, status, created_at, due_date, notes, patient_id, doctor_id, patients(id, first_name, last_name, phone, email)')
            .eq('doctor_id', doctorId)
            .order('created_at', ascending: false),
        client.from('patients').select('*').eq('doctor_id', doctorId),
      ]);

      if (mounted) {
        _invoices = List<Map<String, dynamic>>.from(invData)
            .map(Invoice.fromMap)
            .toList();
        _patients = List<Map<String, dynamic>>.from(patData);
        _calculateStats();
        _applyFilter();
        _loading = false;
        setState(() {});
        _animController.forward();
      }
    } catch (e, stackTrace) {
      debugPrint('Error loading billing: $e\n$stackTrace');
      if (mounted) setState(() => _loading = false);
    }
  }

  void _calculateStats() {
    int overdueCount = 0;
    for (final inv in _invoices) {
      if (inv.isOverdue) overdueCount++;
    }

    final sypTotal = _invoices.fold(0.0, (s, i) => s + i.amountSyp);
    final sypPaidTotal = _invoices.fold(0.0, (s, i) => s + i.paidSyp);
    final usdTotal = _invoices.fold(0.0, (s, i) => s + i.amountUsd);
    final usdPaidTotal = _invoices.fold(0.0, (s, i) => s + i.paidUsd);

    _stats = {
      'totalCount': _invoices.length,
      'overdueCount': overdueCount,
      'sypRevenue': sypPaidTotal,
      'sypPending': sypTotal - sypPaidTotal,
      'sypTotal': sypTotal,
      'usdRevenue': usdPaidTotal,
      'usdPending': usdTotal - usdPaidTotal,
      'usdTotal': usdTotal,
      'collectionRateSyp': sypTotal > 0 ? (sypPaidTotal / sypTotal) : 0.0,
      'collectionRateUsd': usdTotal > 0 ? (usdPaidTotal / usdTotal) : 0.0,
    };
  }

  double get _activeCollectionRate => _currencyFilter == BillingCurrency.usd
      ? (_stats['collectionRateUsd'] as double? ?? 0.0)
      : (_stats['collectionRateSyp'] as double? ?? 0.0);

  void _applyFilter() {
    _filtered = _invoices.where((inv) {
      if (!inv.hasCurrency(_currencyFilter)) return false;

      final patientName = inv.patientDisplayName;
      final invoiceNumber = inv.displayNumber;
      final matchesSearch = _search.isEmpty ||
          patientName.toLowerCase().contains(_search.toLowerCase()) ||
          invoiceNumber.toLowerCase().contains(_search.toLowerCase());

      final status = inv.statusFor(_currencyFilter);
      final matchesStatus = switch (_filterStatus) {
        'all' => true,
        'overdue' => inv.isOverdue,
        _ => status.key == _filterStatus,
      };

      return matchesSearch && matchesStatus;
    }).toList();
  }

  void _onCurrencyChanged(BillingCurrency c) {
    setState(() {
      _currencyFilter = c;
      _applyFilter();
    });
  }

  // ═══════════════════════════════════════════════════════════
  // CREATE INVOICE — مرتبطة بالعملة النشطة
  // ═══════════════════════════════════════════════════════════
  void _showCreateInvoiceSheet() {
    if (_patients.isEmpty) {
      _showSnackBar('يجب إضافة مرضى أولاً قبل إنشاء فواتير!', _accentAmber);
      return;
    }

    final activeCurrency = _currencyFilter;
    final formKey = GlobalKey<FormState>();
    String? selectedPatientId = _patients.first['id']?.toString();
    final amountCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    bool saving = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => _buildBottomSheetWrapper(
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSheetHeader(
                    icon: Icons.add_card_rounded,
                    title: 'فاتورة جديدة — ${activeCurrency.fullLabel}',
                    color: activeCurrency.accent,
                  ),
                  const SizedBox(height: 24),
                  _buildDropdown(
                    value: selectedPatientId,
                    label: 'المريض',
                    icon: Icons.person_outline,
                    items: _patients.map((p) {
                      final name =
                          '${p['first_name'] ?? ''} ${p['last_name'] ?? ''}'
                              .trim();
                      return DropdownMenuItem<String>(
                          value: p['id']?.toString(),
                          child: Text(name.isNotEmpty ? name : 'مريض'));
                    }).toList(),
                    onChanged: (v) =>
                        setModalState(() => selectedPatientId = v),
                  ),
                  const SizedBox(height: 16),
                  InfoBanner(
                    text:
                        'سيتم إصدار الفاتورة بـ ${activeCurrency.fullLabel} مباشرة',
                    color: activeCurrency.accent,
                    icon: Icons.lightbulb_outline,
                  ),
                  const SizedBox(height: 16),
                  CurrencyAmountField(
                    controller: amountCtrl,
                    currency: activeCurrency,
                    label: 'المبلغ بـ ${activeCurrency.fullLabel}',
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                      controller: notesCtrl,
                      label: 'ملاحظات / بيانات العلاج',
                      icon: Icons.notes,
                      maxLines: 2),
                  const SizedBox(height: 24),
                  _buildGradientButton(
                    label: 'حفظ الفاتورة',
                    loading: saving,
                    onPressed: () async {
                      if (!formKey.currentState!.validate() ||
                          selectedPatientId == null) {
                        if (selectedPatientId == null)
                          _showSnackBar('اختر مريضاً', _accentAmber);
                        return;
                      }
                      final amount = parseAmount(amountCtrl) ?? 0;
                      if (amount <= 0) {
                        _showSnackBar(
                            'أدخل مبلغاً صحيحاً بـ ${activeCurrency.fullLabel}',
                            _accentAmber);
                        return;
                      }

                      setModalState(() => saving = true);
                      try {
                        final user = ref.read(authStateProvider).valueOrNull!;
                        final authService = ref.read(authServiceProvider);
                        final doctorId = await authService.doctorQueryId(
                            user.authId, user.doctorId);

                        final now = DateTime.now();
                        final count = _invoices.length + 1;
                        final invNumber =
                            'INV-${DateFormat('yyyyMMdd').format(now)}-${count.toString().padLeft(3, '0')}';
                        final dueDate = now.add(const Duration(days: 30));

                        final insertData = <String, dynamic>{
                          'doctor_id': doctorId,
                          'patient_id': selectedPatientId,
                          'invoice_number': invNumber,
                          'status': 'unpaid',
                          'notes':
                              notesCtrl.text.isEmpty ? null : notesCtrl.text,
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
                        // يصبح غير ضروري - إن لم تطبقه بعد، يمنع الخطأ.
                        insertData['total_amount'] = amount;

                        await Supabase.instance.client
                            .from('invoices')
                            .insert(insertData);

                        if (ctx.mounted) Navigator.pop(ctx);
                        _loadData();
                        _showSnackBar(
                            'تم إنشاء الفاتورة بـ ${activeCurrency.fullLabel} بنجاح',
                            _accentEmerald);
                      } catch (e) {
                        setModalState(() => saving = false);
                        if (ctx.mounted)
                          _showSnackBar('فشل الحفظ: $e', _accentRose);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // RECORD PAYMENT
  // ═══════════════════════════════════════════════════════════
  void _showRecordPaymentSheet(Invoice inv) {
    final sypCtrl = TextEditingController();
    final usdCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => _buildBottomSheetWrapper(
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSheetHeader(
                      icon: Icons.payments_rounded,
                      title: 'تسجيل دفعة',
                      color: _accentEmerald),
                  const SizedBox(height: 20),
                  if (inv.hasSyp) ...[
                    InfoBanner(
                        text:
                            'متبقي بالليرة: ${formatMoneySmart(inv.remainingSyp, BillingCurrency.syp)}',
                        color: BillingCurrency.syp.accent),
                    const SizedBox(height: 10),
                    CurrencyAmountField(
                        controller: sypCtrl,
                        currency: BillingCurrency.syp,
                        label: 'دفعة بالليرة (اختياري)',
                        autofocus: true),
                    const SizedBox(height: 14),
                  ],
                  if (inv.hasUsd) ...[
                    InfoBanner(
                        text:
                            'متبقي بالدولار: ${formatMoneySmart(inv.remainingUsd, BillingCurrency.usd)}',
                        color: BillingCurrency.usd.accent),
                    const SizedBox(height: 10),
                    CurrencyAmountField(
                        controller: usdCtrl,
                        currency: BillingCurrency.usd,
                        label: 'دفعة بالدولار (اختياري)'),
                  ],
                  const SizedBox(height: 24),
                  _buildGradientButton(
                    label: 'تأكيد الدفعة',
                    loading: saving,
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      final sypPay = parseAmount(sypCtrl) ?? 0;
                      final usdPay = parseAmount(usdCtrl) ?? 0;
                      if (sypPay <= 0 && usdPay <= 0) {
                        _showSnackBar('أدخل قيمة دفعة بعملة واحدة على الأقل',
                            _accentAmber);
                        return;
                      }
                      if (sypPay > inv.remainingSyp) {
                        _showSnackBar(
                            'المبلغ بالليرة أكبر من المتبقي', _accentRose);
                        return;
                      }
                      if (usdPay > inv.remainingUsd) {
                        _showSnackBar(
                            'المبلغ بالدولار أكبر من المتبقي', _accentRose);
                        return;
                      }

                      setModalState(() => saving = true);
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
                          'patient_id': inv.patientId,
                          'invoice_id': inv.id,
                          'amount_syp': sypPay,
                          'amount_usd': usdPay,
                          'created_at': DateTime.now().toIso8601String(),
                        });

                        if (ctx.mounted) Navigator.pop(ctx);
                        _loadData();
                        _showSnackBar('تم تسجيل الدفعة بنجاح', _accentEmerald);
                      } catch (e) {
                        setModalState(() => saving = false);
                        if (ctx.mounted)
                          _showSnackBar('فشل تسجيل الدفعة: $e', _accentRose);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // EXPORT SYSTEM
  // ═══════════════════════════════════════════════════════════
  Future<pw.Document> _buildPdfDocument() async {
    pw.Font? arabicFont;
    try {
      final fontData =
          await rootBundle.load('assets/fonts/NotoSansArabic-Regular.ttf');
      arabicFont = pw.Font.ttf(fontData);
    } catch (_) {}

    final pdf = pw.Document();
    final now = DateTime.now();
    final dateStr = DateFormat('yyyy/MM/dd', 'ar').format(now);
    final c = _currencyFilter;

    double pdfTotal = 0, pdfPaid = 0;
    for (final inv in _filtered) {
      pdfTotal += inv.amountFor(c);
      pdfPaid += inv.paidFor(c);
    }

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('DentalCare Clinic',
                    style: pw.TextStyle(
                        font: arabicFont,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold)),
                pw.Text(dateStr,
                    style: pw.TextStyle(
                        font: arabicFont,
                        fontSize: 11,
                        color: PdfColor.fromHex('#64748B'))),
              ],
            ),
            pw.SizedBox(height: 6),
            pw.Text('كشف حساب الفواتير — عملة ${c.fullLabel}',
                style: pw.TextStyle(
                    font: arabicFont,
                    fontSize: 13,
                    color: PdfColor.fromHex('#475569'))),
            pw.SizedBox(height: 20),
            pw.Table(
              border: pw.TableBorder.all(
                  color: PdfColor.fromHex('#E2E8F0'), width: 0.5),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.2),
                1: pw.FlexColumnWidth(1.4),
                2: pw.FlexColumnWidth(1.2),
                3: pw.FlexColumnWidth(1.2),
                4: pw.FlexColumnWidth(1.2),
                5: pw.FlexColumnWidth(1.2),
                6: pw.FlexColumnWidth(1.2),
              },
              children: [
                pw.TableRow(
                  decoration:
                      pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
                  children: [
                    _pdfCell('المريض', font: arabicFont, bold: true),
                    _pdfCell('رقم الفاتورة', font: arabicFont, bold: true),
                    _pdfCell('التاريخ', font: arabicFont, bold: true),
                    _pdfCell('الإجمالي', font: arabicFont, bold: true),
                    _pdfCell('المدفوع', font: arabicFont, bold: true),
                    _pdfCell('المتبقي', font: arabicFont, bold: true),
                    _pdfCell('الحالة', font: arabicFont, bold: true),
                  ],
                ),
                ..._filtered.map((inv) {
                  final created = formatBillingDate(inv.createdAt);
                  final status = inv.statusFor(c);
                  return pw.TableRow(children: [
                    _pdfCell(inv.patientDisplayName, font: arabicFont),
                    _pdfCell(inv.displayNumber, font: arabicFont),
                    _pdfCell(created, font: arabicFont),
                    _pdfCell(formatRawNumber(inv.amountFor(c)),
                        font: arabicFont),
                    _pdfCell(formatRawNumber(inv.paidFor(c)), font: arabicFont),
                    _pdfCell(formatRawNumber(inv.remainingFor(c)),
                        font: arabicFont),
                    _pdfCell(status.label, font: arabicFont),
                  ]);
                }),
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F8F9FC'),
                  borderRadius: pw.BorderRadius.circular(8)),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                children: [
                  _pdfTotalItem('إجمالي الفواتير',
                      formatMoneySmart(pdfTotal, c), arabicFont),
                  _pdfTotalItem('إجمالي المدفوع', formatMoneySmart(pdfPaid, c),
                      arabicFont),
                  _pdfTotalItem('إجمالي المتبقي',
                      formatMoneySmart(pdfTotal - pdfPaid, c), arabicFont),
                ],
              ),
            ),
            pw.Spacer(),
            pw.Center(
              child: pw.Text('DentalCare Clinic - Unified Billing & Finance',
                  style: pw.TextStyle(
                      fontSize: 10, color: PdfColor.fromHex('#94A3B8'))),
            ),
          ],
        ),
      ),
    );
    return pdf;
  }

  pw.Widget _pdfCell(String text, {pw.Font? font, bool bold = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.all(6),
        child: pw.Text(text,
            style: pw.TextStyle(
                font: font,
                fontSize: 9,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal),
            textAlign: pw.TextAlign.center),
      );

  pw.Widget _pdfTotalItem(String label, String value, pw.Font? font) =>
      pw.Column(children: [
        pw.Text(value,
            style: pw.TextStyle(
                font: font, fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text(label,
            style: pw.TextStyle(
                font: font, fontSize: 9, color: PdfColor.fromHex('#64748B'))),
      ]);

  Future<void> _saveAndShareFile(
      {required Uint8List bytes,
      required String fileName,
      required String shareText}) async {
    if (kIsWeb) {
      final xfile = XFile.fromData(bytes,
          name: fileName,
          mimeType: fileName.endsWith('.pdf') ? 'application/pdf' : 'text/csv');
      await Share.shareXFiles([xfile], text: shareText);
    } else {
      Directory? dir;
      try {
        dir = await getTemporaryDirectory();
      } catch (_) {
        dir = Directory.systemTemp;
      }
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path)], text: shareText);
    }
  }

  Future<void> exportPDF() async {
    try {
      final pdf = await _buildPdfDocument();
      final bytes = await pdf.save();
      await _saveAndShareFile(
          bytes: bytes,
          fileName: 'invoices_${DateTime.now().millisecondsSinceEpoch}.pdf',
          shareText: 'كشف حساب الفواتير والمالية - DentalCare');
    } catch (e) {
      _showSnackBar('فشل تصدير PDF: $e', _accentRose);
    }
  }

  Future<void> exportExcel() async {
    try {
      final c = _currencyFilter;
      final buffer = StringBuffer();
      buffer.writeCharCode(0xFEFF);
      buffer.writeln(
          'المريض,رقم الفاتورة,التاريخ,العملة,الإجمالي,المدفوع,المتبقي,الحالة,ملاحظات');

      double totalAll = 0, paidAll = 0;
      for (final inv in _filtered) {
        final created = formatBillingDate(inv.createdAt);
        final status = inv.statusFor(c).label;
        final notes = (inv.notes ?? '').replaceAll(',', ' ');
        totalAll += inv.amountFor(c);
        paidAll += inv.paidFor(c);
        buffer.writeln(
            '${inv.patientDisplayName},${inv.displayNumber},$created,${c.code},${formatRawNumber(inv.amountFor(c))},${formatRawNumber(inv.paidFor(c))},${formatRawNumber(inv.remainingFor(c))},$status,$notes');
      }

      buffer.writeln();
      buffer.writeln(
          'الإجمالي,,,,${formatRawNumber(totalAll)},${formatRawNumber(paidAll)},${formatRawNumber(totalAll - paidAll)},,');

      final bytes = Uint8List.fromList(utf8.encode(buffer.toString()));
      await _saveAndShareFile(
          bytes: bytes,
          fileName: 'invoices_${DateTime.now().millisecondsSinceEpoch}.csv',
          shareText: 'كشف حساب الفواتير - CSV');
    } catch (e) {
      _showSnackBar('فشل تصدير CSV: $e', _accentRose);
    }
  }

  Future<void> printInvoices() async {
    final pdf = await _buildPdfDocument();
    await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save());
  }

  void showExportOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _buildBottomSheetWrapper(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSheetHeader(
                icon: Icons.file_download_outlined, title: 'تصدير الفواتير'),
            const SizedBox(height: 8),
            Text(
                '${_filtered.length} فاتورة (${_currencyFilter.fullLabel}) جاهزة للتصدير',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14, color: Colors.white.withOpacity(0.5))),
            const SizedBox(height: 24),
            _buildExportOption(
              icon: Icons.picture_as_pdf_outlined,
              title: 'تصدير PDF',
              subtitle: kIsWeb
                  ? 'تحميل PDF مباشرة (Web)'
                  : 'ملف PDF احترافي مع الترويسة والإجماليات',
              color: const Color(0xFFEF4444),
              onTap: () {
                Navigator.pop(ctx);
                exportPDF();
              },
            ),
            const SizedBox(height: 12),
            _buildExportOption(
              icon: Icons.table_chart_outlined,
              title: 'تصدير CSV',
              subtitle: kIsWeb
                  ? 'تحميل CSV مباشرة (Web)'
                  : 'ملف CSV يفتح مباشرة بـ Excel',
              color: const Color(0xFF10B981),
              onTap: () {
                Navigator.pop(ctx);
                exportExcel();
              },
            ),
            if (!kIsWeb) ...[
              const SizedBox(height: 12),
              _buildExportOption(
                icon: Icons.print_outlined,
                title: 'طباعة',
                subtitle: 'طباعة مباشرة عبر أي طابعة متصلة',
                color: _primaryPurple,
                onTap: () {
                  Navigator.pop(ctx);
                  printInvoices();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // PATIENT COMMUNICATION
  // ═══════════════════════════════════════════════════════════
  String? _patientPhone(Map<String, dynamic>? patient) {
    final phone = patient?['phone']?.toString();
    return (phone != null && phone.isNotEmpty) ? phone : null;
  }

  String? _patientEmail(Map<String, dynamic>? patient) {
    final email = patient?['email']?.toString();
    return (email != null && email.isNotEmpty) ? email : null;
  }

  String _clinicName() =>
      ref.read(authStateProvider).valueOrNull?.clinicName ?? 'العيادة';

  Future<void> _sendInvoiceToPatient(Invoice invoice,
      {bool paymentReminder = false}) async {
    final patient = invoice.patient;
    final patientNameRaw = invoice.patientDisplayName;
    final patientName =
        patientNameRaw == 'مريض غير معروف' ? 'عميلنا الكريم' : patientNameRaw;
    final c = invoice.hasCurrency(_currencyFilter)
        ? _currencyFilter
        : (invoice.hasSyp ? BillingCurrency.syp : BillingCurrency.usd);

    final totalAmount = invoice.amountFor(c);
    final paidAmount = invoice.paidFor(c);
    final remaining = invoice.remainingFor(c);
    final invoiceNumber = invoice.displayNumber;
    final dueDate = invoice.dueDate != null
        ? DateFormat('yyyy/MM/dd', 'ar').format(invoice.dueDate!)
        : null;
    final clinic = _clinicName();

    final message = paymentReminder
        ? ClinicMessageTemplates.paymentReminder(
            patientName: patientName,
            invoiceNumber: invoiceNumber,
            remaining: remaining,
            currencySymbol: c.symbol,
            clinicName: clinic,
            dueDate: dueDate)
        : ClinicMessageTemplates.invoiceNotification(
            patientName: patientName,
            invoiceNumber: invoiceNumber,
            totalAmount: totalAmount,
            paidAmount: paidAmount,
            remaining: remaining,
            currencySymbol: c.symbol,
            clinicName: clinic,
            dueDate: dueDate);

    await showCommunicationBottomSheet(
      context,
      title: paymentReminder ? 'تذكير بالدفع' : 'إرسال الفاتورة',
      message: message,
      phone: _patientPhone(patient),
      email: _patientEmail(patient),
      emailSubject: paymentReminder
          ? 'تذكير دفع - $clinic'
          : 'فاتورة $invoiceNumber - $clinic',
    );
  }

  // ═══════════════════════════════════════════════════════════
  // INVOICE DETAILS — مع ربط ICD-10/CDT
  // ═══════════════════════════════════════════════════════════
  void showInvoiceDetails(Invoice invoice) {
    final notes = invoice.notes ?? '';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _buildBottomSheetWrapper(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                textDirection: ui.TextDirection.rtl,
                children: [
                  Text('تفاصيل الفاتورة',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white.withOpacity(0.9))),
                  const Spacer(),
                  StatusPill(status: invoice.status),
                ],
              ),
              const SizedBox(height: 24),
              _buildDetailRow('رقم الفاتورة', invoice.displayNumber),
              _buildDetailRow('المريض', invoice.patientDisplayName),
              _buildDetailRow(
                  'تاريخ الإنشاء', formatBillingDate(invoice.createdAt)),
              if (invoice.dueDate != null)
                _buildDetailRow(
                    'تاريخ الاستحقاق', formatBillingDate(invoice.dueDate)),
              if (notes.isNotEmpty) _buildDetailRow('ملاحظات', notes),
              const Divider(height: 32, color: Colors.white12),
              if (invoice.hasSyp) ...[
                Text('ل.س — ليرة سورية',
                    style: TextStyle(
                        color: BillingCurrency.syp.accent,
                        fontWeight: FontWeight.bold,
                        fontSize: 13)),
                _buildDetailRow('الإجمالي',
                    formatMoneySmart(invoice.amountSyp, BillingCurrency.syp),
                    isAmount: true, color: Colors.white),
                _buildDetailRow('المدفوع',
                    formatMoneySmart(invoice.paidSyp, BillingCurrency.syp),
                    isAmount: true, color: _accentEmerald),
                _buildDetailRow('المتبقي',
                    formatMoneySmart(invoice.remainingSyp, BillingCurrency.syp),
                    isAmount: true,
                    color: invoice.remainingSyp > 0
                        ? _accentRose
                        : _accentEmerald),
                const SizedBox(height: 12),
              ],
              if (invoice.hasUsd) ...[
                Text(r'$ — دولار أمريكي',
                    style: TextStyle(
                        color: BillingCurrency.usd.accent,
                        fontWeight: FontWeight.bold,
                        fontSize: 13)),
                _buildDetailRow('الإجمالي',
                    formatMoneySmart(invoice.amountUsd, BillingCurrency.usd),
                    isAmount: true, color: Colors.white),
                _buildDetailRow('المدفوع',
                    formatMoneySmart(invoice.paidUsd, BillingCurrency.usd),
                    isAmount: true, color: _accentEmerald),
                _buildDetailRow('المتبقي',
                    formatMoneySmart(invoice.remainingUsd, BillingCurrency.usd),
                    isAmount: true,
                    color: invoice.remainingUsd > 0
                        ? _accentRose
                        : _accentEmerald),
              ],
              const SizedBox(height: 20),

              // ═══════════════════════════════════════════════════
              // ✅ ICD-10/CDT SECTION — ربط أكواد التأمين
              // ═══════════════════════════════════════════════════
              const Divider(height: 32, color: Colors.white12),
              Row(
                textDirection: ui.TextDirection.rtl,
                children: [
                  Icon(Icons.medical_information,
                      color: const Color(0xFF2563EB), size: 20),
                  const SizedBox(width: 8),
                  Text('أكواد التأمين الطبي (CDT)',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white.withOpacity(0.9))),
                ],
              ),
              const SizedBox(height: 12),

              // زر إضافة أكواد CDT
              SizedBox(
                width: double.infinity,
                child: _buildActionButton(
                  icon: Icons.add_circle_outline,
                  label: 'إضافة أكواد CDT للفاتورة',
                  color: const Color(0xFF2563EB),
                  onTap: () async {
                    final connector = IcdCdtInvoiceConnector(
                      patientId: invoice.patientId,
                      invoiceId: invoice.id,
                    );
                    final unbilled = await connector.getUnbilledCdtItems();
                    if (unbilled.isEmpty) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                            content: Text('لا يوجد أكواد CDT غير مفوترة'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                      }
                      return;
                    }
                    await connector.linkToInvoice(invoice.id);
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content: Text('تم ربط أكواد CDT بالفاتورة بنجاح'),
                          backgroundColor: Color(0xFF10B981),
                        ),
                      );
                      Navigator.pop(ctx);
                      _loadData();
                    }
                  },
                ),
              ),
              const SizedBox(height: 12),

              // عرض بنود CDT المرتبطة
              FutureBuilder<List<Map<String, dynamic>>>(
                future: IcdCdtInvoiceConnector(
                  patientId: invoice.patientId,
                  invoiceId: invoice.id,
                ).getUnbilledCdtItems(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _bgDark.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: Colors.white.withOpacity(0.04)),
                      ),
                      child: Text(
                        'لا توجد أكواد CDT مرتبطة',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.4),
                          fontSize: 13,
                        ),
                      ),
                    );
                  }
                  final lines = IcdCdtInvoiceConnector(
                    patientId: invoice.patientId,
                    invoiceId: invoice.id,
                  ).buildInvoiceLines(snapshot.data!);
                  return InvoiceCdtLines(lines: lines, isDark: true);
                },
              ),
              const SizedBox(height: 20),

              Row(
                textDirection: ui.TextDirection.rtl,
                children: [
                  if (!invoice.isFullyPaid)
                    _buildActionButton(
                      icon: Icons.payments_rounded,
                      label: 'تسجيل دفعة',
                      color: _accentEmerald,
                      onTap: () {
                        Navigator.pop(ctx);
                        _showRecordPaymentSheet(invoice);
                      },
                    ),
                  if (_patientPhone(invoice.patient) != null ||
                      _patientEmail(invoice.patient) != null) ...[
                    const SizedBox(width: 10),
                    _buildActionButton(
                      icon: Icons.send_rounded,
                      label: 'إرسال الفاتورة',
                      color: _primaryPurple,
                      onTap: () {
                        Navigator.pop(ctx);
                        _sendInvoiceToPatient(invoice);
                      },
                    ),
                  ],
                ],
              ),
              if (!invoice.isFullyPaid &&
                  (_patientPhone(invoice.patient) != null ||
                      _patientEmail(invoice.patient) != null)) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: _buildActionButton(
                    icon: Icons.notifications_active_outlined,
                    label: 'تذكير دفع',
                    color: _accentRose,
                    onTap: () {
                      Navigator.pop(ctx);
                      _sendInvoiceToPatient(invoice, paymentReminder: true);
                    },
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryPurple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('إغلاق',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // REUSABLE UI COMPONENTS
  // ═══════════════════════════════════════════════════════════
  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(message),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating),
    );
  }

  Widget _buildBottomSheetWrapper({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: _surfaceDark,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border.all(color: _glassWhite),
      ),
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          top: 24,
          left: 24,
          right: 24),
      child: SafeArea(
          child: Directionality(
              textDirection: ui.TextDirection.rtl, child: child)),
    );
  }

  Widget _buildSheetHeader(
      {required IconData icon, required String title, Color? color}) {
    return Column(
      children: [
        Center(
            child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.24),
                    borderRadius: BorderRadius.circular(2)))),
        const SizedBox(height: 20),
        Row(
          children: [
            Icon(icon, color: color ?? _accentEmerald, size: 28),
            const SizedBox(width: 12),
            Text(title,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white)),
          ],
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      maxLines: maxLines,
      textAlign: TextAlign.right,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
        prefixIcon: Icon(icon, color: _accentEmerald, size: 20),
        filled: true,
        fillColor: _bgDark,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.white.withOpacity(0.05))),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _accentEmerald, width: 1.5)),
      ),
    );
  }

  Widget _buildDropdown({
    required String? value,
    required String label,
    required IconData icon,
    required List<DropdownMenuItem<String>> items,
    required Function(String?) onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      dropdownColor: _bgDark,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white70),
        prefixIcon: Icon(icon, color: _accentEmerald),
        filled: true,
        fillColor: _bgDark,
        contentPadding:
            const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.white.withOpacity(0.05))),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _accentEmerald, width: 1.5)),
      ),
      items: items,
      onChanged: onChanged,
    );
  }

  Widget _buildGradientButton(
      {required String label,
      required bool loading,
      required VoidCallback onPressed}) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: const LinearGradient(
            colors: [_accentEmerald, Color(0xFF059669)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        boxShadow: [
          BoxShadow(
              color: _accentEmerald.withOpacity(0.25),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        onPressed: loading ? null : onPressed,
        child: loading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2.5))
            : Text(label,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white)),
      ),
    );
  }

  Widget _buildExportOption(
      {required IconData icon,
      required String title,
      required String subtitle,
      required Color color,
      required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withOpacity(0.25))),
        child: Row(
          textDirection: ui.TextDirection.rtl,
          children: [
            Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 24)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: 13, color: Colors.white.withOpacity(0.5))),
                ],
              ),
            ),
            Icon(Icons.arrow_back_ios_rounded,
                color: Colors.white.withOpacity(0.3), size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value,
      {bool isAmount = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        textDirection: ui.TextDirection.rtl,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 14, color: Colors.white.withOpacity(0.5))),
          const Spacer(),
          Text(value,
              style: TextStyle(
                  fontSize: isAmount ? 16 : 14,
                  fontWeight: isAmount ? FontWeight.bold : FontWeight.w600,
                  color: color ?? Colors.white.withOpacity(0.9))),
        ],
      ),
    );
  }

  Widget _buildActionButton(
      {required IconData icon,
      required String label,
      required Color color,
      required VoidCallback onTap}) {
    return Expanded(
      child: Material(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(height: 6),
                Text(label,
                    style: TextStyle(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // MAIN BUILD
  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDark,
      body: RefreshIndicator(
        onRefresh: _loadData,
        color: _accentEmerald,
        backgroundColor: _surfaceDark,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            _buildSliverAppBar(),
            _buildFilterSection(),
            _buildInvoiceList(),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateInvoiceSheet,
        backgroundColor: _accentEmerald,
        foregroundColor: Colors.white,
        elevation: 8,
        icon: const Icon(Icons.add),
        label: const Text('فاتورة جديدة',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 380,
      floating: true,
      pinned: true,
      elevation: 0,
      backgroundColor: _bgDark,
      centerTitle: true,
      title: const Text('الفواتير والمالية',
          style: TextStyle(
              fontWeight: FontWeight.w700, fontSize: 17, color: Colors.white)),
      leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white),
          onPressed: () => context.go('/')),
      actions: [
        IconButton(
            icon: const Icon(Icons.file_download_outlined, color: Colors.white),
            onPressed: showExportOptions),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(gradient: BillingTheme.bgGradient),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
              child: Column(
                children: [
                  const Text('نظرة عامة على الفواتير',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: Colors.white70)),
                  const SizedBox(height: 16),
                  Row(
                    textDirection: ui.TextDirection.rtl,
                    children: [
                      _buildGlassStatCard('الفواتير', '${_stats['totalCount']}',
                          Icons.receipt_long_rounded, _primaryPurple),
                      const SizedBox(width: 10),
                      _buildGlassStatCard(
                          'التحصيل',
                          '${(_activeCollectionRate * 100).toInt()}%',
                          Icons.payments_rounded,
                          _accentEmerald),
                      const SizedBox(width: 10),
                      _buildGlassStatCard('متأخر', '${_stats['overdueCount']}',
                          Icons.warning_rounded, _accentRose),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    textDirection: ui.TextDirection.rtl,
                    children: [
                      Expanded(
                        child: _buildWalletCard(
                          title: 'الليرة السورية',
                          revenue: _stats['sypRevenue'] ?? 0.0,
                          pending: _stats['sypPending'] ?? 0.0,
                          currency: BillingCurrency.syp,
                          gradient: const [
                            Color(0xFF065F46),
                            Color(0xFF047857)
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildWalletCard(
                          title: 'الدولار الأمريكي',
                          revenue: _stats['usdRevenue'] ?? 0.0,
                          pending: _stats['usdPending'] ?? 0.0,
                          currency: BillingCurrency.usd,
                          gradient: const [
                            Color(0xFF92400E),
                            Color(0xFFB45309)
                          ],
                        ),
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

  Widget _buildFilterSection() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Column(
          children: [
            CurrencyFilterToggle(
                value: _currencyFilter,
                onChanged: _onCurrencyChanged,
                margin: EdgeInsets.zero),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                  color: _surfaceDark,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.06))),
              child: TextField(
                textAlign: TextAlign.right,
                textDirection: ui.TextDirection.rtl,
                style: const TextStyle(color: Colors.white),
                onChanged: (v) => setState(() {
                  _search = v;
                  _applyFilter();
                }),
                decoration: InputDecoration(
                  prefixIcon:
                      const Icon(Icons.search, color: Color(0xFF94A3B8)),
                  hintText: 'ابحث برقم الفاتورة أو اسم المريض...',
                  hintStyle: TextStyle(
                      color: Colors.white.withOpacity(0.3), fontSize: 14),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Row(
                textDirection: ui.TextDirection.rtl,
                children: [
                  _buildFilterChip('all', 'الكل'),
                  const SizedBox(width: 8),
                  _buildFilterChip('paid', 'مدفوع'),
                  const SizedBox(width: 8),
                  _buildFilterChip('partial', 'جزئي'),
                  const SizedBox(width: 8),
                  _buildFilterChip('unpaid', 'غير مدفوع'),
                  const SizedBox(width: 8),
                  _buildFilterChip('overdue', 'متأخر'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvoiceList() {
    if (_loading) {
      return SliverFillRemaining(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(
                  color: _accentEmerald, strokeWidth: 2),
              const SizedBox(height: 16),
              Text('جاري تحميل البيانات المالية...',
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.5), fontSize: 14)),
            ],
          ),
        ),
      );
    }

    if (_filtered.isEmpty) {
      return SliverFillRemaining(
        child: BillingEmptyState(
          title: 'لا توجد فواتير',
          subtitle: 'جرب تغيير الفلتر، أو بدّل العملة، أو أنشئ فاتورة جديدة',
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
            (context, index) => _buildInvoiceCard(_filtered[index], index),
            childCount: _filtered.length),
      ),
    );
  }

  Widget _buildGlassStatCard(
      String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withOpacity(0.12)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                    color: color.withOpacity(0.18), shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 20)),
            const SizedBox(height: 10),
            Text(value,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
            const SizedBox(height: 3),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withOpacity(0.6),
                    fontWeight: FontWeight.w500),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _buildWalletCard(
      {required String title,
      required double revenue,
      required double pending,
      required BillingCurrency currency,
      required List<Color> gradient}) {
    final isActive = currency == _currencyFilter;
    return GestureDetector(
      onTap: () => _onCurrencyChanged(currency),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
              colors: gradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(16),
          border: isActive
              ? Border.all(color: Colors.white.withOpacity(0.6), width: 1.5)
              : null,
          boxShadow: [
            BoxShadow(
                color: gradient[0].withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('مقبوض',
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.7),
                              fontSize: 10)),
                      const SizedBox(height: 2),
                      Text(formatMoneySmart(revenue, currency),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('معلق',
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.7),
                              fontSize: 10)),
                      const SizedBox(height: 2),
                      Text(formatMoneySmart(pending, currency),
                          style: TextStyle(
                              color: pending > 0
                                  ? Colors.red.shade200
                                  : Colors.white.withOpacity(0.5),
                              fontSize: 14,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _filterStatus == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected)
          setState(() {
            _filterStatus = value;
            _applyFilter();
          });
      },
      selectedColor: _primaryPurple.withOpacity(0.25),
      backgroundColor: _surfaceDark,
      labelStyle: TextStyle(
          color: isSelected ? _primaryPurple : Colors.white.withOpacity(0.6),
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          fontSize: 12),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
              color: isSelected
                  ? _primaryPurple.withOpacity(0.5)
                  : Colors.white.withOpacity(0.08))),
    );
  }

  Widget _buildInvoiceCard(Invoice invoice, int index) {
    final c = _currencyFilter;
    final status = invoice.statusFor(c);
    final progress = invoice.amountFor(c) > 0
        ? (invoice.paidFor(c) / invoice.amountFor(c)).clamp(0.0, 1.0)
        : 0.0;
    final otherCurrency =
        c == BillingCurrency.syp ? BillingCurrency.usd : BillingCurrency.syp;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 300 + (index * 50).clamp(0, 500)),
      curve: Curves.easeOutCubic,
      builder: (context, animation, child) => Opacity(
        opacity: animation,
        child: Transform.translate(
          offset: Offset(0, 20 * (1 - animation)),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: _surfaceDark,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.05)),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 4))
              ],
            ),
            child: InkWell(
              onTap: () => showInvoiceDetails(invoice),
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      textDirection: ui.TextDirection.rtl,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                              color: _primaryPurple.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: _primaryPurple.withOpacity(0.3))),
                          child: Text(invoice.displayNumber,
                              style: const TextStyle(
                                  color: _primaryPurple,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(width: 8),
                        if (invoice.hasCurrency(otherCurrency))
                          OtherCurrencyHint(
                              other: otherCurrency,
                              amount: invoice.amountFor(otherCurrency)),
                        const Spacer(),
                        StatusPill(status: status),
                        if (_patientPhone(invoice.patient) != null ||
                            _patientEmail(invoice.patient) != null) ...[
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => _sendInvoiceToPatient(invoice),
                            child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                    color: _accentEmerald.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(8)),
                                child: const Icon(Icons.send_rounded,
                                    color: _accentEmerald, size: 16)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      textDirection: ui.TextDirection.rtl,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [
                                _primaryPurple.withOpacity(0.3),
                                const Color(0xFF8B5CF6).withOpacity(0.1)
                              ]),
                              shape: BoxShape.circle),
                          child: Center(
                              child: Text(
                                  invoice.patientDisplayName.isNotEmpty
                                      ? invoice.patientDisplayName[0]
                                      : 'م',
                                  style: const TextStyle(
                                      color: _primaryPurple,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14))),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(invoice.patientDisplayName,
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white)),
                              const SizedBox(height: 2),
                              Text(formatBillingDate(invoice.createdAt),
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.white.withOpacity(0.4))),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      textDirection: ui.TextDirection.rtl,
                      children: [
                        Text('تقدم الدفع',
                            style: TextStyle(
                                fontSize: 11,
                                color: Colors.white.withOpacity(0.4),
                                fontWeight: FontWeight.w500)),
                        const Spacer(),
                        Text('${(progress * 100).toInt()}%',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: progress >= 1
                                    ? _accentEmerald
                                    : _primaryPurple)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: Colors.white.withOpacity(0.06),
                          valueColor: AlwaysStoppedAnimation<Color>(
                              progress >= 1 ? _accentEmerald : _primaryPurple)),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: _bgDark.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: Colors.white.withOpacity(0.04))),
                      child: Row(
                        textDirection: ui.TextDirection.rtl,
                        children: [
                          Expanded(
                              child: AmountColumn(
                                  label: 'الإجمالي',
                                  value: invoice.amountFor(c),
                                  currency: c,
                                  color: Colors.white.withOpacity(0.8))),
                          Container(
                              width: 1,
                              height: 30,
                              color: Colors.white.withOpacity(0.08)),
                          Expanded(
                              child: AmountColumn(
                                  label: 'المدفوع',
                                  value: invoice.paidFor(c),
                                  currency: c,
                                  color: _accentEmerald)),
                          Container(
                              width: 1,
                              height: 30,
                              color: Colors.white.withOpacity(0.08)),
                          Expanded(
                              child: AmountColumn(
                                  label: 'المتبقي',
                                  value: invoice.remainingFor(c),
                                  currency: c,
                                  color: invoice.remainingFor(c) > 0
                                      ? _accentRose
                                      : _accentEmerald)),
                        ],
                      ),
                    ),
                    if (!invoice.isFullyPaid) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton.icon(
                          onPressed: () => _showRecordPaymentSheet(invoice),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('تسجيل دفعة'),
                          style: TextButton.styleFrom(
                              foregroundColor: _accentEmerald,
                              backgroundColor: _accentEmerald.withOpacity(0.08),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10))),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
