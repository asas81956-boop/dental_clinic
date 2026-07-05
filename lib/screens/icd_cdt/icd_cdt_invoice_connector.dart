import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// ربط أكواد CDT بالفاتورة — بياخد أكواد المريض ويحولها لبنود فاتورة
class IcdCdtInvoiceConnector {
  final String patientId;
  final String? invoiceId;

  IcdCdtInvoiceConnector({required this.patientId, this.invoiceId});

  /// جلب بنود CDT المرتبطة بالمريض (اللي ما لها فاتورة بعد)
  Future<List<Map<String, dynamic>>> getUnbilledCdtItems() async {
    final response = await Supabase.instance.client
        .from('patient_cdt')
        .select('*, cdt_codes(*)')
        .eq('patient_id', patientId)
        .isFilter('invoice_id', null);

    return List<Map<String, dynamic>>.from(response);
  }

  /// ربط بنود CDT بفاتورة معينة
  Future<void> linkToInvoice(String invoiceId) async {
    final items = await getUnbilledCdtItems();
    if (items.isEmpty) return;

    final ids = items.map((i) => i['id'] as int).toList();

    await Supabase.instance.client
        .from('patient_cdt')
        .update({'invoice_id': invoiceId}).inFilter('id', ids);
  }

  /// إنشاء بنود فاتورة من CDT (للعرض فقط)
  List<Map<String, dynamic>> buildInvoiceLines(
      List<Map<String, dynamic>> cdtItems) {
    return cdtItems.map((item) {
      final code = item['cdt_codes'] as Map<String, dynamic>?;
      final price =
          (item['price'] as num?) ?? (code?['default_price'] as num? ?? 0);
      final qty = (item['quantity'] as int?) ?? 1;

      return {
        'description': code?['name_ar'] ?? 'إجراء غير معروف',
        'code': code?['code'] ?? '',
        'tooth': item['tooth_number'],
        'unit_price': price,
        'quantity': qty,
        'total': price * qty,
      };
    }).toList();
  }

  /// إجمالي الأكواد غير المفوترة
  Future<num> getUnbilledTotal() async {
    final items = await getUnbilledCdtItems();
    return items.fold<num>(0, (sum, item) {
      final price = (item['price'] as num?) ?? 0;
      final qty = (item['quantity'] as int?) ?? 1;
      return sum + (price * qty);
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  UI: زر إضافة أكواد التأمين للفاتورة
// ═══════════════════════════════════════════════════════════════════════════════

class AddCdtToInvoiceButton extends ConsumerStatefulWidget {
  final String patientId;
  final String invoiceId;
  final bool isDark;
  final VoidCallback? onAdded;

  const AddCdtToInvoiceButton({
    super.key,
    required this.patientId,
    required this.invoiceId,
    required this.isDark,
    this.onAdded,
  });

  @override
  ConsumerState<AddCdtToInvoiceButton> createState() =>
      _AddCdtToInvoiceButtonState();
}

class _AddCdtToInvoiceButtonState extends ConsumerState<AddCdtToInvoiceButton> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: _loading ? null : _addToInvoice,
      icon: _loading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white),
            )
          : const Icon(Icons.add_card, size: 18),
      label: Text(_loading ? 'جارٍ الربط...' : 'إضافة أكواد التأمين للفاتورة'),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _addToInvoice() async {
    setState(() => _loading = true);
    try {
      final connector = IcdCdtInvoiceConnector(
        patientId: widget.patientId,
        invoiceId: widget.invoiceId,
      );
      await connector.linkToInvoice(widget.invoiceId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم ربط أكواد التأمين بالفاتورة بنجاح'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
        widget.onAdded?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() => _loading = false);
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  UI: عرض بنود الفاتورة المرتبطة بالأكواد
// ═══════════════════════════════════════════════════════════════════════════════

class InvoiceCdtLines extends StatelessWidget {
  final List<Map<String, dynamic>> lines;
  final bool isDark;

  const InvoiceCdtLines({
    super.key,
    required this.lines,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long,
                  color: Color(0xFF2563EB), size: 20),
              const SizedBox(width: 8),
              Text(
                'بنود الفاتورة (CDT)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? const Color(0xFFF1F5F9)
                      : const Color(0xFF1E293B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...lines.map((line) => _buildLineItem(line)),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'الإجمالي:',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? const Color(0xFFF1F5F9)
                      : const Color(0xFF1E293B),
                ),
              ),
              Text(
                '${lines.fold<num>(0, (s, l) => s + (l['total'] as num? ?? 0)).toStringAsFixed(0)} ل.س',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF10B981),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLineItem(Map<String, dynamic> line) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line['description'] as String? ?? '',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFF1F5F9)
                        : const Color(0xFF1E293B),
                  ),
                ),
                if (line['tooth'] != null)
                  Text(
                    'سن: ${line['tooth']}',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? const Color(0xFF64748B)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '${line['quantity']} × ${(line['unit_price'] as num? ?? 0).toStringAsFixed(0)}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color:
                    isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '${(line['total'] as num? ?? 0).toStringAsFixed(0)} ل.س',
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF10B981),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
