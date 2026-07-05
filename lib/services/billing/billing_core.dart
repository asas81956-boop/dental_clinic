// ═══════════════════════════════════════════════════════════════════
// BILLING CORE — نموذج العملتين الموحّد (ل.س / $)
// ═══════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'dart:ui' as ui;
// ───────────────────────────────────────────────────────────────────
// العملة
// ───────────────────────────────────────────────────────────────────

enum BillingCurrency { syp, usd }

extension BillingCurrencyX on BillingCurrency {
  String get code => this == BillingCurrency.usd ? 'USD' : 'SYP';
  String get symbol => this == BillingCurrency.usd ? r'$' : 'ل.س';
  String get fullLabel =>
      this == BillingCurrency.usd ? 'دولار أمريكي' : 'ليرة سورية';
  String get shortLabel =>
      this == BillingCurrency.usd ? r'$ دولار' : 'ل.س سوري';
  IconData get icon => this == BillingCurrency.usd
      ? Icons.attach_money
      : Icons.currency_exchange;

  Color get accent => this == BillingCurrency.usd
      ? BillingTheme.usdGold
      : BillingTheme.sypGreen;

  static BillingCurrency fromCode(String? code) =>
      code == 'USD' ? BillingCurrency.usd : BillingCurrency.syp;
}

String formatMoney(num amount, BillingCurrency currency) {
  final formatter = NumberFormat('#,##0.00', 'en_US');
  return '${formatter.format(amount)} ${currency.symbol}';
}

String formatMoneySmart(num amount, BillingCurrency currency) {
  final isInteger = amount == amount.toInt();
  final formatter = NumberFormat(isInteger ? '#,##0' : '#,##0.00', 'en_US');
  return '${formatter.format(amount)} ${currency.symbol}';
}

String formatRawNumber(num amount) {
  final isInteger = amount == amount.toInt();
  return NumberFormat(isInteger ? '#,##0' : '#,##0.00', 'en_US').format(amount);
}

// ───────────────────────────────────────────────────────────────────
// هوية الألوان الموحّدة
// ───────────────────────────────────────────────────────────────────

class BillingTheme {
  BillingTheme._();

  static const Color bgDark = Color(0xFF0B0F1A);
  static const Color surfaceDark = Color(0xFF151B2E);
  static const Color cardDark = Color(0xFF1A2236);
  static const Color glassWhite = Color(0x14FFFFFF);

  static const Color primary = Color(0xFF6C5DD3);
  static const Color primaryLight = Color(0xFF8B7CF6);

  static const Color paid = Color(0xFF10B981);
  static const Color partial = Color(0xFFF59E0B);
  static const Color unpaid = Color(0xFFEF4444);
  static const Color overdue = Color(0xFFF43F5E);

  static const Color sypGreen = Color(0xFF10B981);
  static const Color usdGold = Color(0xFFF5B72E);

  static LinearGradient get bgGradient => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1E1B4B), Color(0xFF0F172A), Color(0xFF0B0F1A)],
      );
}

// ───────────────────────────────────────────────────────────────────
// حالة الفاتورة
// ───────────────────────────────────────────────────────────────────

enum InvoiceStatus { paid, partial, unpaid }

extension InvoiceStatusX on InvoiceStatus {
  String get key => switch (this) {
        InvoiceStatus.paid => 'paid',
        InvoiceStatus.partial => 'partial',
        InvoiceStatus.unpaid => 'unpaid',
      };

  String get label => switch (this) {
        InvoiceStatus.paid => 'مدفوعة بالكامل',
        InvoiceStatus.partial => 'مدفوعة جزئياً',
        InvoiceStatus.unpaid => 'غير مدفوعة',
      };

  Color get color => switch (this) {
        InvoiceStatus.paid => BillingTheme.paid,
        InvoiceStatus.partial => BillingTheme.partial,
        InvoiceStatus.unpaid => BillingTheme.unpaid,
      };

  IconData get icon => switch (this) {
        InvoiceStatus.paid => Icons.check_circle_rounded,
        InvoiceStatus.partial => Icons.timelapse_rounded,
        InvoiceStatus.unpaid => Icons.pending_rounded,
      };
}

// ───────────────────────────────────────────────────────────────────
// نموذج الفاتورة (بعملتين)
// ───────────────────────────────────────────────────────────────────

class Invoice {
  final String id;
  final String patientId;
  final String? doctorId;
  final String? invoiceNumber;
  final double amountSyp;
  final double amountUsd;
  final double paidSyp;
  final double paidUsd;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? dueDate;
  final Map<String, dynamic>? patient;
  final Map<String, dynamic> raw;

  const Invoice({
    required this.id,
    required this.patientId,
    this.doctorId,
    this.invoiceNumber,
    this.amountSyp = 0,
    this.amountUsd = 0,
    this.paidSyp = 0,
    this.paidUsd = 0,
    this.notes,
    this.createdAt,
    this.dueDate,
    this.patient,
    this.raw = const {},
  });

  factory Invoice.fromMap(Map<String, dynamic> map) {
    DateTime? parseDate(dynamic v) =>
        v == null ? null : DateTime.tryParse(v.toString());

    return Invoice(
      id: map['id'].toString(),
      patientId: map['patient_id']?.toString() ?? '',
      doctorId: map['doctor_id']?.toString(),
      invoiceNumber: map['invoice_number']?.toString(),
      amountSyp: (map['amount_syp'] ?? 0).toDouble(),
      amountUsd: (map['amount_usd'] ?? 0).toDouble(),
      paidSyp: (map['paid_syp'] ?? 0).toDouble(),
      paidUsd: (map['paid_usd'] ?? 0).toDouble(),
      notes: map['notes']?.toString(),
      createdAt: parseDate(map['created_at']),
      dueDate: parseDate(map['due_date']),
      patient: map['patients'] as Map<String, dynamic>?,
      raw: map,
    );
  }

  double get remainingSyp => amountSyp - paidSyp;
  double get remainingUsd => amountUsd - paidUsd;

  bool get hasSyp => amountSyp > 0.0001;
  bool get hasUsd => amountUsd > 0.0001;
  bool get isDualCurrency => hasSyp && hasUsd;

  bool get isFullyPaidSyp => !hasSyp || remainingSyp <= 0.0001;
  bool get isFullyPaidUsd => !hasUsd || remainingUsd <= 0.0001;
  bool get isFullyPaid =>
      (hasSyp || hasUsd) && isFullyPaidSyp && isFullyPaidUsd;
  bool get hasAnyPayment => paidSyp > 0.0001 || paidUsd > 0.0001;
  bool get isPartiallyPaid => hasAnyPayment && !isFullyPaid;

  InvoiceStatus get status => isFullyPaid
      ? InvoiceStatus.paid
      : (isPartiallyPaid ? InvoiceStatus.partial : InvoiceStatus.unpaid);

  InvoiceStatus statusFor(BillingCurrency c) {
    final remaining = remainingFor(c);
    final paid = paidFor(c);
    if (remaining <= 0.0001) return InvoiceStatus.paid;
    if (paid > 0.0001) return InvoiceStatus.partial;
    return InvoiceStatus.unpaid;
  }

  bool get isOverdue =>
      dueDate != null && !isFullyPaid && DateTime.now().isAfter(dueDate!);

  double amountFor(BillingCurrency c) =>
      c == BillingCurrency.usd ? amountUsd : amountSyp;
  double paidFor(BillingCurrency c) =>
      c == BillingCurrency.usd ? paidUsd : paidSyp;
  double remainingFor(BillingCurrency c) =>
      c == BillingCurrency.usd ? remainingUsd : remainingSyp;
  bool hasCurrency(BillingCurrency c) =>
      c == BillingCurrency.usd ? hasUsd : hasSyp;

  String get displayNumber =>
      invoiceNumber ?? '#${id.length <= 5 ? id : id.substring(0, 5)}';

  String get patientDisplayName {
    final p = patient;
    if (p == null) return 'مريض غير معروف';
    final name = '${p['first_name'] ?? ''} ${p['last_name'] ?? ''}'.trim();
    return name.isEmpty ? 'مريض غير معروف' : name;
  }
}

// ───────────────────────────────────────────────────────────────────
// نموذج الدفعة
// ───────────────────────────────────────────────────────────────────

class BillingPayment {
  final String id;
  final String patientId;
  final String invoiceId;
  final double amountSyp;
  final double amountUsd;
  final DateTime? createdAt;
  final Map<String, dynamic> raw;

  const BillingPayment({
    required this.id,
    required this.patientId,
    required this.invoiceId,
    this.amountSyp = 0,
    this.amountUsd = 0,
    this.createdAt,
    this.raw = const {},
  });

  factory BillingPayment.fromMap(Map<String, dynamic> map) {
    return BillingPayment(
      id: map['id'].toString(),
      patientId: map['patient_id']?.toString() ?? '',
      invoiceId: map['invoice_id']?.toString() ?? '',
      amountSyp: (map['amount_syp'] ?? 0).toDouble(),
      amountUsd: (map['amount_usd'] ?? 0).toDouble(),
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
      raw: map,
    );
  }
}

// ───────────────────────────────────────────────────────────────────
// تنسيق تاريخ
// ───────────────────────────────────────────────────────────────────

String formatBillingDate(DateTime? date) {
  if (date == null) return 'غير محدد';
  return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
}

// ═══════════════════════════════════════════════════════════════════
// Widgets مشتركة
// ═══════════════════════════════════════════════════════════════════

class CurrencyFilterToggle extends StatelessWidget {
  final BillingCurrency value;
  final ValueChanged<BillingCurrency> onChanged;
  final EdgeInsetsGeometry margin;

  const CurrencyFilterToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.margin = const EdgeInsets.fromLTRB(16, 12, 16, 0),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: Row(
          children: [
            Expanded(child: _segment(BillingCurrency.syp)),
            Expanded(child: _segment(BillingCurrency.usd)),
          ],
        ),
      ),
    );
  }

  Widget _segment(BillingCurrency c) {
    final selected = value == c;
    return InkWell(
      onTap: () => onChanged(c),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        decoration: BoxDecoration(
          color: selected ? c.accent.withOpacity(0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? c.accent : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(c.icon,
                size: 18,
                color: selected ? c.accent : Colors.white.withOpacity(0.5)),
            const SizedBox(width: 6),
            Text(
              c.shortLabel,
              style: TextStyle(
                color: selected ? c.accent : Colors.white.withOpacity(0.5),
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatGradientCard extends StatelessWidget {
  final String title;
  final double value;
  final BillingCurrency currency;
  final IconData icon;
  final List<Color> gradient;
  final bool isFullWidth;

  const StatGradientCard({
    super.key,
    required this.title,
    required this.value,
    required this.currency,
    required this.icon,
    required this.gradient,
    this.isFullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: isFullWidth ? double.infinity : null,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: gradient.last.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  formatMoneySmart(value, currency),
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: Colors.white.withOpacity(0.9),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class AmountColumn extends StatelessWidget {
  final String label;
  final double value;
  final BillingCurrency currency;
  final Color color;

  const AmountColumn({
    super.key,
    required this.label,
    required this.value,
    required this.currency,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          formatMoneySmart(value, currency),
          style: TextStyle(
              color: color, fontSize: 15, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11),
        ),
      ],
    );
  }
}

class StatusPill extends StatelessWidget {
  final InvoiceStatus status;
  const StatusPill({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: status.color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: status.color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, color: status.color, size: 14),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: TextStyle(
                color: status.color, fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class OtherCurrencyHint extends StatelessWidget {
  final BillingCurrency other;
  final double amount;
  const OtherCurrencyHint(
      {super.key, required this.other, required this.amount});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: other.accent.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: other.accent.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(other.icon, size: 11, color: other.accent),
          const SizedBox(width: 3),
          Text(
            '+ ${formatMoneySmart(amount, other)}',
            style: TextStyle(
                color: other.accent, fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class CurrencyAmountField extends StatelessWidget {
  final TextEditingController controller;
  final BillingCurrency currency;
  final String label;
  final String? helperText;
  final bool autofocus;

  const CurrencyAmountField({
    super.key,
    required this.controller,
    required this.currency,
    required this.label,
    this.helperText,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
      ],
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
        helperText: helperText,
        helperStyle:
            TextStyle(color: Colors.white.withOpacity(0.35), fontSize: 11),
        helperMaxLines: 2,
        prefixIcon: Icon(currency.icon, color: currency.accent, size: 20),
        suffixText: currency.symbol,
        suffixStyle:
            TextStyle(color: currency.accent, fontWeight: FontWeight.bold),
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: currency.accent, width: 1.5),
        ),
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) return null;
        final normalized = _normalizeArabicNumbers(value.trim());
        if (double.tryParse(normalized) == null) return 'رقم غير صالح';
        if (double.parse(normalized) < 0) return 'لا يمكن أن يكون سالباً';
        return null;
      },
    );
  }
}

String _normalizeArabicNumbers(String input) {
  const arabicToEnglish = {
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
    '٫': '.',
  };
  return input.split('').map((c) => arabicToEnglish[c] ?? c).join();
}

double? parseAmount(TextEditingController c) {
  final v = c.text.trim();
  if (v.isEmpty) return 0;
  final normalized = _normalizeArabicNumbers(v);
  return double.tryParse(normalized);
}

class BillingEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  const BillingEmptyState({
    super.key,
    this.icon = Icons.receipt_long_outlined,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 72, color: Colors.white.withOpacity(0.1)),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: 16,
                fontWeight: FontWeight.w500),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style:
                  TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }
}

class InfoBanner extends StatelessWidget {
  final String text;
  final Color color;
  final IconData icon;

  const InfoBanner({
    super.key,
    required this.text,
    required this.color,
    this.icon = Icons.info_outline,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        textDirection:ui.TextDirection.rtl,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                textDirection: ui.TextDirection.rtl,
                style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
