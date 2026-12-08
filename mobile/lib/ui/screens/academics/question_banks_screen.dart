import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/models/question_bank_model.dart';
import '../../../state/auth_provider.dart';
import '../../../state/question_bank_provider.dart';
import '../../components/empty_state_view.dart';

class QuestionBanksScreen extends ConsumerStatefulWidget {
  const QuestionBanksScreen({super.key});

  @override
  ConsumerState<QuestionBanksScreen> createState() => _QuestionBanksScreenState();
}

class _QuestionBanksScreenState extends ConsumerState<QuestionBanksScreen> {
  final _searchController = TextEditingController();
  String? _openingId;

  static const List<String> _departments = [
    'All',
    'Computer Science & Engineering',
    'Artificial Intelligence (CSE AI)',
    'Chemical Engineering',
    'Civil Engineering',
  ];

  static const List<String> _schemes = [
    'All',
    '2024 Scheme',
    '2023 Scheme',
  ];

  static const List<String> _semesters = [
    'All',
    'Semester 1',
    'Semester 2',
    'Semester 3',
    'Semester 4',
    'Semester 5',
    'Semester 6',
    'Semester 7',
    'Semester 8',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleOpenPdf(QuestionBankModel item) async {
    if (_openingId != null) return;
    setState(() => _openingId = item.id);

    try {
      await ref.read(questionBankRepositoryProvider).openQuestionBank(item);
      if (mounted) {
        setState(() => _openingId = null);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _openingId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(
              'Unable to open PDF (${item.courseCode}): ${e.toString().replaceAll('Exception:', '').trim()}',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUser = ref.watch(authProvider).value;
    final selectedDept = ref.watch(qbDepartmentFilterProvider);
    final selectedScheme = ref.watch(qbSchemeFilterProvider);
    final selectedSem = ref.watch(qbSemesterFilterProvider);
    final listAsync = ref.watch(questionBanksListProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'TKMCE Question Banks',
              style: AppTypography.titleLarge(
                isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
            ),
            Text(
              '2023 & 2024 Schemes • Module I–V & Model Papers',
              style: AppTypography.labelSmall(
                isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Catalog',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(questionBanksListProvider),
          ),
        ],
      ),
      body: SafeArea(
        child: currentUser == null
            ? const Center(
                child: EmptyStateView(
                  icon: Icons.lock_outline_rounded,
                  title: 'TKMCE Sign-In Required',
                  message:
                      'Sign in with your verified TKMCE student account to access department question banks.',
                ),
              )
            : Column(
                children: [
                  // Search Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) {
                        ref.read(qbSearchProvider.notifier).state = val;
                      },
                      decoration: InputDecoration(
                        hintText: 'Search course code or subject (e.g. 24CST, Calculus)...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  ref.read(qbSearchProvider.notifier).state = '';
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),

                  // Department Filter Chips
                  _FilterChipRow(
                    items: _departments,
                    selected: selectedDept,
                    onSelected: (v) => ref.read(qbDepartmentFilterProvider.notifier).state = v,
                    accent: AppColors.primaryAccent,
                  ),

                  // Scheme & Semester Filters
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: _DropdownPill(
                            value: selectedScheme,
                            items: _schemes,
                            onChanged: (val) {
                              if (val != null) {
                                ref.read(qbSchemeFilterProvider.notifier).state = val;
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _DropdownPill(
                            value: selectedSem,
                            items: _semesters,
                            onChanged: (val) {
                              if (val != null) {
                                ref.read(qbSemesterFilterProvider.notifier).state = val;
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Results List
                  Expanded(
                    child: listAsync.when(
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (err, _) => Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: EmptyStateView(
                            icon: Icons.cloud_off_rounded,
                            title: 'Could Not Load Question Banks',
                            message: err.toString().replaceAll('Exception:', '').trim(),
                          ),
                        ),
                      ),
                      data: (items) {
                        if (items.isEmpty) {
                          return const EmptyStateView(
                            icon: Icons.menu_book_outlined,
                            title: 'No Matching Question Banks',
                            message: 'Try clearing a filter or searching with another course code.',
                          );
                        }

                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            final isOpening = _openingId == item.id;
                            return _QuestionBankCard(
                              item: item,
                              isOpening: isOpening,
                              onTap: () => _handleOpenPdf(item),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _FilterChipRow extends StatelessWidget {
  final List<String> items;
  final String selected;
  final ValueChanged<String> onSelected;
  final Color accent;

  const _FilterChipRow({
    required this.items,
    required this.selected,
    required this.onSelected,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = items[index];
          final isSel = item == selected;
          return ChoiceChip(
            label: Text(
              item,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                color: isSel
                    ? Colors.white
                    : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
              ),
            ),
            selected: isSel,
            selectedColor: accent,
            backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
            onSelected: (_) => onSelected(item),
          );
        },
      ),
    );
  }
}

class _DropdownPill extends StatelessWidget {
  final String value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  const _DropdownPill({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          style: AppTypography.bodySmall(
            isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ).copyWith(fontWeight: FontWeight.w600),
          items: items
              .map((e) => DropdownMenuItem<String>(value: e, child: Text(e, overflow: TextOverflow.ellipsis)))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _QuestionBankCard extends StatelessWidget {
  final QuestionBankModel item;
  final bool isOpening;
  final VoidCallback onTap;

  const _QuestionBankCard({
    required this.item,
    required this.isOpening,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.tkmPurple.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: isOpening
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.tkmPurple),
                      )
                    : const Icon(Icons.picture_as_pdf_rounded, color: AppColors.tkmPurple, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.accentTeal.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.courseCode,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppColors.accentTeal,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${item.semester} • ${item.scheme}',
                          style: AppTypography.labelSmall(
                            isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.courseName,
                      style: AppTypography.titleSmall(
                        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ).copyWith(fontWeight: FontWeight.w700),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${item.department} • ${item.formattedSize}',
                      style: AppTypography.labelSmall(
                        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.download_for_offline_outlined,
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
