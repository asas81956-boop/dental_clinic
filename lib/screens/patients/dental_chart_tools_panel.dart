import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  TOOLS PANEL — Drag & Drop Sidebar for Dental Chart
//  ملف منفصل — لا يعدل على الكود الأصلي نهائياً
// ═══════════════════════════════════════════════════════════════════════════════

/// Provider للحالة المسحوبة حالياً
final draggedConditionProvider =
    StateProvider<DraggableCondition?>((ref) => null);

/// Provider لإظهار/إخفاء اللوحة
final toolsPanelVisibleProvider = StateProvider<bool>((ref) => true);

/// نموذج الحالة القابلة للسحب
class DraggableCondition {
  final String id;
  final String name;
  final Color color;
  final Color darkColor;
  final IconData icon;
  final String? category;

  const DraggableCondition({
    required this.id,
    required this.name,
    required this.color,
    required this.darkColor,
    required this.icon,
    this.category,
  });
}

/// الحالات الشائعة (الأكثر استخداماً) — ترتيب حسب الأولوية
final List<DraggableCondition> quickConditions = [
  const DraggableCondition(
    id: 'caries',
    name: 'تسوس',
    color: Color(0xFFDC2626),
    darkColor: Color(0xFF7F1D1D),
    icon: Icons.warning_rounded,
    category: 'caries',
  ),
  const DraggableCondition(
    id: 'filled',
    name: 'حشوة',
    color: Color(0xFF2563EB),
    darkColor: Color(0xFF1E3A8A),
    icon: Icons.circle_rounded,
    category: 'restoration',
  ),
  const DraggableCondition(
    id: 'crown',
    name: 'تاج',
    color: Color(0xFFD97706),
    darkColor: Color(0xFF78350F),
    icon: Icons.diamond_rounded,
    category: 'prosthesis',
  ),
  const DraggableCondition(
    id: 'rootCanal',
    name: 'عصب',
    color: Color(0xFF7C3AED),
    darkColor: Color(0xFF4C1D95),
    icon: Icons.account_tree_rounded,
    category: 'endodontics',
  ),
  const DraggableCondition(
    id: 'extraction',
    name: 'خلع',
    color: Color(0xFF991B1B),
    darkColor: Color(0xFF450A0A),
    icon: Icons.remove_circle_rounded,
    category: 'surgery',
  ),
  const DraggableCondition(
    id: 'implant',
    name: 'زرعة',
    color: Color(0xFF059669),
    darkColor: Color(0xFF064E3B),
    icon: Icons.add_circle_rounded,
    category: 'surgery',
  ),
  const DraggableCondition(
    id: 'missing',
    name: 'مفقود',
    color: Color(0xFF6B7280),
    darkColor: Color(0xFF1F2937),
    icon: Icons.remove_rounded,
    category: 'missing',
  ),
  const DraggableCondition(
    id: 'calculus',
    name: 'جير',
    color: Color(0xFF92400E),
    darkColor: Color(0xFF451A03),
    icon: Icons.grain_rounded,
    category: 'periodontal',
  ),
  const DraggableCondition(
    id: 'fracture',
    name: 'كسر',
    color: Color(0xFFB91C1C),
    darkColor: Color(0xFF450A0A),
    icon: Icons.broken_image_rounded,
    category: 'trauma',
  ),
  const DraggableCondition(
    id: 'custom',
    name: 'مخصص',
    color: Color(0xFF6B7280),
    darkColor: Color(0xFF1F2937),
    icon: Icons.edit_note_rounded,
    category: 'custom',
  ),
];

// ═══════════════════════════════════════════════════════════════════════════════
//  TOOLS PANEL WIDGET — لوحة الأدوات على اليمين
// ═══════════════════════════════════════════════════════════════════════════════

class DentalToolsPanel extends ConsumerWidget {
  final bool isDark;
  final VoidCallback? onConditionDropped;

  const DentalToolsPanel({
    super.key,
    required this.isDark,
    this.onConditionDropped,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isVisible = ref.watch(toolsPanelVisibleProvider);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: isVisible ? 72 : 36,
      child: Column(
        children: [
          // زر إظهار/إخفاء
          _buildToggleButton(ref, isVisible, isDark),
          const SizedBox(height: 8),
          // عنوان اللوحة
          if (isVisible) ...[
            _buildPanelHeader(isDark),
            const SizedBox(height: 8),
            const Divider(height: 1, indent: 8, endIndent: 8),
            const SizedBox(height: 8),
          ],
          // قائمة الحالات القابلة للسحب
          Expanded(
            child: isVisible
                ? ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    itemCount: quickConditions.length,
                    itemBuilder: (context, index) {
                      return _buildDraggableItem(
                        context,
                        ref,
                        quickConditions[index],
                        isDark,
                      );
                    },
                  )
                : const SizedBox.shrink(),
          ),
          if (isVisible) ...[
            const SizedBox(height: 8),
            const Divider(height: 1, indent: 8, endIndent: 8),
            const SizedBox(height: 8),
            _buildDragHint(isDark),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildToggleButton(WidgetRef ref, bool isVisible, bool isDark) {
    return InkWell(
      onTap: () =>
          ref.read(toolsPanelVisibleProvider.notifier).state = !isVisible,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark ? const Color(0xFF475569) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Icon(
          isVisible ? Icons.chevron_right : Icons.chevron_left,
          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
          size: 18,
        ),
      ),
    );
  }

  Widget _buildPanelHeader(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF3B82F6)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.handyman, color: Colors.white, size: 12),
          SizedBox(width: 4),
          Text(
            'أدوات',
            style: TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDraggableItem(
    BuildContext context,
    WidgetRef ref,
    DraggableCondition condition,
    bool isDark,
  ) {
    final baseColor = isDark ? condition.darkColor : condition.color;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: Draggable<DraggableCondition>(
        data: condition,
        feedback: _buildDragFeedback(condition, isDark),
        childWhenDragging: Opacity(
          opacity: 0.3,
          child: _buildToolChip(condition, baseColor, isDark, isDragging: true),
        ),
        onDragStarted: () {
          ref.read(draggedConditionProvider.notifier).state = condition;
        },
        onDragEnd: (_) {
          ref.read(draggedConditionProvider.notifier).state = null;
        },
        onDraggableCanceled: (_, __) {
          ref.read(draggedConditionProvider.notifier).state = null;
        },
        child: _buildToolChip(condition, baseColor, isDark, isDragging: false),
      ),
    );
  }

  Widget _buildToolChip(
    DraggableCondition condition,
    Color baseColor,
    bool isDark, {
    required bool isDragging,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 60,
      height: 56,
      decoration: BoxDecoration(
        color: isDragging
            ? baseColor.withAlpha(isDark ? 20 : 10)
            : (isDark ? condition.darkColor : condition.color)
                .withAlpha(isDark ? 25 : 15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDragging
              ? baseColor.withAlpha(80)
              : baseColor.withAlpha(isDark ? 50 : 40),
          width: isDragging ? 2 : 1,
        ),
        boxShadow: isDragging
            ? [
                BoxShadow(
                  color: baseColor.withAlpha(40),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            condition.icon,
            color: baseColor,
            size: 20,
          ),
          const SizedBox(height: 3),
          Text(
            condition.name,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: isDark ? const Color(0xFFF1F5F9) : const Color(0xFF374151),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDragFeedback(DraggableCondition condition, bool isDark) {
    return Material(
      color: Colors.transparent,
      elevation: 0,
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: (isDark ? condition.darkColor : condition.color)
              .withAlpha(isDark ? 80 : 60),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? condition.darkColor : condition.color,
            width: 2.5,
          ),
          boxShadow: [
            BoxShadow(
              color: (isDark ? condition.darkColor : condition.color)
                  .withAlpha(100),
              blurRadius: 20,
              spreadRadius: 4,
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(condition.icon, color: Colors.white, size: 24),
            const SizedBox(height: 2),
            Text(
              condition.name,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDragHint(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        children: [
          Icon(
            Icons.touch_app,
            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            size: 14,
          ),
          const SizedBox(height: 2),
          Text(
            'اسحب\nوأفلت',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.w600,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  TOOTH DROP TARGET — تغليف السن لاستقبال الإفلات
//  هذا الملف يُستخدم كـ Wrapper حول _buildToothWidget الموجود
// ═══════════════════════════════════════════════════════════════════════════════

class ToothDropTarget extends ConsumerWidget {
  final int toothNumber;
  final bool isUpper;
  final bool isDark;
  final Widget child;
  final Function(DraggableCondition condition, int toothNumber)? onDrop;

  const ToothDropTarget({
    super.key,
    required this.toothNumber,
    required this.isUpper,
    required this.isDark,
    required this.child,
    this.onDrop,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draggedCondition = ref.watch(draggedConditionProvider);

    return DragTarget<DraggableCondition>(
      onWillAcceptWithDetails: (details) {
        // نستقبل أي حالة مسحوبة
        return true;
      },
      onAcceptWithDetails: (details) {
        // عند الإفلات — نفذ السلوك
        if (onDrop != null) {
          onDrop!(details.data, toothNumber);
        }
        // نخفي الحالة المسحوبة
        ref.read(draggedConditionProvider.notifier).state = null;
      },
      builder: (context, candidateData, rejectedData) {
        final isHovering = candidateData.isNotEmpty;
        final isValidDrop = draggedCondition != null;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            boxShadow: isHovering && isValidDrop
                ? [
                    BoxShadow(
                      color: (isDark
                              ? draggedCondition!.darkColor
                              : draggedCondition!.color)
                          .withAlpha(120),
                      blurRadius: 15,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
            border: isHovering && isValidDrop
                ? Border.all(
                    color: isDark
                        ? draggedCondition!.darkColor
                        : draggedCondition!.color,
                    width: 2.5,
                  )
                : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              child,
              // مؤشر الإفلات النشط
              if (isHovering && isValidDrop)
                Positioned(
                  top: 2,
                  right: 2,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: (isDark
                              ? draggedCondition!.darkColor
                              : draggedCondition!.color)
                          .withAlpha(isDark ? 200 : 180),
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(60),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Text(
                      draggedCondition!.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  QUICK APPLY DIALOG — حوار سريع عند الإفلات (اختياري)
// ═══════════════════════════════════════════════════════════════════════════════

class QuickApplyDialog extends StatelessWidget {
  final int toothNumber;
  final DraggableCondition condition;
  final bool isDark;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  const QuickApplyDialog({
    super.key,
    required this.toothNumber,
    required this.condition,
    required this.isDark,
    this.onConfirm,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 300,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(isDark ? 80 : 40),
              blurRadius: 30,
              spreadRadius: 5,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // أيقونة الحالة
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: (isDark ? condition.darkColor : condition.color)
                    .withAlpha(isDark ? 30 : 20),
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDark ? condition.darkColor : condition.color,
                  width: 2,
                ),
              ),
              child: Icon(
                condition.icon,
                color: isDark ? condition.darkColor : condition.color,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'تطبيق الحالة',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color:
                    isDark ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'هل تريد تطبيق "${condition.name}" على السن رقم $toothNumber؟',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color:
                    isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onCancel ?? () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF64748B),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      side: BorderSide(
                        color: isDark
                            ? const Color(0xFF475569)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: const Text('إلغاء'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: onConfirm ?? () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isDark ? condition.darkColor : condition.color,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 4,
                    ),
                    child: const Text(
                      'تطبيق',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
