import 'dart:io';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';

// ─── Models (import these from your models file) ───
class MonthlyRevenue {
  final String month;
  final double revenue;
  final double target;
  MonthlyRevenue(
      {required this.month, required this.revenue, required this.target});
}

class PatientStats {
  final int newPatients;
  final int returningPatients;
  final int totalVisits;
  final double newPatientsGrowth;
  final double returningGrowth;
  PatientStats(
      {required this.newPatients,
      required this.returningPatients,
      required this.totalVisits,
      required this.newPatientsGrowth,
      required this.returningGrowth});
}

class TreatmentStat {
  final String treatmentName;
  final int count;
  final double percentage;
  final String icon;
  final int colorHex;
  TreatmentStat(
      {required this.treatmentName,
      required this.count,
      required this.percentage,
      required this.icon,
      required this.colorHex});
}

class AppointmentStats {
  final int completed;
  final int cancelled;
  final int missed;
  final int total;
  final double completionRate;
  AppointmentStats(
      {required this.completed,
      required this.cancelled,
      required this.missed,
      required this.total,
      required this.completionRate});
}

class DebtInfo {
  final String patientName;
  final String patientId;
  final double amount;
  final DateTime dueDate;
  final String phone;
  DebtInfo(
      {required this.patientName,
      required this.patientId,
      required this.amount,
      required this.dueDate,
      required this.phone});
}

class DailyReport {
  final DateTime date;
  final int totalAppointments;
  final int completed;
  final double revenue;
  final int newPatients;
  final List<String> topTreatments;
  final String doctorNotes;
  DailyReport(
      {required this.date,
      required this.totalAppointments,
      required this.completed,
      required this.revenue,
      required this.newPatients,
      required this.topTreatments,
      required this.doctorNotes});
}

enum DateFilter { today, week, month, quarter, year, custom }

extension DateFilterExtension on DateFilter {
  String get label {
    switch (this) {
      case DateFilter.today:
        return 'اليوم';
      case DateFilter.week:
        return 'هذا الأسبوع';
      case DateFilter.month:
        return 'هذا الشهر';
      case DateFilter.quarter:
        return 'هذا الربع';
      case DateFilter.year:
        return 'هذا العام';
      case DateFilter.custom:
        return 'مخصص';
    }
  }
}

class PdfExportService {
  static Future<void> exportFullReport({
    required BuildContext context,
    required List<MonthlyRevenue> revenue,
    required PatientStats patients,
    required List<TreatmentStat> treatments,
    required AppointmentStats appointments,
    required List<DebtInfo> debts,
    required DailyReport dailyReport,
    required DateFilter dateFilter,
  }) async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.notoSansArabicRegular();
    final fontBold = await PdfGoogleFonts.notoSansArabicBold();

    final headerStyle =
        pw.TextStyle(font: fontBold, fontSize: 18, color: PdfColors.indigo800);
    final titleStyle =
        pw.TextStyle(font: fontBold, fontSize: 14, color: PdfColors.indigo600);
    final bodyStyle =
        pw.TextStyle(font: font, fontSize: 11, color: PdfColors.grey800);
    final smallStyle =
        pw.TextStyle(font: font, fontSize: 9, color: PdfColors.grey600);

    // صفحة الغلاف
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.SizedBox(height: 40),
            pw.Container(
              padding: const pw.EdgeInsets.all(20),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#EEF2FF'),
                borderRadius: pw.BorderRadius.circular(16),
              ),
              child: pw.Column(
                children: [
                  pw.Text('تقرير العيادة',
                      style: headerStyle.copyWith(fontSize: 28)),
                  pw.SizedBox(height: 8),
                  pw.Text('الفترة: ${dateFilter.label}', style: titleStyle),
                  pw.SizedBox(height: 4),
                  pw.Text(
                      'تاريخ التقرير: ${DateFormat('yyyy/MM/dd').format(DateTime.now())}',
                      style: bodyStyle),
                ],
              ),
            ),
            pw.SizedBox(height: 30),
            _buildSummaryGrid(
                font, fontBold, revenue, patients, appointments, debts),
          ],
        ),
      ),
    );

    // صفحة الإيرادات
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('الإيرادات الشهرية', style: headerStyle),
            pw.SizedBox(height: 16),
            pw.Table(
              border: pw.TableBorder.all(
                  color: PdfColor.fromHex('#D1D5DB'), width: 0.5),
              children: [
                pw.TableRow(
                  decoration:
                      pw.BoxDecoration(color: PdfColor.fromHex('#EEF2FF')),
                  children: [
                    _buildPdfCell('الشهر', fontBold, isHeader: true),
                    _buildPdfCell('الإيرادات', fontBold, isHeader: true),
                    _buildPdfCell('الهدف', fontBold, isHeader: true),
                    _buildPdfCell('التحقق', fontBold, isHeader: true),
                  ],
                ),
                ...revenue.map((r) => pw.TableRow(
                      children: [
                        _buildPdfCell(r.month, font),
                        _buildPdfCell(
                            '${NumberFormat('#,###').format(r.revenue)} ر.س',
                            font),
                        _buildPdfCell(
                            '${NumberFormat('#,###').format(r.target)} ر.س',
                            font),
                        _buildPdfCell(
                          '${((r.revenue / r.target) * 100).toStringAsFixed(1)}%',
                          font,
                          color: r.revenue >= r.target
                              ? PdfColors.green
                              : PdfColors.orange,
                        ),
                      ],
                    )),
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Text('ملاحظة: يتم حساب الهدف بناءً على 120% من متوسط الإيرادات',
                style: smallStyle),
          ],
        ),
      ),
    );

    // صفحة المرضى والعلاجات
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('إحصائيات المرضى', style: headerStyle),
            pw.SizedBox(height: 12),
            pw.Row(
              children: [
                _buildPdfInfoCard('مرضى جدد', '${patients.newPatients}',
                    PdfColors.blue, font, fontBold),
                pw.SizedBox(width: 12),
                _buildPdfInfoCard(
                    'زيارات متكررة',
                    '${patients.returningPatients}',
                    PdfColors.cyan,
                    font,
                    fontBold),
                pw.SizedBox(width: 12),
                _buildPdfInfoCard('إجمالي الزيارات', '${patients.totalVisits}',
                    PdfColors.green, font, fontBold),
              ],
            ),
            pw.SizedBox(height: 24),
            pw.Text('أكثر العلاجات طلباً', style: headerStyle),
            pw.SizedBox(height: 12),
            pw.Table(
              border: pw.TableBorder.all(
                  color: PdfColor.fromHex('#D1D5DB'), width: 0.5),
              children: [
                pw.TableRow(
                  decoration:
                      pw.BoxDecoration(color: PdfColor.fromHex('#EEF2FF')),
                  children: [
                    _buildPdfCell('العلاج', fontBold, isHeader: true),
                    _buildPdfCell('العدد', fontBold, isHeader: true),
                    _buildPdfCell('النسبة', fontBold, isHeader: true),
                  ],
                ),
                ...treatments.map((t) => pw.TableRow(
                      children: [
                        _buildPdfCell('${t.icon} ${t.treatmentName}', font),
                        _buildPdfCell('${t.count}', font),
                        _buildPdfCell(
                            '${t.percentage.toStringAsFixed(1)}%', font),
                      ],
                    )),
              ],
            ),
          ],
        ),
      ),
    );

    // صفحة المواعيد والديون
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('إحصائيات المواعيد', style: headerStyle),
            pw.SizedBox(height: 12),
            pw.Row(
              children: [
                _buildPdfInfoCard('منجزة', '${appointments.completed}',
                    PdfColors.green, font, fontBold),
                pw.SizedBox(width: 12),
                _buildPdfInfoCard('ملغاة', '${appointments.cancelled}',
                    PdfColors.orange, font, fontBold),
                pw.SizedBox(width: 12),
                _buildPdfInfoCard('فائتة', '${appointments.missed}',
                    PdfColors.red, font, fontBold),
                pw.SizedBox(width: 12),
                _buildPdfInfoCard(
                    'معدل الإنجاز',
                    '${appointments.completionRate.toStringAsFixed(1)}%',
                    PdfColors.indigo,
                    font,
                    fontBold),
              ],
            ),
            pw.SizedBox(height: 24),
            pw.Text('الديون المتبقية', style: headerStyle),
            pw.SizedBox(height: 12),
            if (debts.isEmpty)
              pw.Text('لا توجد ديون حالياً', style: bodyStyle)
            else
              pw.Table(
                border: pw.TableBorder.all(
                    color: PdfColor.fromHex('#D1D5DB'), width: 0.5),
                children: [
                  pw.TableRow(
                    decoration:
                        pw.BoxDecoration(color: PdfColor.fromHex('#FEF2F2')),
                    children: [
                      _buildPdfCell('المريض', fontBold, isHeader: true),
                      _buildPdfCell('المبلغ', fontBold, isHeader: true),
                      _buildPdfCell('تاريخ الاستحقاق', fontBold,
                          isHeader: true),
                      _buildPdfCell('الحالة', fontBold, isHeader: true),
                    ],
                  ),
                  ...debts.map((d) {
                    final isOverdue = d.dueDate.isBefore(DateTime.now());
                    return pw.TableRow(
                      children: [
                        _buildPdfCell(d.patientName, font),
                        _buildPdfCell(
                            '${NumberFormat('#,###').format(d.amount)} ر.س',
                            font),
                        _buildPdfCell(
                            DateFormat('yyyy/MM/dd').format(d.dueDate), font),
                        _buildPdfCell(
                          isOverdue ? 'متأخرة' : 'قيد الانتظار',
                          font,
                          color: isOverdue ? PdfColors.red : PdfColors.orange,
                        ),
                      ],
                    );
                  }),
                ],
              ),
          ],
        ),
      ),
    );

    // صفحة التقرير اليومي
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('التقرير اليومي', style: headerStyle),
            pw.SizedBox(height: 4),
            pw.Text(
                'تاريخ: ${DateFormat('yyyy/MM/dd').format(dailyReport.date)}',
                style: bodyStyle),
            pw.SizedBox(height: 16),
            pw.Row(
              children: [
                _buildPdfInfoCard(
                    'المواعيد',
                    '${dailyReport.totalAppointments}',
                    PdfColors.indigo,
                    font,
                    fontBold),
                pw.SizedBox(width: 12),
                _buildPdfInfoCard('منجزة', '${dailyReport.completed}',
                    PdfColors.green, font, fontBold),
                pw.SizedBox(width: 12),
                _buildPdfInfoCard(
                    'الإيرادات',
                    NumberFormat('#,###').format(dailyReport.revenue),
                    PdfColors.blue,
                    font,
                    fontBold),
                pw.SizedBox(width: 12),
                _buildPdfInfoCard('جدد', '${dailyReport.newPatients}',
                    PdfColors.cyan, font, fontBold),
              ],
            ),
            pw.SizedBox(height: 16),
            if (dailyReport.topTreatments.isNotEmpty) ...[
              pw.Text('العلاجات اليوم:', style: titleStyle),
              pw.SizedBox(height: 8),
              pw.Wrap(
                spacing: 8,
                children: dailyReport.topTreatments
                    .map((t) => pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: pw.BoxDecoration(
                            color: PdfColor.fromHex('#EEF2FF'),
                            borderRadius: pw.BorderRadius.circular(20),
                            border: pw.Border.all(
                                color: PdfColor.fromHex('#C7D2FE')),
                          ),
                          child: pw.Text(t,
                              style: bodyStyle.copyWith(
                                  color: PdfColor.fromHex('#3730A3'))),
                        ))
                    .toList(),
              ),
            ],
            pw.SizedBox(height: 16),
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#F3F4F6'),
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: PdfColor.fromHex('#D1D5DB')),
              ),
              child: pw.Text(dailyReport.doctorNotes, style: bodyStyle),
            ),
          ],
        ),
      ),
    );

    // عرض المعاينة
    if (context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => PdfPreviewScreen(
            pdf: pdf,
            fileName:
                'تقرير_العيادة_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf',
          ),
        ),
      );
    }
  }

  // ═══════════════════════════════════════════════════════
  // دالة تصدير تقرير مريض فردي (جديدة)
  // ═══════════════════════════════════════════════════════
  static Future<void> exportPatientReport({
    required Map<String, dynamic> patient,
    required BuildContext context,
  }) async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.notoSansArabicRegular();
    final fontBold = await PdfGoogleFonts.notoSansArabicBold();

    final fullName =
        '${patient['first_name'] ?? ''} ${patient['last_name'] ?? ''}'.trim();
    final age = patient['age']?.toString() ?? '';
    final gender = patient['gender'] == 'female' ? 'أنثى' : 'ذكر';
    final phone = patient['phone']?.toString() ?? '';
    final createdAt = patient['created_at'] as String?;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (pw.Context context) {
          return pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Padding(
              padding: const pw.EdgeInsets.all(32),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // ─── Header ───
                  pw.Container(
                    padding: const pw.EdgeInsets.all(20),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#6C5DD3'),
                      borderRadius: pw.BorderRadius.circular(12),
                    ),
                    child: pw.Row(
                      children: [
                        pw.Icon(
                          pw.IconData(Icons.person.codePoint),
                          color: PdfColors.white,
                          size: 40,
                        ),
                        pw.SizedBox(width: 16),
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                'تقرير المريض',
                                style: pw.TextStyle(
                                  font: fontBold,
                                  fontSize: 24,
                                  color: PdfColors.white,
                                ),
                              ),
                              pw.Text(
                                'DentalCare System',
                                style: pw.TextStyle(
                                  font: font,
                                  fontSize: 12,
                                  color: PdfColors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 30),

                  // ─── Patient Info ───
                  pw.Text(
                    'البيانات الشخصية',
                    style: pw.TextStyle(
                      font: fontBold,
                      fontSize: 18,
                      color: PdfColor.fromHex('#1E293B'),
                    ),
                  ),
                  pw.SizedBox(height: 16),

                  _buildPatientInfoRow(
                      'الاسم الكامل', fullName, font, fontBold),
                  _buildPatientInfoRow('العمر',
                      age.isNotEmpty ? '$age سنة' : '-', font, fontBold),
                  _buildPatientInfoRow('الجنس', gender, font, fontBold),
                  _buildPatientInfoRow('رقم الهاتف',
                      phone.isNotEmpty ? phone : '-', font, fontBold),
                  if (createdAt != null)
                    _buildPatientInfoRow(
                      'تاريخ التسجيل',
                      DateFormat('dd/MM/yyyy')
                          .format(DateTime.parse(createdAt)),
                      font,
                      fontBold,
                    ),

                  pw.SizedBox(height: 30),

                  // ─── Footer ───
                  pw.Divider(),
                  pw.SizedBox(height: 10),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.center,
                    children: [
                      pw.Text(
                        'تم إنشاء هذا التقرير بتاريخ: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
                        style: pw.TextStyle(
                          font: font,
                          fontSize: 10,
                          color: PdfColors.grey,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    // عرض المعاينة
    if (context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => PdfPreviewScreen(
            pdf: pdf,
            fileName: 'تقرير_المريض_${patient['id']}.pdf',
          ),
        ),
      );
    }
  }

  static pw.Widget _buildPatientInfoRow(
    String label,
    String value,
    pw.Font font,
    pw.Font fontBold,
  ) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#F8F9FC'),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                font: font,
                fontSize: 12,
                color: PdfColors.grey,
              ),
            ),
          ),
          pw.Expanded(
            flex: 3,
            child: pw.Text(
              value,
              style: pw.TextStyle(
                font: fontBold,
                fontSize: 14,
                color: PdfColor.fromHex('#1E293B'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPdfCell(String text, pw.Font font,
      {bool isHeader = false, PdfColor? color}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          font: font,
          fontSize: isHeader ? 11 : 10,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color ?? PdfColors.grey800,
        ),
        textAlign: pw.TextAlign.center,
      ),
    );
  }

  static pw.Widget _buildPdfInfoCard(
    String label,
    String value,
    PdfColor color,
    pw.Font font,
    pw.Font fontBold,
  ) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          color: PdfColor.fromHex('#F3F4F6'),
          borderRadius: pw.BorderRadius.circular(12),
          border: pw.Border.all(color: PdfColor.fromHex('#D1D5DB')),
        ),
        child: pw.Column(
          children: [
            pw.Text(value,
                style:
                    pw.TextStyle(font: fontBold, fontSize: 18, color: color)),
            pw.SizedBox(height: 4),
            pw.Text(label,
                style: pw.TextStyle(
                    font: font, fontSize: 10, color: PdfColors.grey600)),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildSummaryGrid(
    pw.Font font,
    pw.Font fontBold,
    List<MonthlyRevenue> revenue,
    PatientStats patients,
    AppointmentStats appointments,
    List<DebtInfo> debts,
  ) {
    final totalRevenue = revenue.fold<double>(0, (sum, r) => sum + r.revenue);
    final totalDebts = debts.fold<double>(0, (sum, d) => sum + d.amount);

    return pw.GridView(
      crossAxisCount: 2,
      childAspectRatio: 2.5,
      children: [
        _buildSummaryItem(
            'الإيرادات الإجمالية',
            '${NumberFormat('#,###').format(totalRevenue)} ر.س',
            PdfColors.indigo,
            font,
            fontBold),
        _buildSummaryItem(
            'إجمالي المرضى',
            '${patients.newPatients + patients.returningPatients}',
            PdfColors.cyan,
            font,
            fontBold),
        _buildSummaryItem(
            'معدل إنجاز المواعيد',
            '${appointments.completionRate.toStringAsFixed(1)}%',
            PdfColors.green,
            font,
            fontBold),
        _buildSummaryItem(
            'الديون المستحقة',
            '${NumberFormat('#,###').format(totalDebts)} ر.س',
            PdfColors.red,
            font,
            fontBold),
      ],
    );
  }

  static pw.Widget _buildSummaryItem(
    String label,
    String value,
    PdfColor color,
    pw.Font font,
    pw.Font fontBold,
  ) {
    return pw.Container(
      margin: const pw.EdgeInsets.all(6),
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#F3F4F6'),
        borderRadius: pw.BorderRadius.circular(12),
        border: pw.Border.all(color: PdfColor.fromHex('#D1D5DB')),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text(value,
              style: pw.TextStyle(font: fontBold, fontSize: 16, color: color)),
          pw.SizedBox(height: 4),
          pw.Text(label,
              style: pw.TextStyle(
                  font: font, fontSize: 10, color: PdfColors.grey600)),
        ],
      ),
    );
  }
}

class PdfPreviewScreen extends StatelessWidget {
  final pw.Document pdf;
  final String fileName;

  const PdfPreviewScreen({
    super.key,
    required this.pdf,
    required this.fileName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('معاينة التقرير'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () => _sharePdf(context),
          ),
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: () => _savePdf(context),
          ),
        ],
      ),
      body: PdfPreview(
        build: (format) => pdf.save(),
        allowPrinting: true,
        allowSharing: true,
        canChangePageFormat: false,
        canChangeOrientation: false,
        pdfFileName: fileName,
      ),
    );
  }

  Future<void> _sharePdf(BuildContext context) async {
    try {
      final bytes = await pdf.save();
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/$fileName');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles(
        [XFile(file.path)],
        text:
            'تقرير العيادة - ${DateFormat('yyyy/MM/dd').format(DateTime.now())}',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ في المشاركة: $e')),
        );
      }
    }
  }

  Future<void> _savePdf(BuildContext context) async {
    try {
      final bytes = await pdf.save();
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم الحفظ في: ${file.path}')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ في الحفظ: $e')),
        );
      }
    }
  }
}
