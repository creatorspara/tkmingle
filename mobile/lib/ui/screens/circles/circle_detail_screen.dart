import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/services/event_alarm_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/models/circle_event_model.dart';
import '../../../data/models/post_model.dart';
import '../../../state/auth_provider.dart';
import '../../../state/circle_events_provider.dart';
import '../../../state/circle_provider.dart';
import '../../components/custom_button.dart';
import '../../components/empty_state_view.dart';
import '../../components/profile_avatar.dart';
import '../../components/status_badge.dart';
import 'create_circle_event_screen.dart';
import 'request_club_head_dialog.dart';

class CircleDetailScreen extends ConsumerStatefulWidget {
  final String circleId;

  const CircleDetailScreen({super.key, required this.circleId});

  @override
  ConsumerState<CircleDetailScreen> createState() => _CircleDetailScreenState();
}

class _CircleDetailScreenState extends ConsumerState<CircleDetailScreen> {
  final _postController = TextEditingController();
  bool _isPosting = false;
  int _selectedTab = 0; // 0: Discussions, 1: Events & Workshops

  @override
  void dispose() {
    _postController.dispose();
    super.dispose();
  }

  Future<void> _handleCreatePost(String circleName) async {
    final text = _postController.text.trim();
    if (text.isEmpty) return;

    final user = ref.read(authProvider).value;
    if (user == null) return;

    setState(() => _isPosting = true);
    await ref.read(circleRepositoryProvider).createPost(
          circleId: widget.circleId,
          circleName: circleName,
          authorId: user.uid,
          authorName: user.name,
          authorDept: '${user.department} • ${user.academicYear}',
          authorImage: user.profileImage,
          content: text,
        );

    _postController.clear();
    ref.invalidate(circlePostsProvider(widget.circleId));
    if (mounted) setState(() => _isPosting = false);
  }

  Future<void> _handleJoinEvent(CircleEventModel event) async {
    final user = ref.read(authProvider).value;
    if (user == null) return;

    try {
      final repo = ref.read(circleEventsRepositoryProvider);
      final updated = await repo.joinEventByCode(
        event.joinCode,
        userId: user.uid,
      );

      final alarms = await EventAlarmService().scheduleEventAlarms(updated);
      ref.invalidate(circleEventsListProvider(widget.circleId));
      ref.invalidate(userJoinedEventsProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.tkmPurple,
          content: Text(
            '🎉 Joined "${event.title}"! $alarms smart reminder alarms scheduled.',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error joining event: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUser = ref.watch(authProvider).value;
    final circleAsync = ref.watch(circleDetailProvider(widget.circleId));
    final postsAsync = ref.watch(circlePostsProvider(widget.circleId));
    final eventsAsync = ref.watch(circleEventsListProvider(widget.circleId));
    final isHead = ref.watch(isClubHeadProvider(widget.circleId)).value ?? false;

    return circleAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, _) =>
          Scaffold(appBar: AppBar(), body: Center(child: Text('Error: $err'))),
      data: (circle) {
        if (circle == null) {
          return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('Circle not found')));
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(circle.name),
            actions: [
              if (isHead)
                IconButton(
                  tooltip: 'Log New Event',
                  icon: const Icon(Icons.add_alert_rounded,
                      color: AppColors.accentTeal),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CreateCircleEventScreen(circle: circle),
                    ),
                  ),
                ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (val) {
                  if (val == 'share') {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Invite link copied for ${circle.name}!')),
                    );
                  } else if (val == 'apply_head') {
                    RequestClubHeadDialog.show(context, circle);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'share',
                    child: Row(
                      children: [
                        Icon(Icons.share_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('Share Circle'),
                      ],
                    ),
                  ),
                  if (!isHead)
                    const PopupMenuItem(
                      value: 'apply_head',
                      child: Row(
                        children: [
                          Icon(Icons.shield_outlined, size: 18, color: AppColors.tkmPurple),
                          SizedBox(width: 10),
                          Text('Apply for Club Head'),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Header Details
                SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkCard : AppColors.lightCard,
                      border: Border(
                        bottom: BorderSide(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: AppColors.primaryAccent.withOpacity(0.18),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              alignment: Alignment.center,
                              child: Text(circle.icon,
                                  style: const TextStyle(fontSize: 28)),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          circle.name,
                                          style: AppTypography.headlineLarge(
                                            isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                          ),
                                        ),
                                      ),
                                      if (isHead)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.accentTeal.withOpacity(0.18),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: const Text('Club Head', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.accentTeal)),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      StatusBadge(
                                        text: circle.category,
                                        color: AppColors.secondaryAccent,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${circle.memberCount} Campus Members',
                                        style: AppTypography.bodyMedium(
                                          isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          circle.description,
                          style: AppTypography.bodyLarge(
                            isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Join / Leave Button
                        CustomButton(
                          text: circle.isMember ? 'Leave Circle' : 'Join This Circle',
                          icon: circle.isMember ? Icons.check : Icons.group_add,
                          variant: circle.isMember ? ButtonVariant.outline : ButtonVariant.primary,
                          width: double.infinity,
                          onPressed: () async {
                            if (currentUser == null) return;
                            final repo = ref.read(circleRepositoryProvider);
                            if (circle.isMember) {
                              await repo.leaveCircle(circle.circleId, currentUser.uid);
                            } else {
                              await repo.joinCircle(circle.circleId, currentUser.uid);
                            }
                            ref.invalidate(circleDetailProvider(widget.circleId));
                            ref.invalidate(circlesListProvider);
                            ref.invalidate(joinedCirclesProvider);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                // Section Tab Switcher (Discussions vs Events)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.deepNavy : AppColors.lightBackground,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => setState(() => _selectedTab = 0),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: _selectedTab == 0
                                      ? (isDark ? AppColors.darkCard : Colors.white)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: _selectedTab == 0
                                      ? [const BoxShadow(color: Colors.black12, blurRadius: 4)]
                                      : null,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Discussions',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: _selectedTab == 0 ? AppColors.primaryAccent : AppColors.darkTextMuted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => setState(() => _selectedTab = 1),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: _selectedTab == 1
                                      ? (isDark ? AppColors.darkCard : Colors.white)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: _selectedTab == 1
                                      ? [const BoxShadow(color: Colors.black12, blurRadius: 4)]
                                      : null,
                                ),
                                alignment: Alignment.center,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      'Events & Workshops',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: _selectedTab == 1 ? AppColors.accentTeal : AppColors.darkTextMuted,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.accentTeal.withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text('v3.0', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppColors.accentTeal)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Tab 0: Discussions
                if (_selectedTab == 0) ...[
                  if (circle.isMember)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkCard : AppColors.lightCard,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                            ),
                          ),
                          child: Column(
                            children: [
                              TextField(
                                controller: _postController,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  hintText: 'Share an update, question, or project invite with this circle...',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  fillColor: Colors.transparent,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primaryAccent,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                                    ),
                                    onPressed: _isPosting ? null : () => _handleCreatePost(circle.name),
                                    child: _isPosting
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                          )
                                        : const Text('Post to Circle'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  postsAsync.when(
                    loading: () => const SliverToBoxAdapter(
                      child: Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())),
                    ),
                    error: (err, _) => SliverToBoxAdapter(child: Center(child: Text('Error: $err'))),
                    data: (posts) {
                      if (posts.isEmpty) {
                        return const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: EmptyStateView(
                              icon: Icons.chat_outlined,
                              title: 'No Discussions Yet',
                              message: 'Start the conversation by posting an update or question to this circle!',
                            ),
                          ),
                        );
                      }

                      return SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final post = posts[index];
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                              child: _PostTile(post: post),
                            );
                          },
                          childCount: posts.length,
                        ),
                      );
                    },
                  ),
                ],
                // Tab 1: Events & Workshops
                if (_selectedTab == 1) ...[
                  if (isHead)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => CreateCircleEventScreen(circle: circle),
                            ),
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text('Log New Event & Get Join Code'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accentTeal,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ),
                  eventsAsync.when(
                    loading: () => const SliverToBoxAdapter(
                      child: Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())),
                    ),
                    error: (err, _) => SliverToBoxAdapter(child: Center(child: Text('Error: $err'))),
                    data: (events) {
                      if (events.isEmpty) {
                        return SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: EmptyStateView(
                              icon: Icons.event_available_outlined,
                              title: 'No Scheduled Events',
                              message: isHead
                                  ? 'As Club Head, you can log an event above to generate join codes and smart alarms!'
                                  : 'No events scheduled yet for ${circle.name}. Check back soon!',
                            ),
                          ),
                        );
                      }

                      return SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final event = events[index];
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              child: _EventCard(
                                event: event,
                                onJoin: () => _handleJoinEvent(event),
                              ),
                            );
                          },
                          childCount: events.length,
                        ),
                      );
                    },
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EventCard extends StatelessWidget {
  final CircleEventModel event;
  final VoidCallback onJoin;

  const _EventCard({required this.event, required this.onJoin});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateFormat = DateFormat('EEE, MMM d • h:mm a');

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: event.isAttending
              ? AppColors.accentTeal.withOpacity(0.5)
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: event.isAttending ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.tkmPurple.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    dateFormat.format(event.startTime),
                    style: const TextStyle(
                      color: AppColors.tkmPurple,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
                const Spacer(),
                const Icon(Icons.location_on_outlined, size: 14, color: AppColors.accentTeal),
                const SizedBox(width: 4),
                Text(event.venue, style: const TextStyle(fontSize: 11, color: AppColors.darkTextMuted)),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              event.title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              event.description,
              style: const TextStyle(fontSize: 12, color: AppColors.darkTextSecondary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isDark ? AppColors.deepNavy : AppColors.lightBackground,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Text('Join Code: ', style: TextStyle(fontSize: 11, color: AppColors.darkTextMuted)),
                  Text(
                    event.joinCode,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.tkmPurple, letterSpacing: 1),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: event.joinCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Code copied to clipboard!')),
                      );
                    },
                    child: const Icon(Icons.copy, size: 16, color: AppColors.darkTextMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  '${event.attendeeCount} attending',
                  style: const TextStyle(fontSize: 12, color: AppColors.darkTextMuted),
                ),
                const Spacer(),
                if (event.isAttending)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.accentTeal.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.alarm_on, size: 14, color: AppColors.accentTeal),
                        SizedBox(width: 6),
                        Text('Alarms Set', style: TextStyle(color: AppColors.accentTeal, fontWeight: FontWeight.bold, fontSize: 11)),
                      ],
                    ),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: onJoin,
                    icon: const Icon(Icons.alarm_add, size: 14),
                    label: const Text('Join & Set Alarms'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryAccent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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

class _PostTile extends ConsumerWidget {
  final PostModel post;

  const _PostTile({required this.post});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/post/${post.postId}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ProfileAvatar(
                    imageUrl: post.authorImage,
                    name: post.authorName,
                    radius: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          post.authorName,
                          style: AppTypography.titleMedium(
                            isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                        ),
                        Text(
                          post.authorDept,
                          style: AppTypography.labelSmall(AppColors.secondaryAccent),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                post.content,
                style: AppTypography.bodyLarge(
                  isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  IconButton(
                    icon: Icon(
                      post.isLiked ? Icons.favorite : Icons.favorite_border,
                      size: 20,
                      color: post.isLiked ? AppColors.highlightWarm : null,
                    ),
                    onPressed: () {
                      ref.read(circleRepositoryProvider).toggleLikePost(post.postId);
                      ref.invalidate(circlePostsProvider(post.circleId));
                    },
                  ),
                  Text('${post.likesCount}'),
                  const SizedBox(width: 18),
                  const Icon(Icons.mode_comment_outlined, size: 18),
                  const SizedBox(width: 6),
                  Text('${post.commentsCount} comments'),
                  const Spacer(),
                  const Icon(Icons.arrow_forward_ios, size: 13, color: AppColors.darkTextMuted),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
