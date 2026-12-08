import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/models/circle_model.dart';
import '../../../state/auth_provider.dart';
import '../../../state/circle_events_provider.dart';

class RequestClubHeadDialog extends ConsumerStatefulWidget {
  final CircleModel circle;

  const RequestClubHeadDialog({super.key, required this.circle});

  static Future<void> show(BuildContext context, CircleModel circle) {
    return showDialog(
      context: context,
      builder: (context) => RequestClubHeadDialog(circle: circle),
    );
  }

  @override
  ConsumerState<RequestClubHeadDialog> createState() =>
      _RequestClubHeadDialogState();
}

class _RequestClubHeadDialogState extends ConsumerState<RequestClubHeadDialog> {
  final _reasonController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) return;

    final user = ref.read(authProvider).value;
    if (user == null) return;

    setState(() => _isSubmitting = true);

    try {
      final repo = ref.read(circleEventsRepositoryProvider);
      await repo.requestClubHeadRole(
        circleId: widget.circle.circleId,
        circleName: widget.circle.name,
        userId: user.uid,
        userName: user.name,
        userDept: '${user.department} • Year ${user.academicYear}',
        reason: reason,
      );

      ref.invalidate(pendingClubHeadRequestsProvider);

      if (!mounted) return;
      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.accentTeal,
          content: Text(
            'Application submitted for ${widget.circle.name}! Awaiting campus admin approval.',
            style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.tkmPurple.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.shield_outlined, color: AppColors.tkmPurple, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Apply for Club Head',
              style: AppTypography.titleLarge(
                isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Club: ${widget.circle.name}',
              style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentTeal),
            ),
            const SizedBox(height: 8),
            Text(
              'Club Heads can log campus events, generate join codes, and broadcast reminder alerts to students.',
              style: AppTypography.bodySmall(
                isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _reasonController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'State your role/position (e.g. Lead Organizer, Secretary 2026-27)...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _handleSubmit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryAccent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: _isSubmitting
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Submit Application'),
        ),
      ],
    );
  }
}
