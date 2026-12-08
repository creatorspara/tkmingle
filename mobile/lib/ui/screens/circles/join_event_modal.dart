import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/event_alarm_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/models/circle_event_model.dart';
import '../../../state/auth_provider.dart';
import '../../../state/circle_events_provider.dart';
import '../../../state/circle_provider.dart';

class JoinEventModal extends ConsumerStatefulWidget {
  const JoinEventModal({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const JoinEventModal(),
    );
  }

  @override
  ConsumerState<JoinEventModal> createState() => _JoinEventModalState();
}

class _JoinEventModalState extends ConsumerState<JoinEventModal> {
  final _codeController = TextEditingController();
  CircleEventModel? _foundEvent;
  bool _isChecking = false;
  bool _isJoining = false;
  String? _errorMessage;
  int _customMinutes = 15;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _handleLookupCode() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) return;

    setState(() {
      _isChecking = true;
      _errorMessage = null;
      _foundEvent = null;
    });

    try {
      final repo = ref.read(circleEventsRepositoryProvider);
      final event = await repo.getEventByCode(code);
      if (!mounted) return;

      if (event == null) {
        setState(() {
          _errorMessage = 'No active event found with code "$code". Please check and try again.';
          _isChecking = false;
        });
      } else {
        setState(() {
          _foundEvent = event;
          _isChecking = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isChecking = false;
        });
      }
    }
  }

  Future<void> _handleConfirmJoin() async {
    final event = _foundEvent;
    if (event == null) return;

    final user = ref.read(authProvider).value;
    if (user == null) return;

    setState(() => _isJoining = true);

    try {
      final repo = ref.read(circleEventsRepositoryProvider);
      final updated = await repo.joinEventByCode(
        event.joinCode,
        userId: user.uid,
        customReminderMinutes: _customMinutes,
      );

      // Schedule local alarms
      final scheduledAlarms = await EventAlarmService().scheduleEventAlarms(
        updated,
        customMinutes: _customMinutes,
      );

      // Invalidate providers
      ref.invalidate(userJoinedEventsProvider);
      ref.invalidate(circleEventsListProvider(event.circleId));
      ref.invalidate(joinedCirclesProvider);

      if (!mounted) return;
      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.tkmPurple,
          content: Text(
            '🎉 Joined "${event.title}"! $scheduledAlarms smart reminder alarms scheduled.',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to join: $e';
          _isJoining = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: bottomInset + 20,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.accentTeal.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.confirmation_number_outlined, color: AppColors.accentTeal, size: 22),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Join Circle Event',
                      style: AppTypography.titleLarge(
                        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                    ),
                    Text(
                      'Enter event code shared by club heads',
                      style: AppTypography.labelSmall(
                        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            // Code Input Row
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5),
                    decoration: InputDecoration(
                      hintText: 'e.g. ISTE-9842',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onSubmitted: (_) => _handleLookupCode(),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: _isChecking ? null : _handleLookupCode,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isChecking
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Verify'),
                ),
              ],
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(_errorMessage!, style: const TextStyle(color: Colors.red, fontSize: 12)),
              ),
            ],
            // Event Preview Card
            if (_foundEvent != null) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.deepNavy : AppColors.lightBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.accentTeal.withOpacity(0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.tkmPurple.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _foundEvent!.circleName,
                            style: const TextStyle(color: AppColors.tkmPurple, fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                        ),
                        const Spacer(),
                        const Icon(Icons.location_on, size: 14, color: AppColors.accentTeal),
                        const SizedBox(width: 4),
                        Text(_foundEvent!.venue, style: const TextStyle(fontSize: 11, color: AppColors.darkTextMuted)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _foundEvent!.title,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _foundEvent!.description,
                      style: const TextStyle(fontSize: 12, color: AppColors.darkTextSecondary),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    // Reminders options
                    const Text('Automatic Smart Reminders:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    const SizedBox(height: 4),
                    const Row(
                      children: [
                        Icon(Icons.check_circle, size: 14, color: AppColors.accentTeal),
                        SizedBox(width: 6),
                        Text('1 Day Before (24h heads-up)', style: TextStyle(fontSize: 11)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    const Row(
                      children: [
                        Icon(Icons.check_circle, size: 14, color: AppColors.accentTeal),
                        SizedBox(width: 6),
                        Text('30 Minutes Before', style: TextStyle(fontSize: 11)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Text('Final Call Reminder: ', style: TextStyle(fontSize: 11)),
                        DropdownButton<int>(
                          value: _customMinutes,
                          isDense: true,
                          underline: const SizedBox(),
                          items: const [
                            DropdownMenuItem(value: 10, child: Text('10 mins before', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: 15, child: Text('15 mins before (Default)', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: 30, child: Text('30 mins before', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: 45, child: Text('45 mins before', style: TextStyle(fontSize: 11))),
                          ],
                          onChanged: (val) {
                            if (val != null) setState(() => _customMinutes = val);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isJoining ? null : _handleConfirmJoin,
                  icon: const Icon(Icons.alarm_add_rounded),
                  label: _isJoining
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Confirm & Schedule Alarms'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentTeal,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
