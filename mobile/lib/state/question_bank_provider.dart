import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_constants.dart';
import '../data/models/question_bank_model.dart';
import '../data/repositories/question_bank_repository.dart';

final questionBankRepositoryProvider = Provider<QuestionBankRepository>((ref) {
  if (AppConstants.isSupabaseConfigured) {
    return SupabaseQuestionBankRepository();
  }
  return LocalQuestionBankRepository();
});

final qbDepartmentFilterProvider = StateProvider<String>((ref) => 'All');
final qbSchemeFilterProvider = StateProvider<String>((ref) => 'All');
final qbSemesterFilterProvider = StateProvider<String>((ref) => 'All');
final qbSearchProvider = StateProvider<String>((ref) => '');

final questionBanksListProvider = FutureProvider<List<QuestionBankModel>>((ref) async {
  final repo = ref.watch(questionBankRepositoryProvider);
  final dept = ref.watch(qbDepartmentFilterProvider);
  final scheme = ref.watch(qbSchemeFilterProvider);
  final sem = ref.watch(qbSemesterFilterProvider);
  final search = ref.watch(qbSearchProvider);

  return repo.getQuestionBanks(
    department: dept,
    scheme: scheme,
    semester: sem,
    search: search,
  );
});
