import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/auth_service.dart';
import '../../providers/auth_provider.dart';
import 'dental_chart_tools_panel.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  PROVIDERS
// ═══════════════════════════════════════════════════════════════════════════════

final selectedTeethProvider = StateProvider<Set<int>>((ref) => {});
final selectedSurfaceProvider =
    StateProvider<Map<int, Set<String>>>((ref) => {});
final toothRecordsProvider = StateProvider<Map<int, ToothRecord>>((ref) => {});
final surfaceRecordsProvider =
    StateProvider<Map<int, Map<String, ToothRecord>>>((ref) => {});
final isDarkModeProvider = StateProvider<bool>((ref) => false);

final lastUsedConditionProvider = StateProvider<ToothCondition?>((ref) => null);
final lastUsedStatusProvider = StateProvider<String>((ref) => 'active');
final lastUsedSurfaceConditionProvider =
    StateProvider<ToothCondition?>((ref) => null);
final lastUsedSurfaceStatusProvider = StateProvider<String>((ref) => 'active');

// ═══════════════════════════════════════════════════════════════════════════════
//  MODELS
// ═══════════════════════════════════════════════════════════════════════════════

class ToothRecord {
  final String id;
  final int toothNumber;
  final String? surface;
  final String treatmentType;
  final String status;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  ToothRecord({
    required this.id,
    required this.toothNumber,
    this.surface,
    required this.treatmentType,
    required this.status,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ToothRecord.fromMap(Map<String, dynamic> map) {
    return ToothRecord(
      id: map['id'].toString(),
      toothNumber: int.parse(map['tooth_number'].toString()),
      surface: map['surface']?.toString().isEmpty == true
          ? null
          : map['surface']?.toString(),
      treatmentType: map['treatment_type']?.toString() ?? 'healthy',
      status: map['status']?.toString() ?? 'active',
      notes: map['notes']?.toString(),
      createdAt: DateTime.parse(map['created_at']),
      updatedAt: DateTime.parse(map['updated_at']),
    );
  }

  bool get isSurfaceRecord => surface != null && surface!.isNotEmpty;
}

// ═══════════════════════════════════════════════════════════════════════════════
//  ENUMS & CONFIGURATION
// ═══════════════════════════════════════════════════════════════════════════════

enum ToothSurface { occlusal, mesial, distal, buccal, lingual, cervical }

enum ToothCondition {
  healthy,
  caries,
  filled,
  rootCanal,
  crown,
  veneer,
  extraction,
  implant,
  missing,
  fracture,
  abrasion,
  erosion,
  calculus,
  mobility1,
  mobility2,
  mobility3,
  periapicalLesion,
  furcation,
  discoloration,
  hypoplasia,
  supernumerary,
  impacted,
  occlusalCaries,
  proximalCaries,
  buccalCaries,
  lingualCaries,
  cervicalCaries,
  occlusalFilling,
  proximalFilling,
  sealant,
  whitening,
  gingivitis,
  periodontitis,
  abscess,
  crownFracture,
  rootFracture,
  bridge,
  denture,
  postCore,
  pulpitis,
  pulpNecrosis,
  attrition,
  malocclusion,
  bruxism,
  retainedRoot,
  cyst,
  bleeding,
  sensitivity,
  orthodonticBracket,
  spacing,
  crowding,
  temporaryFilling,
  temporaryCrown,
  recurrentCaries,
  rootResorption,
  ankylosis,
  gingivalRecession,
  periodontalPocket,
  splinting,
  nightGuard,
  spaceMaintainer,
  apicoectomy,
  frenectomy,
  overeruption,
  ectopicEruption,
  toothWear,
  cracked,
  overhang,
  openContact,
  custom,
}

class ConditionConfig {
  final String name;
  final Color color;
  final Color lightColor;
  final Color darkColor;
  final IconData icon;
  final String category;
  final List<ToothSurface>? applicableSurfaces;

  const ConditionConfig({
    required this.name,
    required this.color,
    required this.lightColor,
    required this.darkColor,
    required this.icon,
    required this.category,
    this.applicableSurfaces,
  });
}

final Map<ToothCondition, ConditionConfig> conditionConfigs = {
  ToothCondition.healthy: const ConditionConfig(
    name: 'سليم',
    color: Color(0xFF10B981),
    lightColor: Color(0xFFD1FAE5),
    darkColor: Color(0xFF064E3B),
    icon: Icons.check_circle_rounded,
    category: 'healthy',
  ),
  ToothCondition.caries: const ConditionConfig(
    name: 'تسوس',
    color: Color(0xFFDC2626),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF7F1D1D),
    icon: Icons.warning_rounded,
    category: 'caries',
  ),
  ToothCondition.filled: const ConditionConfig(
    name: 'حشوة',
    color: Color(0xFF2563EB),
    lightColor: Color(0xFFDBEAFE),
    darkColor: Color(0xFF1E3A8A),
    icon: Icons.circle_rounded,
    category: 'restoration',
  ),
  ToothCondition.rootCanal: const ConditionConfig(
    name: 'علاج عصب',
    color: Color(0xFF7C3AED),
    lightColor: Color(0xFFEDE9FE),
    darkColor: Color(0xFF4C1D95),
    icon: Icons.account_tree_rounded,
    category: 'endodontics',
  ),
  ToothCondition.crown: const ConditionConfig(
    name: 'تاج',
    color: Color(0xFFD97706),
    lightColor: Color(0xFFFEF3C7),
    darkColor: Color(0xFF78350F),
    icon: Icons.diamond_rounded,
    category: 'prosthesis',
  ),
  ToothCondition.veneer: const ConditionConfig(
    name: 'قشرة',
    color: Color(0xFFEC4899),
    lightColor: Color(0xFFFCE7F3),
    darkColor: Color(0xFF831843),
    icon: Icons.layers_rounded,
    category: 'prosthesis',
  ),
  ToothCondition.extraction: const ConditionConfig(
    name: 'خلع',
    color: Color(0xFF991B1B),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF450A0A),
    icon: Icons.remove_circle_rounded,
    category: 'surgery',
  ),
  ToothCondition.implant: const ConditionConfig(
    name: 'زراعة',
    color: Color(0xFF059669),
    lightColor: Color(0xFFD1FAE5),
    darkColor: Color(0xFF064E3B),
    icon: Icons.add_circle_rounded,
    category: 'surgery',
  ),
  ToothCondition.missing: const ConditionConfig(
    name: 'مفقود',
    color: Color(0xFF6B7280),
    lightColor: Color(0xFFF3F4F6),
    darkColor: Color(0xFF1F2937),
    icon: Icons.remove_rounded,
    category: 'missing',
  ),
  ToothCondition.fracture: const ConditionConfig(
    name: 'كسر',
    color: Color(0xFFB91C1C),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF450A0A),
    icon: Icons.broken_image_rounded,
    category: 'trauma',
  ),
  ToothCondition.abrasion: const ConditionConfig(
    name: 'تآكل',
    color: Color(0xFFEA580C),
    lightColor: Color(0xFFFFEDD5),
    darkColor: Color(0xFF7C2D12),
    icon: Icons.trending_down_rounded,
    category: 'wear',
  ),
  ToothCondition.erosion: const ConditionConfig(
    name: 'تعرية',
    color: Color(0xFFC2410C),
    lightColor: Color(0xFFFFEDD5),
    darkColor: Color(0xFF7C2D12),
    icon: Icons.water_drop_rounded,
    category: 'wear',
  ),
  ToothCondition.calculus: const ConditionConfig(
    name: 'جير',
    color: Color(0xFF92400E),
    lightColor: Color(0xFFFEF3C7),
    darkColor: Color(0xFF451A03),
    icon: Icons.grain_rounded,
    category: 'periodontal',
  ),
  ToothCondition.mobility1: const ConditionConfig(
    name: 'حركة 1°',
    color: Color(0xFFF59E0B),
    lightColor: Color(0xFFFEF3C7),
    darkColor: Color(0xFF78350F),
    icon: Icons.swap_horiz_rounded,
    category: 'periodontal',
  ),
  ToothCondition.mobility2: const ConditionConfig(
    name: 'حركة 2°',
    color: Color(0xFFF97316),
    lightColor: Color(0xFFFFEDD5),
    darkColor: Color(0xFF7C2D12),
    icon: Icons.swap_horiz_rounded,
    category: 'periodontal',
  ),
  ToothCondition.mobility3: const ConditionConfig(
    name: 'حركة 3°',
    color: Color(0xFFEA580C),
    lightColor: Color(0xFFFFEDD5),
    darkColor: Color(0xFF7C2D12),
    icon: Icons.swap_horiz_rounded,
    category: 'periodontal',
  ),
  ToothCondition.periapicalLesion: const ConditionConfig(
    name: 'التهاب حول القمة',
    color: Color(0xFFBE123C),
    lightColor: Color(0xFFFFE4E6),
    darkColor: Color(0xFF4C0519),
    icon: Icons.radio_button_checked_rounded,
    category: 'endodontics',
  ),
  ToothCondition.furcation: const ConditionConfig(
    name: 'تشعب جذري',
    color: Color(0xFF9F1239),
    lightColor: Color(0xFFFFE4E6),
    darkColor: Color(0xFF4C0519),
    icon: Icons.fork_right_rounded,
    category: 'periodontal',
  ),
  ToothCondition.discoloration: const ConditionConfig(
    name: 'تغير لون',
    color: Color(0xFF0891B2),
    lightColor: Color(0xFFCFFAFE),
    darkColor: Color(0xFF164E63),
    icon: Icons.palette_rounded,
    category: 'aesthetic',
  ),
  ToothCondition.hypoplasia: const ConditionConfig(
    name: 'نقص التكوين',
    color: Color(0xFF0D9488),
    lightColor: Color(0xFFCCFBF1),
    darkColor: Color(0xFF134E4A),
    icon: Icons.construction_rounded,
    category: 'development',
  ),
  ToothCondition.whitening: const ConditionConfig(
    name: 'تبييض',
    color: Color(0xFFFCD34D),
    lightColor: Color(0xFFFEF9C3),
    darkColor: Color(0xFF713F12),
    icon: Icons.brightness_high_rounded,
    category: 'aesthetic',
  ),
  ToothCondition.supernumerary: const ConditionConfig(
    name: 'سن زائد',
    color: Color(0xFF4F46E5),
    lightColor: Color(0xFFE0E7FF),
    darkColor: Color(0xFF312E81),
    icon: Icons.add_rounded,
    category: 'anomaly',
  ),
  ToothCondition.impacted: const ConditionConfig(
    name: 'سن مطمور',
    color: Color(0xFF4338CA),
    lightColor: Color(0xFFE0E7FF),
    darkColor: Color(0xFF312E81),
    icon: Icons.arrow_downward_rounded,
    category: 'anomaly',
  ),
  ToothCondition.occlusalCaries: const ConditionConfig(
    name: 'تسوس سطحي',
    color: Color(0xFFDC2626),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF7F1D1D),
    icon: Icons.circle_rounded,
    category: 'surface_caries',
    applicableSurfaces: [ToothSurface.occlusal],
  ),
  ToothCondition.proximalCaries: const ConditionConfig(
    name: 'تسوس جانبي',
    color: Color(0xFFDC2626),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF7F1D1D),
    icon: Icons.rectangle_rounded,
    category: 'surface_caries',
    applicableSurfaces: [ToothSurface.mesial, ToothSurface.distal],
  ),
  ToothCondition.buccalCaries: const ConditionConfig(
    name: 'تسوس وجهي',
    color: Color(0xFFDC2626),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF7F1D1D),
    icon: Icons.square_rounded,
    category: 'surface_caries',
    applicableSurfaces: [ToothSurface.buccal],
  ),
  ToothCondition.lingualCaries: const ConditionConfig(
    name: 'تسوس لساني',
    color: Color(0xFFDC2626),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF7F1D1D),
    icon: Icons.square_rounded,
    category: 'surface_caries',
    applicableSurfaces: [ToothSurface.lingual],
  ),
  ToothCondition.cervicalCaries: const ConditionConfig(
    name: 'تسوس عنقي',
    color: Color(0xFFDC2626),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF7F1D1D),
    icon: Icons.horizontal_rule_rounded,
    category: 'surface_caries',
    applicableSurfaces: [ToothSurface.cervical],
  ),
  ToothCondition.occlusalFilling: const ConditionConfig(
    name: 'حشوة سطحية',
    color: Color(0xFF2563EB),
    lightColor: Color(0xFFDBEAFE),
    darkColor: Color(0xFF1E3A8A),
    icon: Icons.circle_rounded,
    category: 'surface_filling',
    applicableSurfaces: [ToothSurface.occlusal],
  ),
  ToothCondition.proximalFilling: const ConditionConfig(
    name: 'حشوة جانبية',
    color: Color(0xFF2563EB),
    lightColor: Color(0xFFDBEAFE),
    darkColor: Color(0xFF1E3A8A),
    icon: Icons.rectangle_rounded,
    category: 'surface_filling',
    applicableSurfaces: [ToothSurface.mesial, ToothSurface.distal],
  ),
  ToothCondition.sealant: const ConditionConfig(
    name: 'مانع تسوس',
    color: Color(0xFF0891B2),
    lightColor: Color(0xFFCFFAFE),
    darkColor: Color(0xFF164E63),
    icon: Icons.shield_rounded,
    category: 'prevention',
    applicableSurfaces: [ToothSurface.occlusal],
  ),
  ToothCondition.gingivitis: const ConditionConfig(
    name: 'التهاب لثة',
    color: Color(0xFFE11D48),
    lightColor: Color(0xFFFFE4E6),
    darkColor: Color(0xFF881337),
    icon: Icons.healing_rounded,
    category: 'periodontal',
  ),
  ToothCondition.periodontitis: const ConditionConfig(
    name: 'التهاب دواعم السن',
    color: Color(0xFFBE123C),
    lightColor: Color(0xFFFFE4E6),
    darkColor: Color(0xFF4C0519),
    icon: Icons.dangerous_rounded,
    category: 'periodontal',
  ),
  ToothCondition.abscess: const ConditionConfig(
    name: 'خراج',
    color: Color(0xFF991B1B),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF450A0A),
    icon: Icons.coronavirus_rounded,
    category: 'infection',
  ),
  ToothCondition.crownFracture: const ConditionConfig(
    name: 'كسر تاج السن',
    color: Color(0xFFB91C1C),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF450A0A),
    icon: Icons.broken_image_rounded,
    category: 'trauma',
  ),
  ToothCondition.rootFracture: const ConditionConfig(
    name: 'كسر جذر',
    color: Color(0xFF7F1D1D),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF450A0A),
    icon: Icons.bolt_rounded,
    category: 'trauma',
  ),
  ToothCondition.bridge: const ConditionConfig(
    name: 'جسر تعويضي',
    color: Color(0xFFB45309),
    lightColor: Color(0xFFFEF3C7),
    darkColor: Color(0xFF78350F),
    icon: Icons.horizontal_split_rounded,
    category: 'prosthesis',
  ),
  ToothCondition.denture: const ConditionConfig(
    name: 'طقم أسنان',
    color: Color(0xFFA16207),
    lightColor: Color(0xFFFEF3C7),
    darkColor: Color(0xFF713F12),
    icon: Icons.grid_view_rounded,
    category: 'prosthesis',
  ),
  ToothCondition.postCore: const ConditionConfig(
    name: 'وتد ولب',
    color: Color(0xFF6D28D9),
    lightColor: Color(0xFFEDE9FE),
    darkColor: Color(0xFF4C1D95),
    icon: Icons.vertical_align_bottom_rounded,
    category: 'endodontics',
  ),
  ToothCondition.pulpitis: const ConditionConfig(
    name: 'التهاب لب السن',
    color: Color(0xFF9333EA),
    lightColor: Color(0xFFF3E8FF),
    darkColor: Color(0xFF581C87),
    icon: Icons.local_fire_department_rounded,
    category: 'endodontics',
  ),
  ToothCondition.pulpNecrosis: const ConditionConfig(
    name: 'موت لب السن',
    color: Color(0xFF581C87),
    lightColor: Color(0xFFF3E8FF),
    darkColor: Color(0xFF3B0764),
    icon: Icons.dangerous_outlined,
    category: 'endodontics',
  ),
  ToothCondition.attrition: const ConditionConfig(
    name: 'سحل الأسنان',
    color: Color(0xFFD97706),
    lightColor: Color(0xFFFFEDD5),
    darkColor: Color(0xFF78350F),
    icon: Icons.horizontal_rule_rounded,
    category: 'wear',
  ),
  ToothCondition.malocclusion: const ConditionConfig(
    name: 'سوء إطباق',
    color: Color(0xFF0369A1),
    lightColor: Color(0xFFE0F2FE),
    darkColor: Color(0xFF0C4A6E),
    icon: Icons.compare_arrows_rounded,
    category: 'orthodontic',
  ),
  ToothCondition.bruxism: const ConditionConfig(
    name: 'طحن الأسنان',
    color: Color(0xFFCA8A04),
    lightColor: Color(0xFFFEF9C3),
    darkColor: Color(0xFF713F12),
    icon: Icons.sync_problem_rounded,
    category: 'wear',
  ),
  ToothCondition.retainedRoot: const ConditionConfig(
    name: 'جذر متبقي',
    color: Color(0xFF57534E),
    lightColor: Color(0xFFF5F5F4),
    darkColor: Color(0xFF292524),
    icon: Icons.category_rounded,
    category: 'surgery',
  ),
  ToothCondition.cyst: const ConditionConfig(
    name: 'كيس سني',
    color: Color(0xFF15803D),
    lightColor: Color(0xFFDCFCE7),
    darkColor: Color(0xFF14532D),
    icon: Icons.circle_outlined,
    category: 'surgery',
  ),
  ToothCondition.bleeding: const ConditionConfig(
    name: 'نزيف لثوي',
    color: Color(0xFFDC2626),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF7F1D1D),
    icon: Icons.opacity_rounded,
    category: 'periodontal',
  ),
  ToothCondition.sensitivity: const ConditionConfig(
    name: 'حساسية الأسنان',
    color: Color(0xFF0EA5E9),
    lightColor: Color(0xFFE0F2FE),
    darkColor: Color(0xFF0C4A6E),
    icon: Icons.ac_unit_rounded,
    category: 'other',
  ),
  ToothCondition.orthodonticBracket: const ConditionConfig(
    name: 'مشبك تقويم',
    color: Color(0xFF4F46E5),
    lightColor: Color(0xFFE0E7FF),
    darkColor: Color(0xFF312E81),
    icon: Icons.settings_input_component_rounded,
    category: 'orthodontic',
  ),
  ToothCondition.spacing: const ConditionConfig(
    name: 'تباعد الأسنان',
    color: Color(0xFF0891B2),
    lightColor: Color(0xFFCFFAFE),
    darkColor: Color(0xFF164E63),
    icon: Icons.swap_horizontal_circle_rounded,
    category: 'orthodontic',
  ),
  ToothCondition.crowding: const ConditionConfig(
    name: 'ازدحام الأسنان',
    color: Color(0xFF7C2D12),
    lightColor: Color(0xFFFFEDD5),
    darkColor: Color(0xFF431407),
    icon: Icons.compress_rounded,
    category: 'orthodontic',
  ),
  ToothCondition.temporaryFilling: const ConditionConfig(
    name: 'حشوة مؤقتة',
    color: Color(0xFF60A5FA),
    lightColor: Color(0xFFDBEAFE),
    darkColor: Color(0xFF1E3A8A),
    icon: Icons.pending_rounded,
    category: 'restoration',
  ),
  ToothCondition.temporaryCrown: const ConditionConfig(
    name: 'تاج مؤقت',
    color: Color(0xFFFBBF24),
    lightColor: Color(0xFFFEF3C7),
    darkColor: Color(0xFF78350F),
    icon: Icons.hourglass_top_rounded,
    category: 'prosthesis',
  ),
  ToothCondition.recurrentCaries: const ConditionConfig(
    name: 'تسوس ثانوي (تحت حشوة)',
    color: Color(0xFFB91C1C),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF450A0A),
    icon: Icons.replay_circle_filled_rounded,
    category: 'caries',
  ),
  ToothCondition.rootResorption: const ConditionConfig(
    name: 'ارتشاف جذري',
    color: Color(0xFF9A3412),
    lightColor: Color(0xFFFFEDD5),
    darkColor: Color(0xFF431407),
    icon: Icons.arrow_downward_rounded,
    category: 'trauma',
  ),
  ToothCondition.ankylosis: const ConditionConfig(
    name: 'التحام سني عظمي',
    color: Color(0xFF44403C),
    lightColor: Color(0xFFF5F5F4),
    darkColor: Color(0xFF1C1917),
    icon: Icons.link_rounded,
    category: 'anomaly',
  ),
  ToothCondition.gingivalRecession: const ConditionConfig(
    name: 'انحسار لثوي',
    color: Color(0xFFDB2777),
    lightColor: Color(0xFFFCE7F3),
    darkColor: Color(0xFF831843),
    icon: Icons.vertical_align_top_rounded,
    category: 'periodontal',
  ),
  ToothCondition.periodontalPocket: const ConditionConfig(
    name: 'جيب لثوي',
    color: Color(0xFFA21CAF),
    lightColor: Color(0xFFFAE8FF),
    darkColor: Color(0xFF581C87),
    icon: Icons.vertical_align_bottom_rounded,
    category: 'periodontal',
  ),
  ToothCondition.splinting: const ConditionConfig(
    name: 'تثبيت أسنان (Splint)',
    color: Color(0xFF0369A1),
    lightColor: Color(0xFFE0F2FE),
    darkColor: Color(0xFF0C4A6E),
    icon: Icons.link_rounded,
    category: 'periodontal',
  ),
  ToothCondition.nightGuard: const ConditionConfig(
    name: 'واقي ليلي',
    color: Color(0xFF7DD3FC),
    lightColor: Color(0xFFE0F2FE),
    darkColor: Color(0xFF0C4A6E),
    icon: Icons.nightlight_round,
    category: 'prevention',
  ),
  ToothCondition.spaceMaintainer: const ConditionConfig(
    name: 'حافظ مسافة',
    color: Color(0xFF6D28D9),
    lightColor: Color(0xFFEDE9FE),
    darkColor: Color(0xFF4C1D95),
    icon: Icons.space_bar_rounded,
    category: 'orthodontic',
  ),
  ToothCondition.apicoectomy: const ConditionConfig(
    name: 'قطع ذروة الجذر',
    color: Color(0xFF7C3AED),
    lightColor: Color(0xFFEDE9FE),
    darkColor: Color(0xFF4C1D95),
    icon: Icons.content_cut_rounded,
    category: 'surgery',
  ),
  ToothCondition.frenectomy: const ConditionConfig(
    name: 'استئصال لجام',
    color: Color(0xFFDC2626),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF7F1D1D),
    icon: Icons.cut_rounded,
    category: 'surgery',
  ),
  ToothCondition.overeruption: const ConditionConfig(
    name: 'بزوغ زائد',
    color: Color(0xFF4338CA),
    lightColor: Color(0xFFE0E7FF),
    darkColor: Color(0xFF312E81),
    icon: Icons.arrow_upward_rounded,
    category: 'anomaly',
  ),
  ToothCondition.ectopicEruption: const ConditionConfig(
    name: 'بزوغ خارج مكانه',
    color: Color(0xFF3730A3),
    lightColor: Color(0xFFE0E7FF),
    darkColor: Color(0xFF1E1B4B),
    icon: Icons.explore_off_rounded,
    category: 'anomaly',
  ),
  ToothCondition.toothWear: const ConditionConfig(
    name: 'تآكل عام بالتاج',
    color: Color(0xFFC2410C),
    lightColor: Color(0xFFFFEDD5),
    darkColor: Color(0xFF7C2D12),
    icon: Icons.blur_circular_rounded,
    category: 'wear',
  ),
  ToothCondition.cracked: const ConditionConfig(
    name: 'شرخ بالسن (Cracked Tooth)',
    color: Color(0xFF991B1B),
    lightColor: Color(0xFFFEE2E2),
    darkColor: Color(0xFF450A0A),
    icon: Icons.timeline_rounded,
    category: 'trauma',
  ),
  ToothCondition.overhang: const ConditionConfig(
    name: 'زيادة حشوة (Overhang)',
    color: Color(0xFF1D4ED8),
    lightColor: Color(0xFFDBEAFE),
    darkColor: Color(0xFF1E3A8A),
    icon: Icons.unfold_more_rounded,
    category: 'restoration',
  ),
  ToothCondition.openContact: const ConditionConfig(
    name: 'فراغ تماسي (Open Contact)',
    color: Color(0xFF0891B2),
    lightColor: Color(0xFFCFFAFE),
    darkColor: Color(0xFF164E63),
    icon: Icons.format_indent_decrease_rounded,
    category: 'anomaly',
  ),
  ToothCondition.custom: const ConditionConfig(
    name: 'حالة مخصصة',
    color: Color(0xFF6B7280),
    lightColor: Color(0xFFF3F4F6),
    darkColor: Color(0xFF1F2937),
    icon: Icons.edit_note_rounded,
    category: 'custom',
  ),
};

final Map<ToothSurface, String> surfaceNames = {
  ToothSurface.occlusal: 'سطحي / قاطع',
  ToothSurface.mesial: 'قريب (Mesial)',
  ToothSurface.distal: 'بعيد (Distal)',
  ToothSurface.buccal: 'وجهي (Buccal)',
  ToothSurface.lingual: 'لساني (Lingual)',
  ToothSurface.cervical: 'عنقي (Cervical)',
};

final Map<String, String> categoryNames = {
  'healthy': 'سليم',
  'caries': 'تسوس',
  'surface_caries': 'تسوس سطحي',
  'restoration': 'ترميم',
  'surface_filling': 'حشوات سطحية',
  'endodontics': 'علاج عصب',
  'prosthesis': 'تعويضات',
  'surgery': 'جراحة',
  'missing': 'مفقود',
  'trauma': 'إصابات',
  'wear': 'تآكل',
  'periodontal': 'دواعم السن',
  'infection': 'التهابات',
  'aesthetic': 'تجميل',
  'development': 'تكوين',
  'anomaly': 'حالات شاذة',
  'orthodontic': 'تقويم',
  'prevention': 'وقاية',
  'other': 'أخرى',
  'custom': 'مخصص',
};

const List<String> categoryOrder = [
  'healthy',
  'caries',
  'surface_caries',
  'restoration',
  'surface_filling',
  'endodontics',
  'prosthesis',
  'surgery',
  'missing',
  'trauma',
  'wear',
  'periodontal',
  'infection',
  'aesthetic',
  'development',
  'anomaly',
  'orthodontic',
  'prevention',
  'other',
  'custom',
];

List<MapEntry<ToothCondition, ConditionConfig>> get sortedConditionEntries {
  final entries = conditionConfigs.entries.toList();
  entries.sort((a, b) {
    final ai = categoryOrder.indexOf(a.value.category);
    final bi = categoryOrder.indexOf(b.value.category);
    return (ai == -1 ? 999 : ai).compareTo(bi == -1 ? 999 : bi);
  });
  return entries;
}

// ═══════════════════════════════════════════════════════════════════════════════
//  FDI CONSTANTS
// ═══════════════════════════════════════════════════════════════════════════════

class FDIChart {
  static const List<int> adultUpperRight = [18, 17, 16, 15, 14, 13, 12, 11];
  static const List<int> adultUpperLeft = [21, 22, 23, 24, 25, 26, 27, 28];
  static const List<int> adultLowerLeft = [31, 32, 33, 34, 35, 36, 37, 38];
  static const List<int> adultLowerRight = [48, 47, 46, 45, 44, 43, 42, 41];

  static const List<int> childUpperRight = [55, 54, 53, 52, 51];
  static const List<int> childUpperLeft = [61, 62, 63, 64, 65];
  static const List<int> childLowerLeft = [71, 72, 73, 74, 75];
  static const List<int> childLowerRight = [85, 84, 83, 82, 81];

  static List<int> getAllAdultTeeth() => [
        ...adultUpperRight,
        ...adultUpperLeft,
        ...adultLowerLeft,
        ...adultLowerRight,
      ];

  static List<int> getAllChildTeeth() => [
        ...childUpperRight,
        ...childUpperLeft,
        ...childLowerLeft,
        ...childLowerRight,
      ];

  static int getQuadrant(int toothNumber) => toothNumber ~/ 10;

  static bool isRightSide(int toothNumber) {
    final q = getQuadrant(toothNumber);
    return q == 1 || q == 4;
  }

  static bool isUpper(int toothNumber) {
    final q = getQuadrant(toothNumber);
    return q == 1 || q == 2;
  }

  static bool isAdult(int toothNumber) => toothNumber >= 11;

  static ToothType getToothType(int toothNumber) {
    final lastDigit = toothNumber % 10;
    final isAdultTooth = isAdult(toothNumber);

    if (isAdultTooth) {
      if (lastDigit == 1 || lastDigit == 2) return ToothType.incisor;
      if (lastDigit == 3) return ToothType.canine;
      if (lastDigit == 4 || lastDigit == 5) return ToothType.premolar;
      return ToothType.molar;
    } else {
      if (lastDigit == 1 || lastDigit == 2) return ToothType.molar;
      if (lastDigit == 3) return ToothType.canine;
      return ToothType.incisor;
    }
  }
}

enum ToothType { incisor, canine, premolar, molar }

enum PatientAgeType { adult, child }

// ═══════════════════════════════════════════════════════════════════════════════
//  THEME & COLORS
// ═══════════════════════════════════════════════════════════════════════════════

class DentalTheme {
  static const Color primary = Color(0xFF2563EB);
  static const Color primaryLight = Color(0xFF3B82F6);
  static const Color secondary = Color(0xFF10B981);
  static const Color accent = Color(0xFF8B5CF6);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFDC2626);
  static const Color info = Color(0xFF0891B2);

  static const Color enamelLight = Color(0xFFFDFCFA);
  static const Color enamelDark = Color(0xFFE8E4DF);
  static const Color enamelShadow = Color(0xFFD4CFC8);
  static const Color dentin = Color(0xFFF5F0EB);
  static const Color gumPink = Color(0xFFFCA5A5);
  static const Color gumDark = Color(0xFFDC2626);

  static const Color bgLight = Color(0xFFF8FAFC);
  static const Color bgDark = Color(0xFF0F172A);
  static const Color surfaceLight = Colors.white;
  static const Color surfaceDark = Color(0xFF1E293B);
  static const Color textLight = Color(0xFF1E293B);
  static const Color textDark = Color(0xFFF1F5F9);
  static const Color textMutedLight = Color(0xFF94A3B8);
  static const Color textMutedDark = Color(0xFF64748B);
}

// ═══════════════════════════════════════════════════════════════════════════════
//  MAIN WIDGET
// ═══════════════════════════════════════════════════════════════════════════════

class DentalChartTab extends ConsumerStatefulWidget {
  final Map<String, dynamic> patient;
  const DentalChartTab({super.key, required this.patient});

  @override
  ConsumerState<DentalChartTab> createState() => _DentalChartTabState();
}

class _DentalChartTabState extends ConsumerState<DentalChartTab>
    with TickerProviderStateMixin {
  bool _loading = true;
  PatientAgeType _patientType = PatientAgeType.adult;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    );
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _determinePatientType();
    _loadTreatments();
  }

  void _determinePatientType() {
    final birthDateStr = widget.patient['birth_date']?.toString();
    if (birthDateStr != null && birthDateStr.isNotEmpty) {
      try {
        final birthDate = DateTime.parse(birthDateStr);
        final age = DateTime.now().difference(birthDate).inDays ~/ 365;
        setState(() {
          _patientType = age < 12 ? PatientAgeType.child : PatientAgeType.adult;
        });
      } catch (_) {
        setState(() => _patientType = PatientAgeType.adult);
      }
    }
  }

  Future<void> _loadTreatments() async {
    try {
      final response = await Supabase.instance.client
          .from('treatments')
          .select('*')
          .eq('patient_id', widget.patient['id'])
          .order('created_at', ascending: false);

      Map<int, ToothRecord> toothMap = {};
      Map<int, Map<String, ToothRecord>> surfaceMap = {};

      for (var item in response) {
        final record = ToothRecord.fromMap(item);
        if (record.isSurfaceRecord) {
          surfaceMap.putIfAbsent(record.toothNumber, () => {});
          surfaceMap[record.toothNumber]![record.surface!] = record;
        } else {
          toothMap[record.toothNumber] = record;
        }
      }

      if (mounted) {
        ref.read(toothRecordsProvider.notifier).state = toothMap;
        ref.read(surfaceRecordsProvider.notifier).state = surfaceMap;
        setState(() => _loading = false);
        _fadeController.forward();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _showSnackBar('خطأ في تحميل البيانات: $e', isError: true);
      }
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final isDark = ref.read(isDarkModeProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor:
            isError ? const Color(0xFFDC2626) : const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(16),
        duration: Duration(seconds: isError ? 4 : 2),
        elevation: 8,
      ),
    );
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════════════════════════
  //  RESPONSIVE BUILD — Row on desktop, Column on mobile
  // ═══════════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final isDark = ref.watch(isDarkModeProvider);

    if (_loading) {
      return _buildLoading(isDark);
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? [DentalTheme.bgDark, const Color(0xFF1E293B)]
                : [DentalTheme.bgLight, const Color(0xFFEEF2FF)],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth > 800;
              final mq = MediaQuery.of(context);
              final safeHeight =
                  mq.size.height - mq.padding.top - mq.padding.bottom;

              // ✅ 1. منع الارتفاع من أن يصبح قيمة سالبة عند التصغير السريع
              final resolvedHeight = constraints.hasBoundedHeight
                  ? math.max(0.0, constraints.maxHeight)
                  : math.max(0.0, safeHeight);

              final mainContent = Column(
                children: [
                  _buildHeader(isDark),
                  _buildStatisticsBar(isDark),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _loadTreatments,
                      color: DentalTheme.primary,
                      backgroundColor:
                          isDark ? DentalTheme.surfaceDark : Colors.white,
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 4),
                        child: Column(
                          children: [
                            if (_patientType == PatientAgeType.adult) ...[
                              _buildJawSection(
                                title: 'الفك العلوي — الدائمة',
                                subtitle: 'Maxillary Arch',
                                icon: Icons.arrow_upward_rounded,
                                gradientColors: const [
                                  Color(0xFF3B82F6),
                                  Color(0xFF60A5FA)
                                ],
                                rightTeeth: FDIChart.adultUpperRight,
                                leftTeeth: FDIChart.adultUpperLeft,
                                isUpper: true,
                                isDark: isDark,
                              ),
                              const SizedBox(height: 8),
                              _buildMidlineDivider(isDark),
                              const SizedBox(height: 8),
                              _buildJawSection(
                                title: 'الفك السفلي — الدائمة',
                                subtitle: 'Mandibular Arch',
                                icon: Icons.arrow_downward_rounded,
                                gradientColors: const [
                                  Color(0xFF10B981),
                                  Color(0xFF34D399)
                                ],
                                rightTeeth: FDIChart.adultLowerRight,
                                leftTeeth: FDIChart.adultLowerLeft,
                                isUpper: false,
                                isDark: isDark,
                              ),
                            ] else ...[
                              _buildJawSection(
                                title: 'الفك العلوي — اللبنية',
                                subtitle: 'Maxillary Arch — Primary',
                                icon: Icons.arrow_upward_rounded,
                                gradientColors: const [
                                  Color(0xFF8B5CF6),
                                  Color(0xFFA78BFA)
                                ],
                                rightTeeth: FDIChart.childUpperRight,
                                leftTeeth: FDIChart.childUpperLeft,
                                isUpper: true,
                                isDark: isDark,
                              ),
                              const SizedBox(height: 8),
                              _buildMidlineDivider(isDark),
                              const SizedBox(height: 8),
                              _buildJawSection(
                                title: 'الفك السفلي — اللبنية',
                                subtitle: 'Mandibular Arch — Primary',
                                icon: Icons.arrow_downward_rounded,
                                gradientColors: const [
                                  Color(0xFFF59E0B),
                                  Color(0xFFFBBF24)
                                ],
                                rightTeeth: FDIChart.childLowerRight,
                                leftTeeth: FDIChart.childLowerLeft,
                                isUpper: false,
                                isDark: isDark,
                              ),
                            ],
                            const SizedBox(height: 8),
                            _buildLegend(isDark),
                            const SizedBox(height: 80),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );

              // ✅ 2. التعديل الجوهري: استخدام Flex للحفاظ على شجرة العناصر وعدم تدميرها
              return SizedBox(
                height: resolvedHeight,
                child: Flex(
                  direction: isWide ? Axis.horizontal : Axis.vertical,
                  textDirection: TextDirection.rtl,
                  children: [
                    Expanded(child: mainContent),
                    // ✅ 3. إضافة Flexible لحماية لوحة الأدوات من أخطاء تجاوز المساحة بالطول
                    Flexible(
                      flex: 0,
                      child: DentalToolsPanel(isDark: isDark),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildLoading(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? [DentalTheme.bgDark, const Color(0xFF1E293B)]
              : [DentalTheme.bgLight, const Color(0xFFEEF2FF)],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? DentalTheme.surfaceDark : Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(isDark ? 40 : 15),
                    blurRadius: 30,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: const CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(DentalTheme.primary),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'جاري تحميل مخطط الأسنان...',
              style: TextStyle(
                color: isDark
                    ? DentalTheme.textMutedDark
                    : DentalTheme.textMutedLight,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════════
  //  RESPONSIVE HEADER — Wrap for buttons to avoid overflow
  // ═══════════════════════════════════════════════════════════════════════════════
  Widget _buildHeader(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? DentalTheme.surfaceDark : Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 30 : 8),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(16),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isSmall = constraints.maxWidth < 400;
            return Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              spacing: 10,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            DentalTheme.primary,
                            DentalTheme.primaryLight
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: DentalTheme.primary.withAlpha(60),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.medical_services_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'مخطط الأسنان التشريحي',
                          style: TextStyle(
                            fontSize: isSmall ? 14 : 16,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? DentalTheme.textDark
                                : DentalTheme.textLight,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'FDI World Dental Federation',
                          style: TextStyle(
                            fontSize: 10,
                            color: isDark
                                ? DentalTheme.textMutedDark
                                : DentalTheme.textMutedLight,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildDarkModeToggle(isDark),
                    const SizedBox(width: 6),
                    _buildAgeToggle(isDark),
                    const SizedBox(width: 6),
                    Container(
                      decoration: BoxDecoration(
                        color:
                            isDark ? DentalTheme.bgDark : DentalTheme.bgLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: IconButton(
                        icon: Icon(
                          Icons.refresh_rounded,
                          color: isDark
                              ? DentalTheme.textMutedDark
                              : DentalTheme.textMutedLight,
                          size: 20,
                        ),
                        onPressed: () {
                          setState(() => _loading = true);
                          _loadTreatments();
                        },
                        tooltip: 'تحديث',
                        padding: const EdgeInsets.all(8),
                        constraints: const BoxConstraints(),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildDarkModeToggle(bool isDark) {
    return GestureDetector(
      onTap: () => ref.read(isDarkModeProvider.notifier).state = !isDark,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF334155) : DentalTheme.bgLight,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark ? const Color(0xFF475569) : const Color(0xFFE2E8F0),
          ),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Icon(
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            color: isDark ? const Color(0xFFFCD34D) : const Color(0xFF475569),
            size: 20,
            key: ValueKey(isDark),
          ),
        ),
      ),
    );
  }

  Widget _buildAgeToggle(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? const Color(0xFF475569) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildAgeChip('بالغين', PatientAgeType.adult, isDark),
          _buildAgeChip('اطفال', PatientAgeType.child, isDark),
        ],
      ),
    );
  }

  Widget _buildAgeChip(String label, PatientAgeType type, bool isDark) {
    final isSelected = _patientType == type;
    return InkWell(
      onTap: () => setState(() => _patientType = type),
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? DentalTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: DentalTheme.primary.withAlpha(50),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  )
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isSelected
                ? Colors.white
                : isDark
                    ? DentalTheme.textMutedDark
                    : DentalTheme.textMutedLight,
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════════
  //  RESPONSIVE STATISTICS BAR — Wrap instead of Row
  // ═══════════════════════════════════════════════════════════════════════════════
  Widget _buildStatisticsBar(bool isDark) {
    final allTeeth = _patientType == PatientAgeType.adult
        ? FDIChart.getAllAdultTeeth()
        : FDIChart.getAllChildTeeth();

    final toothRecords = ref.watch(toothRecordsProvider);
    final surfaceRecords = ref.watch(surfaceRecordsProvider);

    int healthy = 0, treated = 0, caries = 0, periodontal = 0, missing = 0;

    for (final tooth in allTeeth) {
      final record = toothRecords[tooth];
      final surfaces = surfaceRecords[tooth];

      if (record == null && (surfaces == null || surfaces.isEmpty)) {
        healthy++;
        continue;
      }

      if (record != null) {
        final type = record.treatmentType;
        final status = record.status;

        if (type == 'missing' || status == 'missing') {
          missing++;
        } else if (status == 'completed') {
          treated++;
        } else if (type.contains('Caries') || type == 'caries') {
          caries++;
        } else if ([
          'calculus',
          'mobility1',
          'mobility2',
          'mobility3',
          'furcation',
          'periapicalLesion'
        ].contains(type)) {
          periodontal++;
        } else {
          healthy++;
        }
      }

      if (surfaces != null) {
        for (final entry in surfaces.entries) {
          final sType = entry.value.treatmentType;
          if (sType.contains('Caries')) {
            if (!toothRecords.containsKey(tooth)) caries++;
          } else if (sType.contains('Filling') || sType == 'filled') {
            if (!toothRecords.containsKey(tooth)) treated++;
          }
        }
      }
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E293B), const Color(0xFF334155)]
              : [const Color(0xFFF8FAFC), const Color(0xFFEEF2FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 30 : 8),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceAround,
        spacing: 12,
        runSpacing: 10,
        children: [
          _buildStatItem('سليم', healthy, const Color(0xFF10B981),
              Icons.check_circle, isDark),
          _buildStatItem(
              'معالج', treated, const Color(0xFF3B82F6), Icons.healing, isDark),
          _buildStatItem(
              'تسوس', caries, const Color(0xFFDC2626), Icons.warning, isDark),
          _buildStatItem('لثوي', periodontal, const Color(0xFFF59E0B),
              Icons.medical_services, isDark),
          _buildStatItem('مفقود', missing, const Color(0xFF6B7280),
              Icons.remove_circle, isDark),
        ],
      ),
    );
  }

  Widget _buildStatItem(
      String label, int count, Color color, IconData icon, bool isDark) {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withAlpha(isDark ? 30 : 20),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color.withAlpha(isDark ? 50 : 40)),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(height: 4),
              Text(
                count.toString(),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: isDark ? DentalTheme.textMutedDark : Colors.grey[600],
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMidlineDivider(bool isDark) {
    return Container(
      width: double.infinity,
      height: 2,
      margin: const EdgeInsets.symmetric(horizontal: 60),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.transparent,
            isDark ? const Color(0xFF475569) : Colors.grey.shade300,
            isDark ? const Color(0xFF64748B) : const Color(0xFFCBD5E1),
            isDark ? const Color(0xFF475569) : Colors.grey.shade300,
            Colors.transparent,
          ],
        ),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════════
  //  RESPONSIVE JAW SECTION — Dynamic tooth size via LayoutBuilder
  // ═══════════════════════════════════════════════════════════════════════════════
  Widget _buildJawSection({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Color> gradientColors,
    required List<int> rightTeeth,
    required List<int> leftTeeth,
    required bool isUpper,
    required bool isDark,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth - 32;
        final totalSlots = rightTeeth.length + leftTeeth.length + 1;
        final slotWidth = (availableWidth / totalSlots).clamp(24.0, 40.0);
        final slotHeight = slotWidth * 1.33;
        final toothSize = Size(slotWidth, slotHeight);

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isDark ? DentalTheme.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(isDark ? 40 : 6),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: gradientColors,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: gradientColors[0].withAlpha(60),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(icon, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? DentalTheme.textDark
                              : DentalTheme.textLight,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 9,
                          color: isDark
                              ? DentalTheme.textMutedDark
                              : DentalTheme.textMutedLight,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const SizedBox(width: 2),
                    ...rightTeeth.map((t) =>
                        _buildToothWidget(t, isUpper, isDark, toothSize)),
                    Container(
                      width: 22,
                      height: isUpper ? 42 : 36,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isDark
                              ? [
                                  const Color(0xFF334155),
                                  const Color(0xFF475569),
                                  const Color(0xFF334155)
                                ]
                              : [
                                  Colors.grey.shade200,
                                  Colors.grey.shade300,
                                  Colors.grey.shade200
                                ],
                        ),
                        borderRadius: BorderRadius.circular(3),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(isDark ? 30 : 8),
                            blurRadius: 3,
                          ),
                        ],
                      ),
                    ),
                    ...leftTeeth.map((t) =>
                        _buildToothWidget(t, isUpper, isDark, toothSize)),
                    const SizedBox(width: 2),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _buildToothTooltip(
    int toothNumber,
    ToothRecord? record,
    Map<String, ToothRecord>? surfaces,
  ) {
    final parts = <String>[];

    if (record != null) {
      final name = _getConditionName(record.treatmentType);
      parts.add('قمنا بعمل $name بالسن رقم $toothNumber');
    }

    if (surfaces != null && surfaces.isNotEmpty) {
      for (final entry in surfaces.entries) {
        final surfaceLabel = surfaceNames.entries
            .firstWhere(
              (e) => e.key.toString().split('.').last == entry.key,
              orElse: () => MapEntry(ToothSurface.occlusal, entry.key),
            )
            .value;
        final condName = _getConditionName(entry.value.treatmentType);
        parts.add('$condName في السطح $surfaceLabel');
      }
    }

    if (parts.isEmpty) {
      return 'السن رقم $toothNumber — سليم، لا توجد حالات مسجلة';
    }
    return parts.join('\n');
  }

  // ═══════════════════════════════════════════════════════════════════════════════
  //  TOOTH WIDGET — Accepts dynamic [toothSize]
  // ═══════════════════════════════════════════════════════════════════════════════
  Widget _buildToothWidget(int toothNumber, bool isUpper, bool isDark,
      [Size? toothSize]) {
    final size = toothSize ?? const Size(36, 48);

    final toothRecords = ref.watch(toothRecordsProvider);
    final surfaceRecords = ref.watch(surfaceRecordsProvider);
    final selectedTeeth = ref.watch(selectedTeethProvider);

    final record = toothRecords[toothNumber];
    final surfaces = surfaceRecords[toothNumber];
    final isSelected = selectedTeeth.contains(toothNumber);
    final hasData = record != null || (surfaces != null && surfaces.isNotEmpty);

    return ToothDropTarget(
      toothNumber: toothNumber,
      isUpper: isUpper,
      isDark: isDark,
      onDrop: (condition, toothNum) {
        showDialog(
          context: context,
          builder: (context) => QuickApplyDialog(
            toothNumber: toothNum,
            condition: condition,
            isDark: isDark,
            onConfirm: () {
              Navigator.pop(context);
              _applyQuickCondition(condition, toothNum);
            },
          ),
        );
      },
      child: RepaintBoundary(
        child: Tooltip(
          message: _buildToothTooltip(toothNumber, record, surfaces),
          waitDuration: const Duration(milliseconds: 400),
          textStyle: const TextStyle(color: Colors.white, fontSize: 11),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF0F172A).withAlpha(235)
                : const Color(0xFF1E293B).withAlpha(235),
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _onToothTap(toothNumber),
              onLongPress: () => _showToothDetails(toothNumber, isDark),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                decoration: BoxDecoration(
                  color: isSelected
                      ? DentalTheme.primary.withAlpha(isDark ? 30 : 15)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: isSelected
                      ? Border.all(color: DentalTheme.primary, width: 2)
                      : null,
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color:
                                DentalTheme.primary.withAlpha(isDark ? 60 : 40),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? DentalTheme.primary.withAlpha(isDark ? 40 : 20)
                            : hasData
                                ? _getStatusColor(record?.treatmentType, isDark)
                                    .withAlpha(isDark ? 30 : 15)
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '$toothNumber',
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                          color: isSelected
                              ? DentalTheme.primary
                              : hasData
                                  ? _getStatusColor(
                                      record?.treatmentType, isDark)
                                  : isDark
                                      ? DentalTheme.textMutedDark
                                      : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    AnimatedScale(
                      scale: isSelected ? 1.08 : 1.0,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutBack,
                      child: Container(
                        decoration: BoxDecoration(
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: DentalTheme.primary
                                        .withAlpha(isDark ? 80 : 60),
                                    blurRadius: 12,
                                    spreadRadius: 1,
                                  )
                                ]
                              : hasData
                                  ? [
                                      BoxShadow(
                                        color: _getStatusColor(
                                                record?.treatmentType, isDark)
                                            .withAlpha(isDark ? 60 : 40),
                                        blurRadius: 8,
                                        spreadRadius: 1,
                                      )
                                    ]
                                  : null,
                        ),
                        child: CustomPaint(
                          size: size,
                          painter: UltraRealisticToothPainter(
                            toothNumber: toothNumber,
                            record: record,
                            isSelected: isSelected,
                            isUpper: isUpper,
                            surfaces: surfaces,
                            showSurfaces: false,
                            isDark: isDark,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    if (hasData)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: _getStatusColor(record?.treatmentType, isDark),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color:
                                  _getStatusColor(record?.treatmentType, isDark)
                                      .withAlpha(isDark ? 120 : 80),
                              blurRadius: 5,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      )
                    else
                      const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String? treatmentType, bool isDark) {
    if (treatmentType == null) return const Color(0xFF10B981);
    for (final entry in conditionConfigs.entries) {
      if (entry.key.name == treatmentType ||
          entry.key.toString().split('.').last == treatmentType) {
        return isDark ? entry.value.darkColor : entry.value.color;
      }
    }
    return const Color(0xFF10B981);
  }

  void _onToothTap(int toothNumber) {
    final selectedNotifier = ref.read(selectedTeethProvider.notifier);
    final current = ref.read(selectedTeethProvider);

    if (current.contains(toothNumber)) {
      selectedNotifier.state = {...current}..remove(toothNumber);
    } else {
      selectedNotifier.state = {...current, toothNumber};
    }

    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted && ref.read(selectedTeethProvider).contains(toothNumber)) {
        _showUnifiedDialog(toothNumber);
      }
    });
  }

  // ═══════════════════════════════════════════════════════════════════════════════
  //  RESPONSIVE BOTTOM SHEET — Dynamic initial/min sizes based on screen height
  // ═══════════════════════════════════════════════════════════════════════════════
  void _showUnifiedDialog(int toothNumber) {
    final toothRecords = ref.read(toothRecordsProvider);
    final surfaceRecords = ref.read(surfaceRecordsProvider);
    final record = toothRecords[toothNumber];
    final surfaces = surfaceRecords[toothNumber];
    final isDark = ref.read(isDarkModeProvider);

    final mq = MediaQuery.of(context);
    final height = mq.size.height;
    final initialSize = height > 800 ? 0.85 : 0.75;
    final minSize = height > 800 ? 0.5 : 0.4;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: initialSize,
        minChildSize: minSize,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, controller) => UnifiedTreatmentDialog(
          toothNumber: toothNumber,
          record: record,
          surfaces: surfaces,
          patientId: widget.patient['id'].toString(),
          isDark: isDark,
          onSaved: () {
            ref.read(selectedTeethProvider.notifier).state = {};
            _loadTreatments();
            _showSnackBar('تم حفظ التغييرات بنجاح');
          },
        ),
      ),
    );
  }

  void _showToothDetails(int toothNumber, bool isDark) {
    final toothRecords = ref.read(toothRecordsProvider);
    final surfaceRecords = ref.read(surfaceRecordsProvider);
    final record = toothRecords[toothNumber];
    final surfaces = surfaceRecords[toothNumber];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? DentalTheme.surfaceDark : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: DentalTheme.primary.withAlpha(isDark ? 30 : 15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.info_outline,
                  color: DentalTheme.primary, size: 20),
            ),
            const SizedBox(width: 10),
            Text(
              'تفاصيل السن $toothNumber',
              style: TextStyle(
                color: isDark ? DentalTheme.textDark : DentalTheme.textLight,
                fontSize: 16,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (record == null && (surfaces == null || surfaces.isEmpty))
                Center(
                  child: Column(
                    children: [
                      Icon(Icons.sentiment_satisfied_alt,
                          size: 40, color: Colors.grey[400]),
                      const SizedBox(height: 10),
                      Text(
                        'لا توجد علاجات مسجلة لهذا السن.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: isDark
                              ? DentalTheme.textMutedDark
                              : DentalTheme.textMutedLight,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                if (record != null) ...[
                  _buildDetailCard(
                    'الحالة العامة',
                    _getConditionName(record.treatmentType),
                    _getStatusColor(record.treatmentType, isDark),
                    isDark,
                  ),
                  _buildDetailCard(
                    'الحالة',
                    _getStatusLabel(record.status),
                    record.status == 'completed'
                        ? const Color(0xFF10B981)
                        : const Color(0xFFF59E0B),
                    isDark,
                  ),
                  _buildDetailCard(
                    'التاريخ',
                    _formatDate(record.createdAt),
                    DentalTheme.primary,
                    isDark,
                  ),
                  if (record.notes != null && record.notes!.isNotEmpty)
                    _buildDetailCard('ملاحظات', record.notes!,
                        const Color(0xFF8B5CF6), isDark),
                ],
                if (surfaces != null && surfaces.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: DentalTheme.primary.withAlpha(isDark ? 30 : 15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.layers,
                            color: DentalTheme.primary, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'حالات الأسطح:',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: DentalTheme.primary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...surfaces.entries.map((e) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1E293B)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF334155)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: _getStatusColor(
                                  e.value.treatmentType, isDark),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: _getStatusColor(
                                          e.value.treatmentType, isDark)
                                      .withAlpha(100),
                                  blurRadius: 6,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  surfaceNames.entries
                                      .firstWhere(
                                        (se) =>
                                            se.key.toString().split('.').last ==
                                            e.key,
                                        orElse: () => const MapEntry(
                                            ToothSurface.occlusal, 'سطحي'),
                                      )
                                      .value,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? DentalTheme.textDark
                                        : DentalTheme.textLight,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _getConditionName(e.value.treatmentType),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDark
                                        ? DentalTheme.textMutedDark
                                        : Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: e.value.status == 'completed'
                                  ? const Color(0xFF10B981)
                                      .withAlpha(isDark ? 30 : 15)
                                  : const Color(0xFFF59E0B)
                                      .withAlpha(isDark ? 30 : 15),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              _getStatusLabel(e.value.status),
                              style: TextStyle(
                                fontSize: 11,
                                color: e.value.status == 'completed'
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFF59E0B),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              foregroundColor: DentalTheme.primary,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: const Text('إغلاق',
                style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailCard(
      String label, String value, Color color, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '$label: ',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isDark ? DentalTheme.textMutedDark : Colors.grey[600],
              fontSize: 13,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: isDark ? DentalTheme.textDark : DentalTheme.textLight,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getConditionName(String? type) {
    for (final entry in conditionConfigs.entries) {
      if (entry.key.toString().split('.').last == type) return entry.value.name;
    }
    return type ?? 'غير معروف';
  }

  String _getStatusLabel(String? status) {
    return switch (status) {
      'active' => 'قيد العلاج',
      'completed' => 'مكتمل',
      'planned' => 'مخطط',
      'missing' => 'مفقود',
      _ => status ?? 'غير محدد',
    };
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  Widget _buildLegend(bool isDark) {
    final mainConditions = [
      ToothCondition.healthy,
      ToothCondition.caries,
      ToothCondition.filled,
      ToothCondition.rootCanal,
      ToothCondition.crown,
      ToothCondition.implant,
      ToothCondition.missing,
      ToothCondition.calculus,
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? DentalTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 40 : 6),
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
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: DentalTheme.primary.withAlpha(isDark ? 30 : 15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.palette,
                    color: DentalTheme.primary, size: 16),
              ),
              const SizedBox(width: 8),
              Text(
                'مفتاح الألوان',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color:
                      isDark ? DentalTheme.textDark : const Color(0xFF475569),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: mainConditions
                .map((c) => _buildLegendChip(conditionConfigs[c]!, isDark))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendChip(ConditionConfig config, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? config.darkColor.withAlpha(40) : config.lightColor,
        border: Border.all(
          color: isDark
              ? config.darkColor.withAlpha(80)
              : config.color.withAlpha(60),
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isDark ? config.darkColor : config.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            config.name,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isDark ? DentalTheme.textDark : Colors.grey[800],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _applyQuickCondition(
    DraggableCondition condition,
    int toothNumber,
  ) async {
    try {
      final user = ref.read(authStateProvider).valueOrNull;
      if (user == null) throw Exception('المستخدم غير مسجل');

      final authService = AuthService();
      final doctorId =
          await authService.doctorQueryId(user.authId, user.doctorId);

      await Supabase.instance.client
          .from('treatments')
          .delete()
          .eq('patient_id', widget.patient['id'])
          .eq('tooth_number', toothNumber)
          .isFilter('surface', null);

      await Supabase.instance.client.from('treatments').insert({
        'patient_id': widget.patient['id'],
        'doctor_id': doctorId,
        'tooth_number': toothNumber,
        'treatment_type': condition.id,
        'status': 'active',
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });

      _loadTreatments();
      _showSnackBar('تم تطبيق ${condition.name} على السن $toothNumber');
    } catch (e) {
      _showSnackBar('خطأ: $e', isError: true);
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  UNIFIED TREATMENT DIALOG — Responsive with ListView & LayoutBuilder
// ═══════════════════════════════════════════════════════════════════════════════

class UnifiedTreatmentDialog extends ConsumerStatefulWidget {
  final int toothNumber;
  final ToothRecord? record;
  final Map<String, ToothRecord>? surfaces;
  final String patientId;
  final bool isDark;
  final VoidCallback onSaved;

  const UnifiedTreatmentDialog({
    super.key,
    required this.toothNumber,
    this.record,
    this.surfaces,
    required this.patientId,
    required this.isDark,
    required this.onSaved,
  });

  @override
  ConsumerState<UnifiedTreatmentDialog> createState() =>
      _UnifiedTreatmentDialogState();
}

class _UnifiedTreatmentDialogState extends ConsumerState<UnifiedTreatmentDialog>
    with TickerProviderStateMixin {
  late TabController _tabController;
  bool _saving = false;

  ToothCondition? _selectedFullCondition;
  String _fullStatus = 'active';
  String? _customFullConditionName;
  final _customFullController = TextEditingController();
  bool _showCustomFull = false;

  String? _selectedSurface;
  ToothCondition? _selectedSurfaceCondition;
  String _surfaceStatus = 'active';
  String? _customSurfaceConditionName;
  final _customSurfaceController = TextEditingController();
  bool _showCustomSurface = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);

    if (widget.record != null) {
      _selectedFullCondition =
          _conditionFromString(widget.record!.treatmentType);
      if (_selectedFullCondition == null) {
        _customFullConditionName = widget.record!.treatmentType;
        _showCustomFull = true;
      }
      _fullStatus = widget.record!.status;
    } else {
      final lastCondition = ref.read(lastUsedConditionProvider);
      final lastStatus = ref.read(lastUsedStatusProvider);
      if (lastCondition != null) {
        _selectedFullCondition = lastCondition;
        _fullStatus = lastStatus;
      }
    }

    final lastSurfaceCondition = ref.read(lastUsedSurfaceConditionProvider);
    if (lastSurfaceCondition != null) {
      _selectedSurfaceCondition = lastSurfaceCondition;
      _surfaceStatus = ref.read(lastUsedSurfaceStatusProvider);
    }
  }

  ToothCondition? _conditionFromString(String? type) {
    if (type == null) return null;
    for (final entry in conditionConfigs.entries) {
      if (entry.key.toString().split('.').last == type) return entry.key;
    }
    return null;
  }

  @override
  void dispose() {
    _tabController.dispose();
    _customFullController.dispose();
    _customSurfaceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isUpper = FDIChart.isUpper(widget.toothNumber);
    final type = FDIChart.getToothType(widget.toothNumber);

    return Container(
      decoration: BoxDecoration(
        color: widget.isDark ? DentalTheme.surfaceDark : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: widget.isDark
                  ? const Color(0xFF475569)
                  : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          _buildHeader(isUpper, type),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: widget.isDark
                  ? const Color(0xFF1E293B)
                  : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [DentalTheme.primary, DentalTheme.primaryLight],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: DentalTheme.primary.withAlpha(50),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              labelColor: Colors.white,
              unselectedLabelColor: widget.isDark
                  ? DentalTheme.textMutedDark
                  : const Color(0xFF64748B),
              labelStyle:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              unselectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              dividerColor: Colors.transparent,
              tabs: const [
                Tab(text: 'حالة كاملة'),
                Tab(text: 'أسطح السن'),
                Tab(text: 'الجزئين'),
              ],
            ),
          ),
          Divider(
              height: 1,
              color: widget.isDark
                  ? const Color(0xFF334155)
                  : const Color(0xFFE2E8F0)),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildFullToothTab(),
                _buildSurfaceTab(isUpper, type),
                _buildCombinedTab(),
              ],
            ),
          ),
          _buildActionButtons(),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════════
  //  RESPONSIVE HEADER — Column layout on narrow screens
  // ═══════════════════════════════════════════════════════════════════════════════
  Widget _buildHeader(bool isUpper, ToothType type) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isSmall = constraints.maxWidth < 420;

          if (isSmall) {
            return Column(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            DentalTheme.primary,
                            DentalTheme.primaryLight
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: DentalTheme.primary.withAlpha(60),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        'سن ${widget.toothNumber}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: 70,
                      height: 90,
                      decoration: BoxDecoration(
                        color: widget.isDark
                            ? const Color(0xFF1E293B)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: widget.isDark
                              ? const Color(0xFF334155)
                              : const Color(0xFFE2E8F0),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                Colors.black.withAlpha(widget.isDark ? 40 : 8),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: CustomPaint(
                        size: const Size(70, 90),
                        painter: BigToothPainter(
                          toothNumber: widget.toothNumber,
                          selectedSurface: _selectedSurface,
                          surfaces: widget.surfaces,
                          isDark: widget.isDark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'السن رقم ${widget.toothNumber}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: widget.isDark
                                  ? DentalTheme.textDark
                                  : DentalTheme.textLight,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_getToothTypeName(type)} — ${isUpper ? 'الفك العلوي' : 'الفك السفلي'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: widget.isDark
                                  ? DentalTheme.textMutedDark
                                  : Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (widget.record != null) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: _getConditionColor(
                                        widget.record!.treatmentType)
                                    .withAlpha(widget.isDark ? 30 : 15),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _getConditionColor(
                                          widget.record!.treatmentType)
                                      .withAlpha(widget.isDark ? 50 : 40),
                                ),
                              ),
                              child: Text(
                                'الحالة: ${_getConditionName(widget.record!.treatmentType)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _getConditionColor(
                                      widget.record!.treatmentType),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (widget.record != null)
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2)
                              .withAlpha(widget.isDark ? 30 : 15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Color(0xFFEF4444), size: 20),
                          onPressed: _deleteFullRecord,
                          tooltip: 'حذف الحالة',
                          padding: const EdgeInsets.all(8),
                          constraints: const BoxConstraints(),
                        ),
                      ),
                  ],
                ),
              ],
            );
          }

          return Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [DentalTheme.primary, DentalTheme.primaryLight],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: DentalTheme.primary.withAlpha(60),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      'سن ${widget.toothNumber}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 80,
                    height: 100,
                    decoration: BoxDecoration(
                      color: widget.isDark
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: widget.isDark
                            ? const Color(0xFF334155)
                            : const Color(0xFFE2E8F0),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(widget.isDark ? 40 : 8),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: CustomPaint(
                      size: const Size(80, 100),
                      painter: BigToothPainter(
                        toothNumber: widget.toothNumber,
                        selectedSurface: _selectedSurface,
                        surfaces: widget.surfaces,
                        isDark: widget.isDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'السن رقم ${widget.toothNumber}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: widget.isDark
                            ? DentalTheme.textDark
                            : DentalTheme.textLight,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_getToothTypeName(type)} — ${isUpper ? 'الفك العلوي' : 'الفك السفلي'}',
                      style: TextStyle(
                        fontSize: 13,
                        color: widget.isDark
                            ? DentalTheme.textMutedDark
                            : Colors.grey[600],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (widget.record != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color:
                              _getConditionColor(widget.record!.treatmentType)
                                  .withAlpha(widget.isDark ? 30 : 15),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color:
                                _getConditionColor(widget.record!.treatmentType)
                                    .withAlpha(widget.isDark ? 50 : 40),
                          ),
                        ),
                        child: Text(
                          'الحالة: ${_getConditionName(widget.record!.treatmentType)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: _getConditionColor(
                                widget.record!.treatmentType),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.record != null)
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2)
                        .withAlpha(widget.isDark ? 30 : 15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: Color(0xFFEF4444), size: 20),
                    onPressed: _deleteFullRecord,
                    tooltip: 'حذف الحالة',
                    padding: const EdgeInsets.all(8),
                    constraints: const BoxConstraints(),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  String _getToothTypeName(ToothType type) {
    return switch (type) {
      ToothType.incisor => 'قاطع',
      ToothType.canine => 'ناب',
      ToothType.premolar => 'ضاحك',
      ToothType.molar => 'طاحن',
    };
  }

  // ═══════════════════════════════════════════════════════════════════════════════
  //  FULL TOOTH TAB — ListView instead of Column+Expanded to avoid overflow
  // ═══════════════════════════════════════════════════════════════════════════════
  Widget _buildFullToothTab() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      children: [
        Text(
          'اختر الحالة:',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color:
                widget.isDark ? DentalTheme.textDark : const Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 10),
        _buildGroupedConditionsWrap(
          selected: _selectedFullCondition,
          onSelect: (c) => setState(() {
            _selectedFullCondition = c;
            _showCustomFull = false;
            _customFullConditionName = null;
          }),
        ),
        const SizedBox(height: 8),
        _buildCustomConditionInput(
          isVisible: _showCustomFull,
          controller: _customFullController,
          onToggle: () => setState(() => _showCustomFull = !_showCustomFull),
          onSelect: () {
            setState(() {
              _selectedFullCondition = ToothCondition.custom;
              _customFullConditionName = _customFullController.text.trim();
            });
          },
          onConfirm: (text) => setState(() {
            _selectedFullCondition = ToothCondition.custom;
            _customFullConditionName = text;
          }),
          onSaveImmediately: _quickSaveFullCondition,
        ),
        const SizedBox(height: 8),
        _buildStatusSelector(
            (val) => setState(() => _fullStatus = val), _fullStatus),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildGroupedConditionsWrap({
    required ToothCondition? selected,
    required ValueChanged<ToothCondition> onSelect,
    List<MapEntry<ToothCondition, ConditionConfig>>? entriesOverride,
  }) {
    final entries = entriesOverride ?? sortedConditionEntries;
    final Map<String, List<MapEntry<ToothCondition, ConditionConfig>>> grouped =
        {};
    for (final e in entries) {
      grouped.putIfAbsent(e.value.category, () => []).add(e);
    }

    final orderedKeys = grouped.keys.toList()
      ..sort((a, b) {
        final ai = categoryOrder.indexOf(a);
        final bi = categoryOrder.indexOf(b);
        return (ai == -1 ? 999 : ai).compareTo(bi == -1 ? 999 : bi);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final key in orderedKeys) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6, top: 4),
            child: Text(
              categoryNames[key] ?? key,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: widget.isDark
                    ? DentalTheme.textMutedDark
                    : const Color(0xFF94A3B8),
                letterSpacing: 0.2,
              ),
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: grouped[key]!
                .map((entry) => _buildConditionChip(
                      entry: entry,
                      isSelected: selected == entry.key,
                      onTap: () => onSelect(entry.key),
                    ))
                .toList(),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildConditionChip({
    required MapEntry<ToothCondition, ConditionConfig> entry,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final config = entry.value;
    final baseColor = widget.isDark ? config.darkColor : config.color;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? baseColor.withAlpha(widget.isDark ? 35 : 25)
              : (widget.isDark ? config.darkColor : config.lightColor)
                  .withAlpha(widget.isDark ? 20 : 90),
          border: Border.all(
            color: isSelected
                ? baseColor
                : baseColor.withAlpha(widget.isDark ? 60 : 45),
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: baseColor.withAlpha(widget.isDark ? 50 : 40),
                    blurRadius: 6,
                    spreadRadius: 1,
                  )
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(config.icon, color: baseColor, size: 16),
            const SizedBox(width: 6),
            Text(
              config.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isSelected
                    ? baseColor
                    : (widget.isDark ? DentalTheme.textDark : Colors.grey[800]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmCustomCondition({
    required TextEditingController controller,
    ValueChanged<String>? onConfirm,
    VoidCallback? onSaveImmediately,
  }) {
    final text = controller.text.trim();
    if (text.isEmpty) {
      _showError('الرجاء كتابة اسم الحالة أولاُ');
      return;
    }
    onConfirm?.call(text);
    onSaveImmediately?.call();
  }

  Widget _buildCustomConditionInput({
    required bool isVisible,
    required TextEditingController controller,
    required VoidCallback onToggle,
    required VoidCallback onSelect,
    ValueChanged<String>? onConfirm,
    VoidCallback? onSaveImmediately,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isVisible)
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: widget.isDark
                    ? const Color(0xFF334155)
                    : const Color(0xFFF1F5F9),
                border: Border.all(
                  color: widget.isDark
                      ? const Color(0xFF475569)
                      : const Color(0xFFE2E8F0),
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_circle_outline,
                      color: DentalTheme.primary, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    'إضافة حالة مخصصة',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: DentalTheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          )
        else ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: widget.isDark
                  ? const Color(0xFF1E293B)
                  : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: DentalTheme.primary.withAlpha(60),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'اسم الحالة المخصصة:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: widget.isDark
                        ? DentalTheme.textDark
                        : DentalTheme.textLight,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: controller,
                  style: TextStyle(
                    color: widget.isDark
                        ? DentalTheme.textDark
                        : DentalTheme.textLight,
                    fontSize: 13,
                  ),
                  decoration: InputDecoration(
                    hintText: 'مثال: تسوس عميق',
                    hintStyle: TextStyle(
                      color: widget.isDark
                          ? DentalTheme.textMutedDark
                          : Colors.grey[400],
                      fontSize: 13,
                    ),
                    filled: true,
                    fillColor:
                        widget.isDark ? const Color(0xFF334155) : Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.check_circle,
                          color: DentalTheme.primary, size: 22),
                      tooltip: 'تأكيد وحفظ الحالة فوراً',
                      onPressed: () => _confirmCustomCondition(
                        controller: controller,
                        onConfirm: onConfirm,
                        onSaveImmediately: onSaveImmediately,
                      ),
                    ),
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _confirmCustomCondition(
                    controller: controller,
                    onConfirm: onConfirm,
                    onSaveImmediately: onSaveImmediately,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'اضغط ✓ أو Enter لحفظ الحالة الجديدة مباشرة',
                  style: TextStyle(
                    fontSize: 10,
                    color: widget.isDark
                        ? DentalTheme.textMutedDark
                        : Colors.grey[500],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStatusSelector(
      ValueChanged<String> onChanged, String currentStatus) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color:
            widget.isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color:
              widget.isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'حالة العلاج:',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color:
                  widget.isDark ? DentalTheme.textDark : DentalTheme.textLight,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildStatusChip('active', 'قيد العلاج', const Color(0xFFF59E0B),
                  onChanged, currentStatus),
              const SizedBox(width: 6),
              _buildStatusChip('completed', 'مكتمل', const Color(0xFF10B981),
                  onChanged, currentStatus),
              const SizedBox(width: 6),
              _buildStatusChip('planned', 'مخطط', const Color(0xFF3B82F6),
                  onChanged, currentStatus),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(
    String value,
    String label,
    Color color,
    ValueChanged<String> onChanged,
    String current,
  ) {
    final isSelected = current == value;
    return Expanded(
      child: InkWell(
        onTap: () => onChanged(value),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withAlpha(widget.isDark ? 30 : 20)
                : Colors.transparent,
            border: Border.all(
              color: isSelected
                  ? color
                  : (widget.isDark
                      ? const Color(0xFF475569)
                      : Colors.grey.shade300),
              width: isSelected ? 2.5 : 1,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isSelected
                  ? color
                  : (widget.isDark
                      ? DentalTheme.textMutedDark
                      : Colors.grey[600]),
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════════
  //  RESPONSIVE SURFACE TAB — ListView + FittedBox for tooth preview
  // ═══════════════════════════════════════════════════════════════════════════════
  Widget _buildSurfaceTab(bool isUpper, ToothType type) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isSmall = constraints.maxWidth < 400;
        final previewSize =
            isSmall ? const Size(120, 150) : const Size(160, 200);

        return ListView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          children: [
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [DentalTheme.primary, DentalTheme.primaryLight],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'سن ${widget.toothNumber} — اختر السطح',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: SizedBox(
                width: previewSize.width,
                height: previewSize.height,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: 160,
                    height: 200,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(140, 180),
                          painter: BigToothPainter(
                            toothNumber: widget.toothNumber,
                            selectedSurface: _selectedSurface,
                            surfaces: widget.surfaces,
                            isDark: widget.isDark,
                          ),
                        ),
                        _buildSurfaceZone(
                            'occlusal', const Rect.fromLTWH(40, 8, 60, 40)),
                        _buildSurfaceZone('mesial', _getMesialRect()),
                        _buildSurfaceZone('distal', _getDistalRect()),
                        _buildSurfaceZone(
                            'buccal', const Rect.fromLTWH(50, 50, 40, 70)),
                        _buildSurfaceZone(
                            'lingual', const Rect.fromLTWH(50, 50, 40, 70)),
                        _buildSurfaceZone(
                            'cervical', const Rect.fromLTWH(35, 140, 70, 35)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_selectedSurface != null) ...[
              Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [DentalTheme.primary, DentalTheme.primaryLight],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: DentalTheme.primary.withAlpha(50),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    'السطح: ${surfaceNames.entries.firstWhere(
                          (e) =>
                              e.key.toString().split('.').last ==
                              _selectedSurface,
                          orElse: () =>
                              const MapEntry(ToothSurface.occlusal, 'سطحي'),
                        ).value}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _buildSurfaceConditionGrid(),
              _buildCustomConditionInput(
                isVisible: _showCustomSurface,
                controller: _customSurfaceController,
                onToggle: () =>
                    setState(() => _showCustomSurface = !_showCustomSurface),
                onSelect: () {
                  setState(() {
                    _selectedSurfaceCondition = ToothCondition.custom;
                    _customSurfaceConditionName =
                        _customSurfaceController.text.trim();
                  });
                },
                onConfirm: (text) => setState(() {
                  _selectedSurfaceCondition = ToothCondition.custom;
                  _customSurfaceConditionName = text;
                }),
                onSaveImmediately: _quickSaveSurfaceCondition,
              ),
              const SizedBox(height: 8),
              _buildStatusSelector(
                  (val) => setState(() => _surfaceStatus = val),
                  _surfaceStatus),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color:
                      widget.isDark ? const Color(0xFF1E293B) : Colors.grey[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: widget.isDark
                        ? const Color(0xFF334155)
                        : Colors.grey.shade200,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.touch_app,
                        color: widget.isDark
                            ? DentalTheme.textMutedDark
                            : Colors.grey[400]),
                    const SizedBox(width: 8),
                    Text(
                      'اضغط على أحد أسطح السن لتحديده',
                      style: TextStyle(
                        color: widget.isDark
                            ? DentalTheme.textMutedDark
                            : Colors.grey[500],
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }

  Rect _getMesialRect() {
    final isRight = FDIChart.isRightSide(widget.toothNumber);
    return isRight
        ? const Rect.fromLTWH(20, 50, 30, 80)
        : const Rect.fromLTWH(110, 50, 30, 80);
  }

  Rect _getDistalRect() {
    final isRight = FDIChart.isRightSide(widget.toothNumber);
    return isRight
        ? const Rect.fromLTWH(110, 50, 30, 80)
        : const Rect.fromLTWH(20, 50, 30, 80);
  }

  Widget _buildSurfaceZone(String surface, Rect rect) {
    final isSelected = _selectedSurface == surface;
    final surfaceRecord = widget.surfaces?[surface];
    final hasCondition = surfaceRecord != null;

    return Positioned(
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: GestureDetector(
        onTap: () => setState(() => _selectedSurface = surface),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: isSelected
                ? DentalTheme.primary.withAlpha(widget.isDark ? 50 : 40)
                : hasCondition
                    ? _getConditionColor(surfaceRecord.treatmentType)
                        .withAlpha(widget.isDark ? 40 : 30)
                    : Colors.transparent,
            border: Border.all(
              color: isSelected
                  ? DentalTheme.primary
                  : hasCondition
                      ? _getConditionColor(surfaceRecord.treatmentType)
                      : (widget.isDark
                              ? const Color(0xFF475569)
                              : Colors.grey.shade300)
                          .withAlpha(120),
              width: isSelected
                  ? 2.5
                  : hasCondition
                      ? 2
                      : 1,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: hasCondition && !isSelected
                ? Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _getConditionColor(surfaceRecord.treatmentType),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: _getConditionColor(surfaceRecord.treatmentType)
                              .withAlpha(120),
                          blurRadius: 5,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }

  Widget _buildSurfaceConditionGrid() {
    final applicable = conditionConfigs.entries.where((e) {
      if (e.value.applicableSurfaces == null) return true;
      if (_selectedSurface == null) return false;
      return e.value.applicableSurfaces!.any(
        (s) => s.toString().split('.').last == _selectedSurface,
      );
    }).toList();

    final generalConditions = conditionConfigs.entries
        .where((e) =>
            e.value.applicableSurfaces == null &&
            !e.key.toString().contains('Caries') &&
            !e.key.toString().contains('Filling'))
        .toList();

    final allConditions = [...applicable, ...generalConditions].toSet().toList()
      ..sort((a, b) {
        final ai = categoryOrder.indexOf(a.value.category);
        final bi = categoryOrder.indexOf(b.value.category);
        return (ai == -1 ? 999 : ai).compareTo(bi == -1 ? 999 : bi);
      });

    return _buildGroupedConditionsWrap(
      selected: _selectedSurfaceCondition,
      onSelect: (c) => setState(() {
        _selectedSurfaceCondition = c;
        _showCustomSurface = false;
        _customSurfaceConditionName = null;
      }),
      entriesOverride: allConditions,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════════
  //  COMBINED TAB — ListView to avoid overflow
  // ═══════════════════════════════════════════════════════════════════════════════
  Widget _buildCombinedTab() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [DentalTheme.primary, DentalTheme.primaryLight],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: DentalTheme.primary.withAlpha(50),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Row(
            children: [
              Icon(Icons.auto_awesome, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text(
                'الجزئين معاً',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '1. الحالة العامة:',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: widget.isDark ? DentalTheme.textDark : DentalTheme.textLight,
          ),
        ),
        const SizedBox(height: 6),
        _buildCompactConditionSelector(
          selected: _selectedFullCondition,
          onSelect: (c) => setState(() {
            _selectedFullCondition = c;
            _showCustomFull = false;
            _customFullConditionName = null;
          }),
        ),
        _buildCustomConditionInput(
          isVisible: _showCustomFull,
          controller: _customFullController,
          onToggle: () => setState(() => _showCustomFull = !_showCustomFull),
          onSelect: () {
            setState(() {
              _selectedFullCondition = ToothCondition.custom;
              _customFullConditionName = _customFullController.text.trim();
            });
          },
          onConfirm: (text) => setState(() {
            _selectedFullCondition = ToothCondition.custom;
            _customFullConditionName = text;
          }),
          onSaveImmediately: _quickSaveFullCondition,
        ),
        const SizedBox(height: 10),
        Divider(
            color: widget.isDark
                ? const Color(0xFF334155)
                : const Color(0xFFE2E8F0)),
        const SizedBox(height: 10),
        Text(
          '2. حالات الأسطح (اختياري):',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: widget.isDark ? DentalTheme.textDark : DentalTheme.textLight,
          ),
        ),
        const SizedBox(height: 6),
        _buildCompactSurfaceSelector(),
        const SizedBox(height: 12),
        _buildStatusSelector(
            (val) => setState(() => _fullStatus = val), _fullStatus),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildCompactConditionSelector({
    required ToothCondition? selected,
    required ValueChanged<ToothCondition> onSelect,
  }) {
    return _buildGroupedConditionsWrap(
      selected: selected,
      onSelect: onSelect,
    );
  }

  Widget _buildCompactSurfaceSelector() {
    final surfaceList = [
      'occlusal',
      'mesial',
      'distal',
      'buccal',
      'lingual',
      'cervical'
    ];

    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      children: surfaceList.map((surface) {
        final surfaceRecord = widget.surfaces?[surface];
        final hasData = surfaceRecord != null;
        final surfaceName = surfaceNames.entries
            .firstWhere(
              (e) => e.key.toString().split('.').last == surface,
              orElse: () => const MapEntry(ToothSurface.occlusal, 'سطحي'),
            )
            .value;

        return Container(
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: widget.isDark
                ? const Color(0xFF1E293B)
                : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: widget.isDark
                  ? const Color(0xFF334155)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: hasData
                      ? _getConditionColor(surfaceRecord.treatmentType)
                      : (widget.isDark
                          ? const Color(0xFF475569)
                          : Colors.grey.shade300),
                  shape: BoxShape.circle,
                  boxShadow: hasData
                      ? [
                          BoxShadow(
                            color:
                                _getConditionColor(surfaceRecord.treatmentType)
                                    .withAlpha(100),
                            blurRadius: 5,
                            spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  surfaceName,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: widget.isDark
                        ? DentalTheme.textDark
                        : DentalTheme.textLight,
                  ),
                ),
              ),
              if (hasData)
                Text(
                  _getConditionName(surfaceRecord.treatmentType),
                  style: TextStyle(
                    fontSize: 11,
                    color: _getConditionColor(surfaceRecord.treatmentType),
                    fontWeight: FontWeight.w700,
                  ),
                )
              else
                TextButton(
                  onPressed: () {
                    setState(() => _selectedSurface = surface);
                    _tabController.animateTo(1);
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: DentalTheme.primary,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                  child: const Text('إضافة',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════════
  //  RESPONSIVE ACTION BUTTONS — Full-width stacked on narrow screens
  // ═══════════════════════════════════════════════════════════════════════════════
  Widget _buildActionButtons() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isSmall = constraints.maxWidth < 400;

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: widget.isDark ? DentalTheme.surfaceDark : Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(widget.isDark ? 30 : 8),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            child: isSmall
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _saving ? null : _saveAll,
                          icon: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.save, size: 18),
                          label: Text(_saving ? 'جاري الحفظ...' : 'حفظ الكل'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: DentalTheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                            elevation: 6,
                            shadowColor: DentalTheme.primary.withAlpha(60),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed:
                              _saving ? null : () => Navigator.pop(context),
                          icon: const Icon(Icons.close, size: 18),
                          label: const Text('إلغاء'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: widget.isDark
                                ? DentalTheme.textMutedDark
                                : Colors.grey[700],
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                            side: BorderSide(
                              color: widget.isDark
                                  ? const Color(0xFF475569)
                                  : Colors.grey.shade300,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _saving ? null : () => Navigator.pop(context),
                          icon: const Icon(Icons.close, size: 18),
                          label: const Text('إلغاء'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: widget.isDark
                                ? DentalTheme.textMutedDark
                                : Colors.grey[700],
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                            side: BorderSide(
                              color: widget.isDark
                                  ? const Color(0xFF475569)
                                  : Colors.grey.shade300,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: _saving ? null : _saveAll,
                          icon: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.save, size: 18),
                          label: Text(_saving ? 'جاري الحفظ...' : 'حفظ الكل'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: DentalTheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                            elevation: 6,
                            shadowColor: DentalTheme.primary.withAlpha(60),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Future<void> _saveAll() async {
    if (_saving) return;

    final currentTab = _tabController.index;

    if (currentTab == 0) {
      if (_selectedFullCondition == null) {
        _showError('الرجاء اختيار حالة للسن');
        return;
      }
      if (_selectedFullCondition == ToothCondition.custom &&
          (_customFullConditionName == null ||
              _customFullConditionName!.isEmpty)) {
        _showError('الرجاء كتابة اسم الحالة المخصصة');
        return;
      }
    }
    if (currentTab == 1) {
      if (_selectedSurface == null || _selectedSurfaceCondition == null) {
        _showError('الرجاء اختيار سطح وحالة');
        return;
      }
      if (_selectedSurfaceCondition == ToothCondition.custom &&
          (_customSurfaceConditionName == null ||
              _customSurfaceConditionName!.isEmpty)) {
        _showError('الرجاء كتابة اسم الحالة المخصصة');
        return;
      }
    }
    if (currentTab == 2) {
      if (_selectedFullCondition == null) {
        _showError('الرجاء اختيار حالة عامة على الأقل');
        return;
      }
      if (_selectedFullCondition == ToothCondition.custom &&
          (_customFullConditionName == null ||
              _customFullConditionName!.isEmpty)) {
        _showError('الرجاء كتابة اسم الحالة المخصصة');
        return;
      }
    }

    setState(() => _saving = true);

    try {
      final user = ref.read(authStateProvider).valueOrNull;
      if (user == null) throw Exception('المستخدم غير مسجل');

      final authService = AuthService();
      final doctorId =
          await authService.doctorQueryId(user.authId, user.doctorId);

      switch (currentTab) {
        case 0:
          await _saveFullTooth(doctorId);
          break;
        case 1:
          await _saveSurface(doctorId);
          break;
        case 2:
          await _saveFullTooth(doctorId);
          if (_selectedSurface != null && _selectedSurfaceCondition != null) {
            await _saveSurface(doctorId);
          }
          break;
      }

      if (_selectedFullCondition != null) {
        ref.read(lastUsedConditionProvider.notifier).state =
            _selectedFullCondition;
        ref.read(lastUsedStatusProvider.notifier).state = _fullStatus;
      }
      if (_selectedSurfaceCondition != null) {
        ref.read(lastUsedSurfaceConditionProvider.notifier).state =
            _selectedSurfaceCondition;
        ref.read(lastUsedSurfaceStatusProvider.notifier).state = _surfaceStatus;
      }

      if (mounted) {
        widget.onSaved();
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) _showError('خطأ: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _quickSaveFullCondition() async {
    if (_saving) return;
    if (_customFullConditionName == null ||
        _customFullConditionName!.trim().isEmpty) {
      _showError('الرجاء كتابة اسم الحالة المخصصة');
      return;
    }

    setState(() => _saving = true);
    try {
      final user = ref.read(authStateProvider).valueOrNull;
      if (user == null) throw Exception('المستخدم غير مسجل');
      final authService = AuthService();
      final doctorId =
          await authService.doctorQueryId(user.authId, user.doctorId);

      await _saveFullTooth(doctorId);

      ref.read(lastUsedConditionProvider.notifier).state =
          _selectedFullCondition;
      ref.read(lastUsedStatusProvider.notifier).state = _fullStatus;

      if (mounted) {
        widget.onSaved();
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) _showError('خطأ: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _quickSaveSurfaceCondition() async {
    if (_saving) return;
    if (_selectedSurface == null) {
      _showError('الرجاء اختيار سطح أولاً');
      return;
    }
    if (_customSurfaceConditionName == null ||
        _customSurfaceConditionName!.trim().isEmpty) {
      _showError('الرجاء كتابة اسم الحالة المخصصة');
      return;
    }

    setState(() => _saving = true);
    try {
      final user = ref.read(authStateProvider).valueOrNull;
      if (user == null) throw Exception('المستخدم غير مسجل');
      final authService = AuthService();
      final doctorId =
          await authService.doctorQueryId(user.authId, user.doctorId);

      await _saveSurface(doctorId);

      ref.read(lastUsedSurfaceConditionProvider.notifier).state =
          _selectedSurfaceCondition;
      ref.read(lastUsedSurfaceStatusProvider.notifier).state = _surfaceStatus;

      if (mounted) {
        widget.onSaved();
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) _showError('خطأ: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveFullTooth(String doctorId) async {
    if (_selectedFullCondition == null) return;

    final treatmentType = _selectedFullCondition == ToothCondition.custom
        ? _customFullConditionName!
        : _selectedFullCondition.toString().split('.').last;

    await Supabase.instance.client
        .from('treatments')
        .delete()
        .eq('patient_id', widget.patientId)
        .eq('tooth_number', widget.toothNumber)
        .isFilter('surface', null);

    await Supabase.instance.client.from('treatments').insert({
      'patient_id': widget.patientId,
      'doctor_id': doctorId,
      'tooth_number': widget.toothNumber,
      'treatment_type': treatmentType,
      'status': _fullStatus,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> _saveSurface(String doctorId) async {
    if (_selectedSurface == null || _selectedSurfaceCondition == null) return;

    final treatmentType = _selectedSurfaceCondition == ToothCondition.custom
        ? _customSurfaceConditionName!
        : _selectedSurfaceCondition.toString().split('.').last;

    await Supabase.instance.client
        .from('treatments')
        .delete()
        .eq('patient_id', widget.patientId)
        .eq('tooth_number', widget.toothNumber)
        .eq('surface', _selectedSurface!);

    await Supabase.instance.client.from('treatments').insert({
      'patient_id': widget.patientId,
      'doctor_id': doctorId,
      'tooth_number': widget.toothNumber,
      'surface': _selectedSurface,
      'treatment_type': treatmentType,
      'status': _surfaceStatus,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> _deleteFullRecord() async {
    try {
      await Supabase.instance.client
          .from('treatments')
          .delete()
          .eq('patient_id', widget.patientId)
          .eq('tooth_number', widget.toothNumber)
          .isFilter('surface', null);

      if (mounted) {
        widget.onSaved();
        setState(() {
          _selectedFullCondition = null;
          _fullStatus = 'active';
          _customFullConditionName = null;
        });
      }
    } catch (e) {
      if (mounted) _showError('خطأ في الحذف: $e');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  String _getConditionName(String? type) {
    for (final entry in conditionConfigs.entries) {
      if (entry.key.toString().split('.').last == type) return entry.value.name;
    }
    return type ?? 'غير معروف';
  }

  Color _getConditionColor(String? condition) {
    for (final entry in conditionConfigs.entries) {
      if (entry.key.toString().split('.').last == condition) {
        return widget.isDark ? entry.value.darkColor : entry.value.color;
      }
    }
    return const Color(0xFF10B981);
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  ULTRA REALISTIC TOOTH PAINTER — UNCHANGED (same shape, same colors)
// ═══════════════════════════════════════════════════════════════════════════════

class UltraRealisticToothPainter extends CustomPainter {
  final int toothNumber;
  final ToothRecord? record;
  final bool isSelected;
  final bool isUpper;
  final Map<String, ToothRecord>? surfaces;
  final bool showSurfaces;
  final bool isDark;

  UltraRealisticToothPainter({
    required this.toothNumber,
    this.record,
    this.isSelected = false,
    required this.isUpper,
    this.surfaces,
    this.showSurfaces = false,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final type = FDIChart.getToothType(toothNumber);
    final baseColor = _getBaseColor();
    final borderColor = isSelected
        ? DentalTheme.primary
        : isDark
            ? const Color(0xFF94A3B8)
            : const Color(0xFF6B7280);
    final borderWidth = isSelected ? 2.5 : 1.2;

    _drawAmbientShadow(canvas, size, type);
    final toothPath = _createToothPath(size, type, 0);
    _drawEnamelBody(canvas, size, toothPath, baseColor, type);
    _drawSpecularHighlight(canvas, size, toothPath);
    _drawInnerDepth(canvas, size, toothPath);
    _drawAdvancedAnatomy(canvas, size, type);

    canvas.drawPath(
      toothPath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );

    if (showSurfaces && surfaces != null && surfaces!.isNotEmpty) {
      _drawSurfaceOverlay(canvas, size, type);
    }

    if (record != null) {
      _drawAdvancedStatusGlow(canvas, size);
    }

    if (isSelected) {
      _drawAdvancedSelectionRing(canvas, size);
    }

    _drawCEJ(canvas, size, type);

    if (!isUpper) {
      _drawRootEffect(canvas, size, type);
    }
  }

  void _drawAmbientShadow(Canvas canvas, Size size, ToothType type) {
    final shadowPath = _createToothPath(size, type, 2.5);
    canvas.drawPath(
      shadowPath,
      Paint()
        ..color = Colors.black.withAlpha(isDark ? 40 : 25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
  }

  void _drawEnamelBody(Canvas canvas, Size size, Path toothPath,
      Color baseColor, ToothType type) {
    final enamelGradient = LinearGradient(
      begin: isUpper ? Alignment.topCenter : Alignment.bottomCenter,
      end: isUpper ? Alignment.bottomCenter : Alignment.topCenter,
      colors: [
        baseColor,
        Color.lerp(baseColor, const Color(0xFFF5F0EB), 0.4) ?? baseColor,
        Color.lerp(baseColor, const Color(0xFFE8E4DF), 0.7) ?? baseColor,
        Color.lerp(
                baseColor,
                isDark ? const Color(0xFF334155) : const Color(0xFFD4CFC8),
                0.9) ??
            baseColor,
      ],
      stops: const [0.0, 0.4, 0.75, 1.0],
    );

    canvas.drawPath(
      toothPath,
      Paint()
        ..shader = enamelGradient
            .createShader(Rect.fromLTWH(0, 0, size.width, size.height))
        ..style = PaintingStyle.fill,
    );

    final subsurfacePath = _createToothPath(size, type, -1);
    canvas.drawPath(
      subsurfacePath,
      Paint()
        ..color = const Color(0xFFFFF5EE).withAlpha(isDark ? 15 : 30)
        ..style = PaintingStyle.fill
        ..blendMode = BlendMode.screen,
    );
  }

  void _drawSpecularHighlight(Canvas canvas, Size size, Path toothPath) {
    final highlightGradient = RadialGradient(
      center: const Alignment(-0.35, -0.4),
      radius: 0.5,
      colors: [
        Colors.white.withAlpha(isDark ? 60 : 100),
        Colors.white.withAlpha(0),
      ],
    );

    canvas.drawPath(
      toothPath,
      Paint()
        ..shader = highlightGradient
            .createShader(Rect.fromLTWH(0, 0, size.width, size.height))
        ..blendMode = BlendMode.overlay,
    );

    final secondaryGradient = RadialGradient(
      center: const Alignment(0.3, 0.35),
      radius: 0.6,
      colors: [
        Colors.white.withAlpha(isDark ? 20 : 40),
        Colors.white.withAlpha(0),
      ],
    );

    canvas.drawPath(
      toothPath,
      Paint()
        ..shader = secondaryGradient
            .createShader(Rect.fromLTWH(0, 0, size.width, size.height))
        ..blendMode = BlendMode.softLight,
    );
  }

  void _drawInnerDepth(Canvas canvas, Size size, Path toothPath) {
    final shadowPaint = Paint()
      ..color = Colors.black.withAlpha(isDark ? 25 : 15)
      ..maskFilter = const MaskFilter.blur(BlurStyle.inner, 3);

    canvas.drawPath(toothPath, shadowPaint);
  }

  void _drawAdvancedAnatomy(Canvas canvas, Size size, ToothType type) {
    final paint = Paint()
      ..color = isDark
          ? const Color(0xFF475569).withAlpha(40)
          : const Color(0xFF9CA3AF).withAlpha(35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..isAntiAlias = true;

    final cx = size.width / 2;
    final cy = size.height / 2;

    switch (type) {
      case ToothType.molar:
        _drawMolarAnatomy(canvas, size, cx, cy, paint);
        break;
      case ToothType.premolar:
        _drawPremolarAnatomy(canvas, size, cx, cy, paint);
        break;
      case ToothType.canine:
        _drawCanineAnatomy(canvas, size, cx, cy, paint);
        break;
      case ToothType.incisor:
        _drawIncisorAnatomy(canvas, size, cx, cy, paint);
        break;
    }
  }

  void _drawMolarAnatomy(
      Canvas canvas, Size size, double cx, double cy, Paint paint) {
    canvas.drawCircle(Offset(cx, cy - size.height * 0.02), 2.5, paint);

    final centralGroove = Path();
    centralGroove.moveTo(cx, cy - size.height * 0.18);
    centralGroove.quadraticBezierTo(
      cx + size.width * 0.02,
      cy,
      cx,
      cy + size.height * 0.18,
    );
    canvas.drawPath(centralGroove, paint..strokeWidth = 1.0);

    final buccalGroove = Path();
    buccalGroove.moveTo(cx - size.width * 0.12, cy - size.height * 0.08);
    buccalGroove.quadraticBezierTo(
      cx,
      cy - size.height * 0.02,
      cx + size.width * 0.12,
      cy - size.height * 0.08,
    );
    canvas.drawPath(buccalGroove, paint..strokeWidth = 0.8);

    final lingualGroove = Path();
    lingualGroove.moveTo(cx - size.width * 0.10, cy + size.height * 0.06);
    lingualGroove.quadraticBezierTo(
      cx,
      cy + size.height * 0.02,
      cx + size.width * 0.10,
      cy + size.height * 0.06,
    );
    canvas.drawPath(lingualGroove, paint..strokeWidth = 0.8);

    final fossaePositions = [
      Offset(cx - size.width * 0.12, cy - size.height * 0.12),
      Offset(cx + size.width * 0.12, cy - size.height * 0.12),
      Offset(cx - size.width * 0.10, cy + size.height * 0.10),
      Offset(cx + size.width * 0.10, cy + size.height * 0.10),
    ];

    for (final pos in fossaePositions) {
      canvas.drawCircle(pos, 1.8, paint..strokeWidth = 0.6);
    }

    canvas.drawLine(
      Offset(cx - size.width * 0.18, cy - size.height * 0.15),
      Offset(cx - size.width * 0.18, cy + size.height * 0.15),
      paint..strokeWidth = 0.5,
    );
    canvas.drawLine(
      Offset(cx + size.width * 0.18, cy - size.height * 0.15),
      Offset(cx + size.width * 0.18, cy + size.height * 0.15),
      paint,
    );
  }

  void _drawPremolarAnatomy(
      Canvas canvas, Size size, double cx, double cy, Paint paint) {
    final centralGroove = Path();
    centralGroove.moveTo(cx, cy - size.height * 0.15);
    centralGroove.quadraticBezierTo(
      cx - size.width * 0.02,
      cy,
      cx,
      cy + size.height * 0.15,
    );
    canvas.drawPath(centralGroove, paint..strokeWidth = 0.9);

    canvas.drawLine(
      Offset(cx - size.width * 0.08, cy - size.height * 0.02),
      Offset(cx + size.width * 0.08, cy + size.height * 0.02),
      paint..strokeWidth = 0.7,
    );

    canvas.drawCircle(
      Offset(cx - size.width * 0.08, cy - size.height * 0.12),
      2,
      paint..strokeWidth = 0.5,
    );
    canvas.drawCircle(
      Offset(cx + size.width * 0.08, cy - size.height * 0.10),
      2,
      paint,
    );
  }

  void _drawCanineAnatomy(
      Canvas canvas, Size size, double cx, double cy, Paint paint) {
    final ridgePath = Path();
    final startY = isUpper ? cy - size.height * 0.22 : cy + size.height * 0.22;
    final endY = isUpper ? cy + size.height * 0.12 : cy - size.height * 0.12;

    ridgePath.moveTo(cx, startY);
    ridgePath.quadraticBezierTo(
      cx + size.width * 0.02,
      (startY + endY) / 2,
      cx,
      endY,
    );
    canvas.drawPath(ridgePath, paint..strokeWidth = 1.2);

    final fossaPath = Path();
    final fossaY = isUpper ? cy + size.height * 0.05 : cy - size.height * 0.05;
    fossaPath.moveTo(cx - size.width * 0.06, fossaY - size.height * 0.06);
    fossaPath.quadraticBezierTo(
      cx,
      fossaY,
      cx + size.width * 0.06,
      fossaY - size.height * 0.06,
    );
    canvas.drawPath(fossaPath, paint..strokeWidth = 0.6);

    final cingulumY =
        isUpper ? cy + size.height * 0.15 : cy - size.height * 0.15;
    canvas.drawLine(
      Offset(cx - size.width * 0.08, cingulumY),
      Offset(cx + size.width * 0.08, cingulumY),
      paint..strokeWidth = 0.8,
    );
  }

  void _drawIncisorAnatomy(
      Canvas canvas, Size size, double cx, double cy, Paint paint) {
    final isCentral = (toothNumber % 10) == 1;

    canvas.drawLine(
      Offset(cx - size.width * 0.08, cy - size.height * 0.10),
      Offset(cx + size.width * 0.08, cy - size.height * 0.10),
      paint..strokeWidth = 0.8,
    );

    if (isUpper && isUpper) {
      for (int i = -1; i <= 1; i++) {
        final mamelonPath = Path();
        final mx = cx + i * size.width * 0.07;
        final my = cy - size.height * 0.14;
        mamelonPath.moveTo(mx - 2, my + 3);
        mamelonPath.quadraticBezierTo(mx, my - 2, mx + 2, my + 3);
        canvas.drawPath(mamelonPath, paint..strokeWidth = 0.5);
      }
    }

    final cingulumY =
        isUpper ? cy + size.height * 0.18 : cy - size.height * 0.18;
    canvas.drawLine(
      Offset(cx - size.width * 0.06, cingulumY),
      Offset(cx + size.width * 0.06, cingulumY),
      paint..strokeWidth = 0.7,
    );

    canvas.drawLine(
      Offset(cx, cy - size.height * 0.08),
      Offset(cx, cy + size.height * 0.12),
      paint..strokeWidth = 0.5,
    );
  }

  Path _createToothPath(Size size, ToothType type, double offset) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final o = offset;
    final path = Path();

    switch (type) {
      case ToothType.molar:
        return _molarPath(path, cx, cy, size.width, size.height, o);
      case ToothType.premolar:
        return _premolarPath(path, cx, cy, size.width, size.height, o);
      case ToothType.canine:
        return _caninePath(path, cx, cy, size.width, size.height, o);
      case ToothType.incisor:
        return _incisorPath(path, cx, cy, size.width, size.height, o);
    }
  }

  Path _molarPath(
      Path path, double cx, double cy, double w, double h, double o) {
    if (isUpper) {
      path.moveTo(cx - w * 0.40 + o, cy - h * 0.08 + o);
      path.quadraticBezierTo(
        cx - w * 0.46 + o,
        cy - h * 0.22 + o,
        cx - w * 0.38 + o,
        cy - h * 0.32 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.30 + o,
        cy - h * 0.36 + o,
        cx - w * 0.20 + o,
        cy - h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.10 + o,
        cy - h * 0.38 + o,
        cx + o,
        cy - h * 0.36 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.10 + o,
        cy - h * 0.38 + o,
        cx + w * 0.20 + o,
        cy - h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.30 + o,
        cy - h * 0.36 + o,
        cx + w * 0.38 + o,
        cy - h * 0.32 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.46 + o,
        cy - h * 0.22 + o,
        cx + w * 0.40 + o,
        cy - h * 0.08 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.42 + o,
        cy + h * 0.02 + o,
        cx + w * 0.38 + o,
        cy + h * 0.14 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.40 + o,
        cy + h * 0.26 + o,
        cx + w * 0.30 + o,
        cy + h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.22 + o,
        cy + h * 0.38 + o,
        cx + w * 0.12 + o,
        cy + h * 0.36 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.06 + o,
        cy + h * 0.40 + o,
        cx + o,
        cy + h * 0.38 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.06 + o,
        cy + h * 0.40 + o,
        cx - w * 0.12 + o,
        cy + h * 0.36 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.22 + o,
        cy + h * 0.38 + o,
        cx - w * 0.30 + o,
        cy + h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.40 + o,
        cy + h * 0.26 + o,
        cx - w * 0.38 + o,
        cy + h * 0.14 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.42 + o,
        cy + h * 0.02 + o,
        cx - w * 0.40 + o,
        cy - h * 0.08 + o,
      );
    } else {
      path.moveTo(cx - w * 0.38 + o, cy - h * 0.14 + o);
      path.quadraticBezierTo(
        cx - w * 0.40 + o,
        cy - h * 0.26 + o,
        cx - w * 0.30 + o,
        cy - h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.22 + o,
        cy - h * 0.38 + o,
        cx - w * 0.12 + o,
        cy - h * 0.36 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.06 + o,
        cy - h * 0.40 + o,
        cx + o,
        cy - h * 0.38 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.06 + o,
        cy - h * 0.40 + o,
        cx + w * 0.12 + o,
        cy - h * 0.36 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.22 + o,
        cy - h * 0.38 + o,
        cx + w * 0.30 + o,
        cy - h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.40 + o,
        cy - h * 0.26 + o,
        cx + w * 0.38 + o,
        cy - h * 0.14 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.42 + o,
        cy - h * 0.02 + o,
        cx + w * 0.40 + o,
        cy + h * 0.08 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.46 + o,
        cy + h * 0.22 + o,
        cx + w * 0.38 + o,
        cy + h * 0.32 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.30 + o,
        cy + h * 0.36 + o,
        cx + w * 0.20 + o,
        cy + h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.10 + o,
        cy + h * 0.38 + o,
        cx + o,
        cy + h * 0.36 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.10 + o,
        cy + h * 0.38 + o,
        cx - w * 0.20 + o,
        cy + h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.30 + o,
        cy + h * 0.36 + o,
        cx - w * 0.38 + o,
        cy + h * 0.32 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.46 + o,
        cy + h * 0.22 + o,
        cx - w * 0.40 + o,
        cy + h * 0.08 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.42 + o,
        cy - h * 0.02 + o,
        cx - w * 0.38 + o,
        cy - h * 0.14 + o,
      );
    }
    path.close();
    return path;
  }

  Path _premolarPath(
      Path path, double cx, double cy, double w, double h, double o) {
    if (isUpper) {
      path.moveTo(cx - w * 0.28 + o, cy - h * 0.12 + o);
      path.quadraticBezierTo(
        cx - w * 0.34 + o,
        cy - h * 0.22 + o,
        cx - w * 0.24 + o,
        cy - h * 0.32 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.14 + o,
        cy - h * 0.36 + o,
        cx - w * 0.04 + o,
        cy - h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx + o,
        cy - h * 0.38 + o,
        cx + w * 0.04 + o,
        cy - h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.14 + o,
        cy - h * 0.36 + o,
        cx + w * 0.24 + o,
        cy - h * 0.32 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.34 + o,
        cy - h * 0.22 + o,
        cx + w * 0.28 + o,
        cy - h * 0.12 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.32 + o,
        cy + h * 0.02 + o,
        cx + w * 0.28 + o,
        cy + h * 0.14 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.30 + o,
        cy + h * 0.26 + o,
        cx + w * 0.18 + o,
        cy + h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.08 + o,
        cy + h * 0.38 + o,
        cx + o,
        cy + h * 0.36 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.08 + o,
        cy + h * 0.38 + o,
        cx - w * 0.18 + o,
        cy + h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.30 + o,
        cy + h * 0.26 + o,
        cx - w * 0.28 + o,
        cy + h * 0.14 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.32 + o,
        cy + h * 0.02 + o,
        cx - w * 0.28 + o,
        cy - h * 0.12 + o,
      );
    } else {
      path.moveTo(cx - w * 0.28 + o, cy + h * 0.12 + o);
      path.quadraticBezierTo(
        cx - w * 0.32 + o,
        cy - h * 0.02 + o,
        cx - w * 0.28 + o,
        cy - h * 0.14 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.30 + o,
        cy - h * 0.26 + o,
        cx - w * 0.18 + o,
        cy - h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.08 + o,
        cy - h * 0.38 + o,
        cx + o,
        cy - h * 0.36 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.08 + o,
        cy - h * 0.38 + o,
        cx + w * 0.18 + o,
        cy - h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.30 + o,
        cy - h * 0.26 + o,
        cx + w * 0.28 + o,
        cy - h * 0.14 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.32 + o,
        cy + h * 0.02 + o,
        cx + w * 0.28 + o,
        cy + h * 0.12 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.34 + o,
        cy + h * 0.22 + o,
        cx + w * 0.24 + o,
        cy + h * 0.32 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.14 + o,
        cy + h * 0.36 + o,
        cx + w * 0.04 + o,
        cy + h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx + o,
        cy + h * 0.38 + o,
        cx - w * 0.04 + o,
        cy + h * 0.34 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.14 + o,
        cy + h * 0.36 + o,
        cx - w * 0.24 + o,
        cy + h * 0.32 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.34 + o,
        cy + h * 0.22 + o,
        cx - w * 0.28 + o,
        cy + h * 0.12 + o,
      );
    }
    path.close();
    return path;
  }

  Path _caninePath(
      Path path, double cx, double cy, double w, double h, double o) {
    if (isUpper) {
      path.moveTo(cx - w * 0.14 + o, cy - h * 0.04 + o);
      path.quadraticBezierTo(
        cx - w * 0.18 + o,
        cy - h * 0.14 + o,
        cx - w * 0.14 + o,
        cy - h * 0.26 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.10 + o,
        cy - h * 0.34 + o,
        cx - w * 0.04 + o,
        cy - h * 0.40 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.02 + o,
        cy - h * 0.44 + o,
        cx + o,
        cy - h * 0.46 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.02 + o,
        cy - h * 0.44 + o,
        cx + w * 0.04 + o,
        cy - h * 0.40 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.10 + o,
        cy - h * 0.34 + o,
        cx + w * 0.14 + o,
        cy - h * 0.26 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.18 + o,
        cy - h * 0.14 + o,
        cx + w * 0.14 + o,
        cy - h * 0.04 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.16 + o,
        cy + h * 0.06 + o,
        cx + w * 0.12 + o,
        cy + h * 0.18 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.14 + o,
        cy + h * 0.28 + o,
        cx + w * 0.08 + o,
        cy + h * 0.36 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.04 + o,
        cy + h * 0.40 + o,
        cx + o,
        cy + h * 0.42 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.04 + o,
        cy + h * 0.40 + o,
        cx - w * 0.08 + o,
        cy + h * 0.36 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.14 + o,
        cy + h * 0.28 + o,
        cx - w * 0.12 + o,
        cy + h * 0.18 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.16 + o,
        cy + h * 0.06 + o,
        cx - w * 0.14 + o,
        cy - h * 0.04 + o,
      );
    } else {
      path.moveTo(cx - w * 0.12 + o, cy - h * 0.18 + o);
      path.quadraticBezierTo(
        cx - w * 0.14 + o,
        cy - h * 0.28 + o,
        cx - w * 0.08 + o,
        cy - h * 0.36 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.04 + o,
        cy - h * 0.40 + o,
        cx + o,
        cy - h * 0.42 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.04 + o,
        cy - h * 0.40 + o,
        cx + w * 0.08 + o,
        cy - h * 0.36 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.14 + o,
        cy - h * 0.28 + o,
        cx + w * 0.12 + o,
        cy - h * 0.18 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.16 + o,
        cy - h * 0.06 + o,
        cx + w * 0.14 + o,
        cy + h * 0.04 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.18 + o,
        cy + h * 0.14 + o,
        cx + w * 0.14 + o,
        cy + h * 0.26 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.10 + o,
        cy + h * 0.34 + o,
        cx + w * 0.04 + o,
        cy + h * 0.40 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.02 + o,
        cy + h * 0.44 + o,
        cx + o,
        cy + h * 0.46 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.02 + o,
        cy + h * 0.44 + o,
        cx - w * 0.04 + o,
        cy + h * 0.40 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.10 + o,
        cy + h * 0.34 + o,
        cx - w * 0.14 + o,
        cy + h * 0.26 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.18 + o,
        cy + h * 0.14 + o,
        cx - w * 0.14 + o,
        cy + h * 0.04 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.16 + o,
        cy - h * 0.06 + o,
        cx - w * 0.12 + o,
        cy - h * 0.18 + o,
      );
    }
    path.close();
    return path;
  }

  Path _incisorPath(
      Path path, double cx, double cy, double w, double h, double o) {
    final isCentral = (toothNumber % 10) == 1;
    final widthFactor = isCentral ? 0.36 : 0.28;

    if (isUpper) {
      path.moveTo(cx - w * widthFactor + o, cy - h * 0.10 + o);
      path.quadraticBezierTo(
        cx - w * (widthFactor + 0.04) + o,
        cy + h * 0.02 + o,
        cx - w * widthFactor + o,
        cy + h * 0.10 + o,
      );
      path.quadraticBezierTo(
        cx - w * (widthFactor + 0.02) + o,
        cy + h * 0.20 + o,
        cx - w * (widthFactor - 0.04) + o,
        cy + h * 0.32 + o,
      );
      path.quadraticBezierTo(
        cx - w * 0.06 + o,
        cy + h * 0.40 + o,
        cx + o,
        cy + h * 0.42 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.06 + o,
        cy + h * 0.40 + o,
        cx + w * (widthFactor - 0.04) + o,
        cy + h * 0.32 + o,
      );
      path.quadraticBezierTo(
        cx + w * (widthFactor + 0.02) + o,
        cy + h * 0.20 + o,
        cx + w * widthFactor + o,
        cy + h * 0.10 + o,
      );
      path.quadraticBezierTo(
        cx + w * (widthFactor + 0.04) + o,
        cy + h * 0.02 + o,
        cx + w * widthFactor + o,
        cy - h * 0.10 + o,
      );
      path.quadraticBezierTo(
        cx + o,
        cy - h * 0.16 + o,
        cx - w * widthFactor + o,
        cy - h * 0.10 + o,
      );
    } else {
      path.moveTo(cx - w * (widthFactor - 0.04) + o, cy - h * 0.32 + o);
      path.quadraticBezierTo(
        cx - w * 0.06 + o,
        cy - h * 0.40 + o,
        cx + o,
        cy - h * 0.42 + o,
      );
      path.quadraticBezierTo(
        cx + w * 0.06 + o,
        cy - h * 0.40 + o,
        cx + w * (widthFactor - 0.04) + o,
        cy - h * 0.32 + o,
      );
      path.quadraticBezierTo(
        cx + w * (widthFactor + 0.02) + o,
        cy - h * 0.20 + o,
        cx + w * widthFactor + o,
        cy - h * 0.10 + o,
      );
      path.quadraticBezierTo(
        cx + w * (widthFactor + 0.04) + o,
        cy + h * 0.02 + o,
        cx + w * widthFactor + o,
        cy + h * 0.10 + o,
      );
      path.quadraticBezierTo(
        cx + o,
        cy + h * 0.16 + o,
        cx - w * widthFactor + o,
        cy + h * 0.10 + o,
      );
      path.quadraticBezierTo(
        cx - w * (widthFactor + 0.04) + o,
        cy + h * 0.02 + o,
        cx - w * widthFactor + o,
        cy - h * 0.10 + o,
      );
      path.quadraticBezierTo(
        cx - w * (widthFactor + 0.02) + o,
        cy - h * 0.20 + o,
        cx - w * (widthFactor - 0.04) + o,
        cy - h * 0.32 + o,
      );
    }
    path.close();
    return path;
  }

  void _drawSurfaceOverlay(Canvas canvas, Size size, ToothType type) {
    if (surfaces == null || surfaces!.isEmpty) return;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final Map<String, Rect> surfaceRegions = _getSurfaceRegions(size, type);

    for (final entry in surfaces!.entries) {
      final region = surfaceRegions[entry.key];
      if (region == null) continue;

      final color = _getConditionColor(entry.value.treatmentType);
      final status = entry.value.status;

      final surfacePaint = Paint()
        ..color = color.withAlpha(
            status == 'completed' ? (isDark ? 100 : 80) : (isDark ? 140 : 120))
        ..style = PaintingStyle.fill
        ..blendMode = BlendMode.multiply;

      final rrect = RRect.fromRectAndRadius(region, const Radius.circular(5));
      canvas.drawRRect(rrect, surfacePaint);

      canvas.drawRRect(
        rrect,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );

      final dotCenter = Offset(region.center.dx, region.center.dy);
      canvas.drawCircle(dotCenter, 3, Paint()..color = color);
      canvas.drawCircle(
          dotCenter, 5, Paint()..color = color.withAlpha(isDark ? 80 : 60));
    }
  }

  Map<String, Rect> _getSurfaceRegions(Size size, ToothType type) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final w = size.width;
    final h = size.height;
    final isRight = FDIChart.isRightSide(toothNumber);

    return {
      'occlusal': Rect.fromCenter(
        center: Offset(cx, isUpper ? h * 0.22 : h * 0.78),
        width: w * 0.48,
        height: h * 0.18,
      ),
      'mesial': Rect.fromCenter(
        center: Offset(isRight ? w * 0.18 : w * 0.82, cy),
        width: w * 0.20,
        height: h * 0.52,
      ),
      'distal': Rect.fromCenter(
        center: Offset(isRight ? w * 0.82 : w * 0.18, cy),
        width: w * 0.20,
        height: h * 0.52,
      ),
      'buccal': Rect.fromCenter(
        center: Offset(cx, isUpper ? h * 0.42 : h * 0.58),
        width: w * 0.38,
        height: h * 0.20,
      ),
      'lingual': Rect.fromCenter(
        center: Offset(cx, isUpper ? h * 0.58 : h * 0.42),
        width: w * 0.38,
        height: h * 0.20,
      ),
      'cervical': Rect.fromCenter(
        center: Offset(cx, isUpper ? h * 0.78 : h * 0.22),
        width: w * 0.52,
        height: h * 0.16,
      ),
    };
  }

  void _drawAdvancedStatusGlow(Canvas canvas, Size size) {
    final color = _getConditionColor(record!.treatmentType);
    final pos = Offset(size.width * 0.78, size.height * 0.16);

    canvas.drawCircle(
      pos,
      10,
      Paint()
        ..color = color.withAlpha(isDark ? 60 : 40)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    canvas.drawCircle(
      pos,
      6,
      Paint()
        ..color = color.withAlpha(isDark ? 100 : 70)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );

    canvas.drawCircle(
      pos,
      3.5,
      Paint()..color = color,
    );

    canvas.drawCircle(
      pos,
      1.5,
      Paint()..color = Colors.white.withAlpha(isDark ? 200 : 180),
    );
  }

  void _drawAdvancedSelectionRing(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: size.width + 10,
      height: size.height + 10,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(14)),
      Paint()
        ..color = DentalTheme.primary.withAlpha(isDark ? 50 : 35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.width / 2, size.height / 2),
          width: size.width + 7,
          height: size.height + 7,
        ),
        const Radius.circular(12),
      ),
      Paint()
        ..color = DentalTheme.primary.withAlpha(isDark ? 120 : 90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.width / 2, size.height / 2),
          width: size.width + 4,
          height: size.height + 4,
        ),
        const Radius.circular(10),
      ),
      Paint()
        ..color = DentalTheme.primary.withAlpha(isDark ? 60 : 40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  void _drawCEJ(Canvas canvas, Size size, ToothType type) {
    final paint = Paint()
      ..color = isDark
          ? const Color(0xFF64748B).withAlpha(50)
          : const Color(0xFF9CA3AF).withAlpha(50)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final cx = size.width / 2;
    final cy = size.height / 2;

    final cervicalY =
        isUpper ? cy + size.height * 0.20 : cy - size.height * 0.20;

    final path = Path();
    path.moveTo(cx - size.width * 0.28, cervicalY);
    path.quadraticBezierTo(
      cx - size.width * 0.14,
      cervicalY + (isUpper ? 3 : -3),
      cx,
      cervicalY + (isUpper ? 1.5 : -1.5),
    );
    path.quadraticBezierTo(
      cx + size.width * 0.14,
      cervicalY + (isUpper ? 3 : -3),
      cx + size.width * 0.28,
      cervicalY,
    );

    canvas.drawPath(path, paint);
  }

  void _drawRootEffect(Canvas canvas, Size size, ToothType type) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final rootY = isUpper ? cy + size.height * 0.25 : cy - size.height * 0.25;

    final rootShadow = Paint()
      ..color = Colors.black.withAlpha(isDark ? 20 : 12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

    canvas.drawCircle(
      Offset(cx, rootY),
      size.width * 0.15,
      rootShadow,
    );
  }

  Color _getBaseColor() {
    if (record == null)
      return isDark ? const Color(0xFF334155) : const Color(0xFFFDFCFA);
    final type = record!.treatmentType;
    final status = record!.status;

    if (status == 'missing' || type == 'missing')
      return isDark ? const Color(0xFF1F2937) : const Color(0xFFE5E7EB);

    if (status == 'completed') {
      return switch (type) {
        'filled' ||
        'occlusalFilling' ||
        'proximalFilling' =>
          isDark ? const Color(0xFF1E3A8A) : const Color(0xFFDBEAFE),
        'rootCanal' =>
          isDark ? const Color(0xFF4C1D95) : const Color(0xFFEDE9FE),
        'crown' => isDark ? const Color(0xFF78350F) : const Color(0xFFFEF3C7),
        'extraction' =>
          isDark ? const Color(0xFF450A0A) : const Color(0xFFFEE2E2),
        'implant' => isDark ? const Color(0xFF064E3B) : const Color(0xFFD1FAE5),
        _ => isDark ? const Color(0xFF1E3A8A) : const Color(0xFFDBEAFE),
      };
    }

    if (status == 'active' || status == 'planned') {
      return switch (type) {
        'caries' ||
        'occlusalCaries' ||
        'proximalCaries' ||
        'buccalCaries' ||
        'lingualCaries' ||
        'cervicalCaries' =>
          isDark ? const Color(0xFF4C0519) : const Color(0xFFFFE4E6),
        'filled' => isDark ? const Color(0xFF172554) : const Color(0xFFEFF6FF),
        'rootCanal' =>
          isDark ? const Color(0xFF2E1065) : const Color(0xFFF5F3FF),
        'crown' => isDark ? const Color(0xFF451A03) : const Color(0xFFFFFBEB),
        'extraction' =>
          isDark ? const Color(0xFF450A0A) : const Color(0xFFFEF2F2),
        'implant' => isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5),
        'calculus' =>
          isDark ? const Color(0xFF451A03) : const Color(0xFFFEF3C7),
        _ => isDark ? const Color(0xFF334155) : const Color(0xFFFDFCFA),
      };
    }

    return isDark ? const Color(0xFF334155) : const Color(0xFFFDFCFA);
  }

  Color _getConditionColor(String? condition) {
    for (final entry in conditionConfigs.entries) {
      if (entry.key.toString().split('.').last == condition) {
        return isDark ? entry.value.darkColor : entry.value.color;
      }
    }
    return const Color(0xFF10B981);
  }

  @override
  bool shouldRepaint(covariant UltraRealisticToothPainter oldDelegate) {
    return oldDelegate.toothNumber != toothNumber ||
        oldDelegate.record != record ||
        oldDelegate.isSelected != isSelected ||
        oldDelegate.isUpper != isUpper ||
        oldDelegate.surfaces != surfaces ||
        oldDelegate.showSurfaces != showSurfaces ||
        oldDelegate.isDark != isDark;
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  BIG TOOTH PAINTER — UNCHANGED
// ═══════════════════════════════════════════════════════════════════════════════

class BigToothPainter extends CustomPainter {
  final int toothNumber;
  final String? selectedSurface;
  final Map<String, ToothRecord>? surfaces;
  final bool isDark;

  BigToothPainter({
    required this.toothNumber,
    this.selectedSurface,
    this.surfaces,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final type = FDIChart.getToothType(toothNumber);
    final isUpper = FDIChart.isUpper(toothNumber);
    final path = _createToothPath(size, type, isUpper);

    final shadowPath = _createToothPath(size, type, isUpper, 2);
    canvas.drawPath(
      shadowPath,
      Paint()
        ..color = Colors.black.withAlpha(isDark ? 40 : 30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    final enamelGradient = LinearGradient(
      begin: isUpper ? Alignment.topCenter : Alignment.bottomCenter,
      end: isUpper ? Alignment.bottomCenter : Alignment.topCenter,
      colors: isDark
          ? [const Color(0xFF475569), const Color(0xFF334155)]
          : [const Color(0xFFFAFAF9), const Color(0xFFE7E5E4)],
    );

    canvas.drawPath(
      path,
      Paint()
        ..shader = enamelGradient
            .createShader(Rect.fromLTWH(0, 0, size.width, size.height))
        ..style = PaintingStyle.fill,
    );

    _drawEnamelShine(canvas, size, path);
    _drawSurfaceLines(canvas, size, type, isUpper);

    if (surfaces != null && surfaces!.isNotEmpty) {
      _drawExistingSurfaceOverlays(canvas, size, type, isUpper);
    }

    if (selectedSurface != null) {
      _drawSelectedSurfaceHighlight(canvas, size, type, isUpper);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = isDark ? const Color(0xFF64748B) : const Color(0xFF78716C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );

    _drawAnatomy(canvas, size, type);
    _drawCervicalLine(canvas, size, isUpper);
  }

  Path _createToothPath(Size size, ToothType type, bool isUpper,
      [double offset = 0]) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final w = size.width;
    final h = size.height;
    final o = offset;
    final path = Path();

    switch (type) {
      case ToothType.molar:
        if (isUpper) {
          path.moveTo(cx - w * 0.38 + o, cy - h * 0.10 + o);
          path.quadraticBezierTo(cx - w * 0.44 + o, cy - h * 0.28 + o,
              cx - w * 0.30 + o, cy - h * 0.36 + o);
          path.quadraticBezierTo(
              cx - w * 0.10 + o, cy - h * 0.40 + o, cx + o, cy - h * 0.34 + o);
          path.quadraticBezierTo(cx + w * 0.10 + o, cy - h * 0.40 + o,
              cx + w * 0.30 + o, cy - h * 0.36 + o);
          path.quadraticBezierTo(cx + w * 0.44 + o, cy - h * 0.28 + o,
              cx + w * 0.38 + o, cy - h * 0.10 + o);
          path.quadraticBezierTo(cx + w * 0.42 + o, cy + h * 0.06 + o,
              cx + w * 0.34 + o, cy + h * 0.24 + o);
          path.quadraticBezierTo(
              cx + w * 0.20 + o, cy + h * 0.38 + o, cx + o, cy + h * 0.42 + o);
          path.quadraticBezierTo(cx - w * 0.20 + o, cy + h * 0.38 + o,
              cx - w * 0.34 + o, cy + h * 0.24 + o);
          path.quadraticBezierTo(cx - w * 0.42 + o, cy + h * 0.06 + o,
              cx - w * 0.38 + o, cy - h * 0.10 + o);
        } else {
          path.moveTo(cx - w * 0.34 + o, cy - h * 0.24 + o);
          path.quadraticBezierTo(cx - w * 0.42 + o, cy - h * 0.06 + o,
              cx - w * 0.38 + o, cy + h * 0.10 + o);
          path.quadraticBezierTo(cx - w * 0.44 + o, cy + h * 0.28 + o,
              cx - w * 0.30 + o, cy + h * 0.36 + o);
          path.quadraticBezierTo(
              cx - w * 0.10 + o, cy + h * 0.40 + o, cx + o, cy + h * 0.34 + o);
          path.quadraticBezierTo(cx + w * 0.10 + o, cy + h * 0.40 + o,
              cx + w * 0.30 + o, cy + h * 0.36 + o);
          path.quadraticBezierTo(cx + w * 0.44 + o, cy + h * 0.28 + o,
              cx + w * 0.38 + o, cy + h * 0.10 + o);
          path.quadraticBezierTo(cx + w * 0.42 + o, cy - h * 0.06 + o,
              cx + w * 0.34 + o, cy - h * 0.24 + o);
          path.quadraticBezierTo(
              cx + w * 0.20 + o, cy - h * 0.38 + o, cx + o, cy - h * 0.42 + o);
          path.quadraticBezierTo(cx - w * 0.20 + o, cy - h * 0.38 + o,
              cx - w * 0.34 + o, cy - h * 0.24 + o);
        }
        break;

      case ToothType.premolar:
        if (isUpper) {
          path.moveTo(cx - w * 0.28 + o, cy - h * 0.20 + o);
          path.quadraticBezierTo(cx - w * 0.34 + o, cy - h * 0.06 + o,
              cx - w * 0.28 + o, cy + h * 0.04 + o);
          path.quadraticBezierTo(cx - w * 0.34 + o, cy + h * 0.18 + o,
              cx - w * 0.18 + o, cy + h * 0.32 + o);
          path.quadraticBezierTo(
              cx + o, cy + h * 0.38 + o, cx + w * 0.18 + o, cy + h * 0.32 + o);
          path.quadraticBezierTo(cx + w * 0.34 + o, cy + h * 0.18 + o,
              cx + w * 0.28 + o, cy + h * 0.04 + o);
          path.quadraticBezierTo(cx + w * 0.34 + o, cy - h * 0.06 + o,
              cx + w * 0.28 + o, cy - h * 0.20 + o);
          path.quadraticBezierTo(
              cx + o, cy - h * 0.34 + o, cx - w * 0.28 + o, cy - h * 0.20 + o);
        } else {
          path.moveTo(cx - w * 0.28 + o, cy + h * 0.20 + o);
          path.quadraticBezierTo(cx - w * 0.34 + o, cy + h * 0.06 + o,
              cx - w * 0.28 + o, cy - h * 0.04 + o);
          path.quadraticBezierTo(cx - w * 0.34 + o, cy - h * 0.18 + o,
              cx - w * 0.18 + o, cy - h * 0.32 + o);
          path.quadraticBezierTo(
              cx + o, cy - h * 0.38 + o, cx + w * 0.18 + o, cy - h * 0.32 + o);
          path.quadraticBezierTo(cx + w * 0.34 + o, cy - h * 0.18 + o,
              cx + w * 0.28 + o, cy - h * 0.04 + o);
          path.quadraticBezierTo(cx + w * 0.34 + o, cy + h * 0.06 + o,
              cx + w * 0.28 + o, cy + h * 0.20 + o);
          path.quadraticBezierTo(
              cx + o, cy + h * 0.34 + o, cx - w * 0.28 + o, cy + h * 0.20 + o);
        }
        break;

      case ToothType.canine:
        if (isUpper) {
          path.moveTo(cx - w * 0.14 + o, cy - h * 0.10 + o);
          path.quadraticBezierTo(
              cx - w * 0.18 + o, cy + o, cx - w * 0.14 + o, cy + h * 0.08 + o);
          path.quadraticBezierTo(cx - w * 0.16 + o, cy + h * 0.22 + o,
              cx - w * 0.06 + o, cy + h * 0.36 + o);
          path.quadraticBezierTo(
              cx + o, cy + h * 0.42 + o, cx + w * 0.06 + o, cy + h * 0.36 + o);
          path.quadraticBezierTo(cx + w * 0.16 + o, cy + h * 0.22 + o,
              cx + w * 0.14 + o, cy + h * 0.08 + o);
          path.quadraticBezierTo(
              cx + w * 0.18 + o, cy + o, cx + w * 0.14 + o, cy - h * 0.10 + o);
          path.quadraticBezierTo(
              cx + o, cy - h * 0.36 + o, cx - w * 0.14 + o, cy - h * 0.10 + o);
        } else {
          path.moveTo(cx - w * 0.14 + o, cy + h * 0.10 + o);
          path.quadraticBezierTo(
              cx - w * 0.18 + o, cy + o, cx - w * 0.14 + o, cy - h * 0.08 + o);
          path.quadraticBezierTo(cx - w * 0.16 + o, cy - h * 0.22 + o,
              cx - w * 0.06 + o, cy - h * 0.36 + o);
          path.quadraticBezierTo(
              cx + o, cy - h * 0.42 + o, cx + w * 0.06 + o, cy - h * 0.36 + o);
          path.quadraticBezierTo(cx + w * 0.16 + o, cy - h * 0.22 + o,
              cx + w * 0.14 + o, cy - h * 0.08 + o);
          path.quadraticBezierTo(
              cx + w * 0.18 + o, cy + o, cx + w * 0.14 + o, cy + h * 0.10 + o);
          path.quadraticBezierTo(
              cx + o, cy + h * 0.36 + o, cx - w * 0.14 + o, cy + h * 0.10 + o);
        }
        break;

      case ToothType.incisor:
        if (isUpper) {
          path.moveTo(cx - w * 0.12 + o, cy - h * 0.16 + o);
          path.quadraticBezierTo(cx - w * 0.16 + o, cy - h * 0.02 + o,
              cx - w * 0.12 + o, cy + h * 0.08 + o);
          path.quadraticBezierTo(cx - w * 0.14 + o, cy + h * 0.26 + o,
              cx - w * 0.04 + o, cy + h * 0.38 + o);
          path.quadraticBezierTo(
              cx + o, cy + h * 0.42 + o, cx + w * 0.04 + o, cy + h * 0.38 + o);
          path.quadraticBezierTo(cx + w * 0.14 + o, cy + h * 0.26 + o,
              cx + w * 0.12 + o, cy + h * 0.08 + o);
          path.quadraticBezierTo(cx + w * 0.16 + o, cy - h * 0.02 + o,
              cx + w * 0.12 + o, cy - h * 0.16 + o);
          path.quadraticBezierTo(
              cx + o, cy - h * 0.32 + o, cx - w * 0.12 + o, cy - h * 0.16 + o);
        } else {
          path.moveTo(cx - w * 0.12 + o, cy + h * 0.16 + o);
          path.quadraticBezierTo(cx - w * 0.16 + o, cy + h * 0.02 + o,
              cx - w * 0.12 + o, cy - h * 0.08 + o);
          path.quadraticBezierTo(cx - w * 0.14 + o, cy - h * 0.26 + o,
              cx - w * 0.04 + o, cy - h * 0.38 + o);
          path.quadraticBezierTo(
              cx + o, cy - h * 0.42 + o, cx + w * 0.04 + o, cy - h * 0.38 + o);
          path.quadraticBezierTo(cx + w * 0.14 + o, cy - h * 0.26 + o,
              cx + w * 0.12 + o, cy - h * 0.08 + o);
          path.quadraticBezierTo(cx + w * 0.16 + o, cy + h * 0.02 + o,
              cx + w * 0.12 + o, cy + h * 0.16 + o);
          path.quadraticBezierTo(
              cx + o, cy + h * 0.32 + o, cx - w * 0.12 + o, cy + h * 0.16 + o);
        }
        break;
    }

    path.close();
    return path;
  }

  void _drawEnamelShine(Canvas canvas, Size size, Path toothPath) {
    final shineGradient = RadialGradient(
      center: const Alignment(-0.3, -0.3),
      radius: 0.6,
      colors: [
        Colors.white.withAlpha(isDark ? 60 : 100),
        Colors.white.withAlpha(0),
      ],
    );

    canvas.drawPath(
      toothPath,
      Paint()
        ..shader = shineGradient.createShader(
          Rect.fromLTWH(0, 0, size.width, size.height),
        )
        ..blendMode = BlendMode.overlay,
    );
  }

  void _drawSurfaceLines(
      Canvas canvas, Size size, ToothType type, bool isUpper) {
    final paint = Paint()
      ..color = isDark
          ? const Color(0xFF475569).withAlpha(80)
          : const Color(0xFF78716C).withAlpha(60)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final cx = size.width / 2;
    final cy = size.height / 2;

    canvas.drawLine(
      Offset(cx, size.height * 0.15),
      Offset(cx, size.height * 0.75),
      paint,
    );

    canvas.drawLine(
      Offset(size.width * 0.25, cy),
      Offset(size.width * 0.75, cy),
      paint,
    );

    if (type == ToothType.molar || type == ToothType.premolar) {
      canvas.drawLine(
        Offset(cx - size.width * 0.08, size.height * 0.15),
        Offset(cx - size.width * 0.08, size.height * 0.75),
        paint..strokeWidth = 0.8,
      );
      canvas.drawLine(
        Offset(cx + size.width * 0.08, size.height * 0.15),
        Offset(cx + size.width * 0.08, size.height * 0.75),
        paint,
      );
    }
  }

  void _drawExistingSurfaceOverlays(
      Canvas canvas, Size size, ToothType type, bool isUpper) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    final Map<String, Offset> positions = {
      'occlusal': Offset(cx, isUpper ? size.height * 0.22 : size.height * 0.78),
      'mesial': Offset(
          FDIChart.isRightSide(toothNumber)
              ? size.width * 0.18
              : size.width * 0.82,
          cy),
      'distal': Offset(
          FDIChart.isRightSide(toothNumber)
              ? size.width * 0.82
              : size.width * 0.18,
          cy),
      'buccal': Offset(cx, isUpper ? size.height * 0.42 : size.height * 0.58),
      'lingual': Offset(cx, isUpper ? size.height * 0.58 : size.height * 0.42),
      'cervical': Offset(cx, isUpper ? size.height * 0.78 : size.height * 0.22),
    };

    for (final entry in surfaces!.entries) {
      final pos = positions[entry.key];
      if (pos == null) continue;
      final color = _getConditionColor(entry.value.treatmentType);

      canvas.drawCircle(
        pos,
        12,
        Paint()
          ..color = color.withAlpha(isDark ? 60 : 50)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );

      canvas.drawCircle(pos, 6, Paint()..color = color);
      canvas.drawCircle(
          pos, 10, Paint()..color = color.withAlpha(isDark ? 80 : 60));
    }
  }

  void _drawSelectedSurfaceHighlight(
      Canvas canvas, Size size, ToothType type, bool isUpper) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    final Map<String, Rect> highlightRects = {
      'occlusal': Rect.fromCenter(
        center: Offset(cx, isUpper ? size.height * 0.22 : size.height * 0.78),
        width: size.width * 0.48,
        height: size.height * 0.18,
      ),
      'mesial': Rect.fromCenter(
        center: Offset(
            FDIChart.isRightSide(toothNumber)
                ? size.width * 0.18
                : size.width * 0.82,
            cy),
        width: size.width * 0.20,
        height: size.height * 0.52,
      ),
      'distal': Rect.fromCenter(
        center: Offset(
            FDIChart.isRightSide(toothNumber)
                ? size.width * 0.82
                : size.width * 0.18,
            cy),
        width: size.width * 0.20,
        height: size.height * 0.52,
      ),
      'buccal': Rect.fromCenter(
        center: Offset(cx, isUpper ? size.height * 0.42 : size.height * 0.58),
        width: size.width * 0.38,
        height: size.height * 0.20,
      ),
      'lingual': Rect.fromCenter(
        center: Offset(cx, isUpper ? size.height * 0.58 : size.height * 0.42),
        width: size.width * 0.38,
        height: size.height * 0.20,
      ),
      'cervical': Rect.fromCenter(
        center: Offset(cx, isUpper ? size.height * 0.78 : size.height * 0.22),
        width: size.width * 0.52,
        height: size.height * 0.16,
      ),
    };

    final rect = highlightRects[selectedSurface];
    if (rect == null) return;

    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(10));

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = DentalTheme.primary.withAlpha(isDark ? 50 : 40)
        ..style = PaintingStyle.fill
        ..blendMode = BlendMode.multiply,
    );

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = DentalTheme.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  void _drawAnatomy(Canvas canvas, Size size, ToothType type) {
    final paint = Paint()
      ..color = isDark
          ? const Color(0xFF475569).withAlpha(40)
          : const Color(0xFF78716C).withAlpha(30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    final cx = size.width / 2;
    final cy = size.height / 2;

    if (type == ToothType.molar) {
      canvas.drawCircle(Offset(cx, cy), 5, paint);
      canvas.drawLine(Offset(cx, cy - size.height * 0.15),
          Offset(cx, cy + size.height * 0.15), paint);
      canvas.drawLine(Offset(cx - size.width * 0.15, cy),
          Offset(cx + size.width * 0.15, cy), paint);
    } else if (type == ToothType.incisor) {
      canvas.drawLine(
        Offset(cx - size.width * 0.06, cy - size.height * 0.12),
        Offset(cx + size.width * 0.06, cy - size.height * 0.12),
        paint,
      );
    }
  }

  void _drawCervicalLine(Canvas canvas, Size size, bool isUpper) {
    final paint = Paint()
      ..color = isDark
          ? const Color(0xFF64748B).withAlpha(50)
          : const Color(0xFF9CA3AF).withAlpha(50)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final cervicalY =
        isUpper ? cy + size.height * 0.22 : cy - size.height * 0.22;

    final path = Path();
    path.moveTo(cx - size.width * 0.25, cervicalY);
    path.quadraticBezierTo(
        cx, cervicalY + (isUpper ? 3 : -3), cx + size.width * 0.25, cervicalY);

    canvas.drawPath(path, paint);
  }

  Color _getConditionColor(String? condition) {
    for (final entry in conditionConfigs.entries) {
      if (entry.key.toString().split('.').last == condition) {
        return isDark ? entry.value.darkColor : entry.value.color;
      }
    }
    return const Color(0xFF10B981);
  }

  @override
  bool shouldRepaint(covariant BigToothPainter oldDelegate) {
    return oldDelegate.selectedSurface != selectedSurface ||
        oldDelegate.surfaces != surfaces ||
        oldDelegate.isDark != isDark;
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  BACKWARD COMPATIBILITY WRAPPERS
// ═══════════════════════════════════════════════════════════════════════════════

class SurfaceSelectorSheet extends StatelessWidget {
  final int toothNumber;
  final ToothRecord? record;
  final Map<String, ToothRecord>? surfaces;
  final String patientId;
  final VoidCallback onSaved;

  const SurfaceSelectorSheet({
    super.key,
    required this.toothNumber,
    this.record,
    this.surfaces,
    required this.patientId,
    required this.onSaved,
  });

  @override
  Widget build(BuildContext context) {
    return UnifiedTreatmentDialog(
      toothNumber: toothNumber,
      record: record,
      surfaces: surfaces,
      patientId: patientId,
      isDark: false,
      onSaved: onSaved,
    );
  }
}

class TreatmentSelectorSheet extends StatelessWidget {
  final int toothNumber;
  final ToothRecord? record;
  final String patientId;
  final VoidCallback onSaved;

  const TreatmentSelectorSheet({
    super.key,
    required this.toothNumber,
    this.record,
    required this.patientId,
    required this.onSaved,
  });

  @override
  Widget build(BuildContext context) {
    return UnifiedTreatmentDialog(
      toothNumber: toothNumber,
      record: record,
      patientId: patientId,
      isDark: false,
      onSaved: onSaved,
    );
  }
}
