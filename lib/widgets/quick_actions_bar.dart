import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class QuickActionsBar extends StatelessWidget {
  final bool isDark;

  const QuickActionsBar({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final actions = [
      _QuickAction(
        icon: Icons.add_circle_rounded,
        label: 'موعد',
        color: const Color(0xFF6C5DD3),
        onTap: () => context.go('/appointments'),
      ),
      _QuickAction(
        icon: Icons.person_add_rounded,
        label: 'مريض',
        color: const Color(0xFF10B981),
        onTap: () => context.go('/patients'),
      ),
      _QuickAction(
        icon: Icons.receipt_long_rounded,
        label: 'فاتورة',
        color: const Color(0xFFF59E0B),
        onTap: () => context.go('/billing'),
      ),
      _QuickAction(
        icon: Icons.upload_file_rounded,
        label: 'أشعة',
        color: const Color(0xFF3B82F6),
        onTap: () => context.go('/medical-files'),
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        textDirection: TextDirection.rtl,
        children: actions
            .map((action) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: _buildActionButton(action),
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _buildActionButton(_QuickAction action) {
    return InkWell(
      onTap: action.onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : Colors.grey.shade100,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: action.color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(action.icon, color: action.color, size: 18),
            ),
            const SizedBox(height: 4),
            Text(
              action.label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
}
