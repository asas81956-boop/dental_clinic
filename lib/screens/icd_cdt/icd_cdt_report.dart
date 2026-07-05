import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// تقرير التأمين الطبي — للعرض والطباعة والمشاركة
class IcdCdtInsuranceReport extends StatelessWidget {
  final String patientId;
  final String patientName;
  final String? patientPhone;
  final bool isDark;

  const IcdCdtInsuranceReport({
    super.key,
    required this.patientId,
    required this.patientName,
    this.patientPhone,
    required this.isDark,
  });

  Future<Map<String, dynamic>> _loadData() async {
    final icdResponse = await Supabase.instance.client
        .from('patient_icd10')
        .select('*, icd10_codes(*)')
        .eq('patient_id', patientId);

    final cdtResponse = await Supabase.instance.client
        .from('patient_cdt')
        .select('*, cdt_codes(*)')
        .eq('patient_id', patientId);

    return {
      'icd': List<Map<String, dynamic>>.from(icdResponse),
      'cdt': List<Map<String, dynamic>>.from(cdtResponse),
    };
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _loadData(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final icdList = snapshot.data!['icd'] as List<Map<String, dynamic>>;
        final cdtList = snapshot.data!['cdt'] as List<Map<String, dynamic>>;

        final total = cdtList.fold<num>(0, (sum, item) {
          final price = (item['price'] as num?) ?? 0;
          final qty = (item['quantity'] as int?) ?? 1;
          return sum + (price * qty);
        });

        return Container(
          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Header
                _buildReportHeader(),
                const SizedBox(height: 20),

                // Patient Info
                _buildPatientInfoCard(),
                const SizedBox(height: 16),

                // ICD-10 Section
                if (icdList.isNotEmpty) ...[
                  _buildSectionHeader(
                      'التشخيصات (ICD-10)', Icons.local_hospital),
                  const SizedBox(height: 8),
                  ...icdList.map((item) => _buildIcdReportRow(item)),
                  const SizedBox(height: 16),
                ],

                // CDT Section
                if (cdtList.isNotEmpty) ...[
                  _buildSectionHeader(
                      'الإجراءات (CDT)', Icons.medical_services),
                  const SizedBox(height: 8),
                  ...cdtList.map((item) => _buildCdtReportRow(item)),
                  const SizedBox(height: 16),
                ],

                // Total
                if (cdtList.isNotEmpty) _buildTotalCard(total),
                const SizedBox(height: 24),

                // Actions
                _buildActionButtons(context),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildReportHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF3B82F6)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Icon(Icons.description, color: Colors.white, size: 40),
          const SizedBox(height: 8),
          const Text(
            'تقرير التأمين الطبي',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          Text(
            'DentalCare — ${DateTime.now().toString().split(' ')[0]}',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withAlpha(200),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPatientInfoCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInfoRow('اسم المريض:', patientName),
          if (patientPhone != null) _buildInfoRow('رقم الهاتف:', patientPhone!),
          _buildInfoRow('تاريخ التقرير:', _today()),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isDark ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF2563EB), size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isDark ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
          ),
        ),
      ],
    );
  }

  Widget _buildIcdReportRow(Map<String, dynamic> item) {
    final code = item['icd10_codes'] as Map<String, dynamic>?;
    if (code == null) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withAlpha(isDark ? 30 : 15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              code['code'] as String,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Color(0xFFEF4444),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  code['name_ar'] as String,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFF1F5F9)
                        : const Color(0xFF1E293B),
                  ),
                ),
                if (code['name_en'] != null)
                  Text(
                    code['name_en'] as String,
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
          if (item['tooth_number'] != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'سن ${item['tooth_number']}',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF64748B),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCdtReportRow(Map<String, dynamic> item) {
    final code = item['cdt_codes'] as Map<String, dynamic>?;
    if (code == null) return const SizedBox.shrink();

    final price = (item['price'] as num?) ?? 0;
    final qty = (item['quantity'] as int?) ?? 1;
    final total = price * qty;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withAlpha(isDark ? 30 : 15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              code['code'] as String,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Color(0xFF10B981),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  code['name_ar'] as String,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFF1F5F9)
                        : const Color(0xFF1E293B),
                  ),
                ),
                if (item['tooth_number'] != null)
                  Text(
                    'سن: ${item['tooth_number']}',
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$qty × ${price.toStringAsFixed(0)}',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark
                      ? const Color(0xFF64748B)
                      : const Color(0xFF94A3B8),
                ),
              ),
              Text(
                '${total.toStringAsFixed(0)} ل.س',
                style: const TextStyle(
                  fontSize: 14,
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

  Widget _buildTotalCard(num total) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF10B981), Color(0xFF34D399)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'الإجمالي المستحق:',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          Text(
            '${total.toStringAsFixed(0)} ل.س',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () => _copyToClipboard(context),
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('نسخ نصي'),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
              foregroundColor:
                  isDark ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () => _shareReport(context),
            icon: const Icon(Icons.share, size: 18),
            label: const Text('مشاركة'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _copyToClipboard(BuildContext context) async {
    final data = await _loadData();
    final icdList = data['icd'] as List<Map<String, dynamic>>;
    final cdtList = data['cdt'] as List<Map<String, dynamic>>;

    final buffer = StringBuffer();
    buffer.writeln('تقرير التأمين الطبي — DentalCare');
    buffer.writeln('المريض: $patientName');
    buffer.writeln('التاريخ: ${_today()}');
    buffer.writeln('');

    if (icdList.isNotEmpty) {
      buffer.writeln('التشخيصات:');
      for (final item in icdList) {
        final code = item['icd10_codes'] as Map<String, dynamic>?;
        if (code != null) {
          buffer.writeln('- ${code['code']}: ${code['name_ar']}');
        }
      }
      buffer.writeln('');
    }

    if (cdtList.isNotEmpty) {
      buffer.writeln('الإجراءات:');
      for (final item in cdtList) {
        final code = item['cdt_codes'] as Map<String, dynamic>?;
        if (code != null) {
          final price = (item['price'] as num?) ?? 0;
          final qty = (item['quantity'] as int?) ?? 1;
          buffer.writeln(
              '- ${code['code']}: ${code['name_ar']} (${qty}x${price.toStringAsFixed(0)} ل.س)');
        }
      }
      final total = cdtList.fold<num>(0, (s, i) {
        final p = (i['price'] as num?) ?? 0;
        final q = (i['quantity'] as int?) ?? 1;
        return s + (p * q);
      });
      buffer.writeln('');
      buffer.writeln('الإجمالي: ${total.toStringAsFixed(0)} ل.س');
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ التقرير')),
      );
    }
  }

  void _shareReport(BuildContext context) {
    // استخدم share_plus إذا كنت حابب تشارك فعلياً
    // هون بنعرض SnackBar بسيط
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('جارٍ فتح نافذة المشاركة...')),
    );
  }

  String _today() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  SQL إضافي لجدول الفواتير (أضف هذا لـ Supabase)
// ═══════════════════════════════════════════════════════════════════════════════
/*
-- إضافة عمود invoice_id لربط patient_cdt بالفاتورة
ALTER TABLE patient_cdt ADD COLUMN IF NOT EXISTS invoice_id UUID REFERENCES invoices(id) ON DELETE SET NULL;

-- جدول الفواتير (إذا ما عندك)
CREATE TABLE IF NOT EXISTS invoices (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  patient_id UUID REFERENCES patients(id) ON DELETE CASCADE,
  total DECIMAL(10,2) NOT NULL DEFAULT 0,
  paid_amount DECIMAL(10,2) DEFAULT 0,
  status VARCHAR(20) DEFAULT 'pending',
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
*/
