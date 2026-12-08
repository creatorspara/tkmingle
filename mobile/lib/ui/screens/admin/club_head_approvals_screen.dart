import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/models/club_head_request_model.dart';
import '../../../state/circle_events_provider.dart';

class ClubHeadApprovalsScreen extends ConsumerStatefulWidget {
  const ClubHeadApprovalsScreen({super.key});

  @override
  ConsumerState<ClubHeadApprovalsScreen> createState() =>
      _ClubHeadApprovalsScreenState();
}

class _ClubHeadApprovalsScreenState
    extends ConsumerState<ClubHeadApprovalsScreen> {
  String? _processingId;

  Future<void> _handleDecision(ClubHeadRequestModel req, bool approve) async {
    setState(() => _processingId = req.id);
    try {
      final repo = ref.read(circleEventsRepositoryProvider);
      await repo.approveClubHeadRequest(req.id, approve);
      ref.invalidate(pendingClubHeadRequestsProvider);
      ref.invalidate(isClubHeadProvider(req.circleId));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: approve ? AppColors.accentTeal : Colors.red,
          content: Text(
            approve
                ? 'Approved ${req.userName} as Club Head for ${req.circleName}!'
                : 'Rejected nomination for ${req.userName}.',
            style: TextStyle(
              color: approve ? Colors.black : Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final requestsAsync = ref.watch(pendingClubHeadRequestsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Club Head Approvals'),
      ),
      body: SafeArea(
        child: requestsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Error loading requests: $err')),
          data: (requests) {
            if (requests.isEmpty) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified_user_outlined,
                        size: 56, color: isDark ? Colors.white24 : Colors.black26),
                    const SizedBox(height: 12),
                    Text(
                      'No Pending Nominations',
                      style: AppTypography.titleLarge(
                        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'All club head requests have been reviewed.',
                      style: AppTypography.labelSmall(
                        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      ),
                    ),
                  ],
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: requests.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final req = requests[index];
                final isBusy = _processingId == req.id;

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.tkmPurple.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              req.circleName,
                              style: const TextStyle(
                                color: AppColors.tkmPurple,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const Spacer(),
                          const Icon(Icons.pending_actions, size: 16, color: Colors.amber),
                          const SizedBox(width: 4),
                          const Text('Pending Review', style: TextStyle(fontSize: 11, color: Colors.amber)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        req.userName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        req.userDept,
                        style: const TextStyle(fontSize: 12, color: AppColors.darkTextMuted),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.deepNavy : AppColors.lightBackground,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '"${req.reason}"',
                          style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: isBusy ? null : () => _handleDecision(req, false),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red,
                                side: const BorderSide(color: Colors.red),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('Reject'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: isBusy ? null : () => _handleDecision(req, true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.accentTeal,
                                foregroundColor: Colors.black,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: isBusy
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                                  : const Text('Approve Head', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
