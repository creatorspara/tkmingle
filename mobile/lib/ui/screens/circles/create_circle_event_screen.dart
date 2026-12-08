import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/models/circle_model.dart';
import '../../../state/auth_provider.dart';
import '../../../state/circle_events_provider.dart';

class CreateCircleEventScreen extends ConsumerStatefulWidget {
  final CircleModel circle;

  const CreateCircleEventScreen({super.key, required this.circle});

  @override
  ConsumerState<CreateCircleEventScreen> createState() =>
      _CreateCircleEventScreenState();
}

class _CreateCircleEventScreenState
    extends ConsumerState<CreateCircleEventScreen> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _venueController =
      TextEditingController(text: 'Civil Seminar Hall, TKMCE');
  final _customCodeController = TextEditingController();

  DateTime _startDate = DateTime.now().add(const Duration(days: 2));
  TimeOfDay _startTime = const TimeOfDay(hour: 10, minute: 0);
  DateTime _endDate = DateTime.now().add(const Duration(days: 2));
  TimeOfDay _endTime = const TimeOfDay(hour: 13, minute: 0);

  bool _isPublishing = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _venueController.dispose();
    _customCodeController.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate;
        }
      });
    }
  }

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked != null) {
      setState(() => _startTime = picked);
    }
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime,
    );
    if (picked != null) {
      setState(() => _endTime = picked);
    }
  }

  Future<void> _handlePublish() async {
    final title = _titleController.text.trim();
    final desc = _descController.text.trim();
    final venue = _venueController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an event title')),
      );
      return;
    }

    final user = ref.read(authProvider).value;
    if (user == null) return;

    setState(() => _isPublishing = true);

    try {
      final start = DateTime(
        _startDate.year,
        _startDate.month,
        _startDate.day,
        _startTime.hour,
        _startTime.minute,
      );
      final end = DateTime(
        _endDate.year,
        _endDate.month,
        _endDate.day,
        _endTime.hour,
        _endTime.minute,
      );

      final repo = ref.read(circleEventsRepositoryProvider);
      final newEvent = await repo.createEvent(
        circleId: widget.circle.circleId,
        circleName: widget.circle.name,
        title: title,
        description: desc,
        venue: venue,
        startTime: start,
        endTime: end,
        createdBy: user.uid,
        customCode: _customCodeController.text.trim().isNotEmpty
            ? _customCodeController.text.trim().toUpperCase()
            : null,
      );

      ref.invalidate(circleEventsListProvider(widget.circle.circleId));
      ref.invalidate(userJoinedEventsProvider);

      if (!mounted) return;
      setState(() => _isPublishing = false);

      _showSuccessDialog(newEvent.joinCode, newEvent.title);
    } catch (e) {
      if (mounted) {
        setState(() => _isPublishing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to publish event: $e')),
        );
      }
    }
  }

  void _showSuccessDialog(String joinCode, String title) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: AppColors.accentTeal, size: 28),
            SizedBox(width: 10),
            Text('Event Logged!'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Event "$title" has been created for ${widget.circle.name}.'),
            const SizedBox(height: 16),
            const Text('SHAREABLE EVENT CODE:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.tkmPurple.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.tkmPurple, width: 1.5),
              ),
              child: Row(
                children: [
                  Text(
                    joinCode,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                      color: AppColors.tkmPurple,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.copy, color: AppColors.tkmPurple),
                    tooltip: 'Copy Code',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: joinCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Event code copied to clipboard!')),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Share this code with students on TKMingle. Entering it in Circles will auto-join them and schedule smart alarm reminders.',
              style: TextStyle(fontSize: 11, color: AppColors.darkTextMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(); // dialog
              Navigator.of(context).pop(); // screen
            },
            child: const Text('Done'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final shareText =
                  '🎉 Join our upcoming event "$title" on TKMingle!\nUse Code: $joinCode in Campus Circles to get auto-reminders.\nSee you at ${_venueController.text.trim()}!';
              Clipboard.setData(ClipboardData(text: shareText));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Share text copied! Paste it in chat or campus whispers.')),
              );
            },
            icon: const Icon(Icons.share, size: 16),
            label: const Text('Share Code'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentTeal,
              foregroundColor: Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('EEE, MMM d, yyyy');

    return Scaffold(
      appBar: AppBar(
        title: Text('Log Event • ${widget.circle.name}'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'EVENT DETAILS',
                style: AppTypography.labelSmall(AppColors.primaryAccent),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: 'Event Title *',
                  hintText: 'e.g. Flutter Bootcamp, Robotics Hack Sprint',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _descController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Event Description',
                  hintText: 'What will students learn or do at this event?',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _venueController,
                decoration: InputDecoration(
                  labelText: 'Venue / Hall *',
                  hintText: 'e.g. Civil Seminar Hall, APJ Hall, Online',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'DATE & TIMING',
                style: AppTypography.labelSmall(AppColors.primaryAccent),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _pickStartDate,
                icon: const Icon(Icons.calendar_today, size: 16),
                label: Text('Event Date: ${dateFormat.format(_startDate)}'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  minimumSize: const Size(double.infinity, 44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickStartTime,
                      icon: const Icon(Icons.access_time, size: 16),
                      label: Text('Starts: ${_startTime.format(context)}'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickEndTime,
                      icon: const Icon(Icons.timer_outlined, size: 16),
                      label: Text('Ends: ${_endTime.format(context)}'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'JOIN CODE (OPTIONAL CUSTOM CODE)',
                style: AppTypography.labelSmall(AppColors.primaryAccent),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _customCodeController,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'Custom Code (Leave empty to auto-generate)',
                  hintText: 'e.g. ISTE-2026',
                  prefixIcon: const Icon(Icons.vpn_key_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isPublishing ? null : _handlePublish,
                  icon: const Icon(Icons.publish_rounded),
                  label: _isPublishing
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Publish Event & Generate Join Code'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
