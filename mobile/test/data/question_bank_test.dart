import 'package:flutter_test/flutter_test.dart';
import 'package:tkmingle/data/models/question_bank_model.dart';
import 'package:tkmingle/data/repositories/question_bank_repository.dart';

void main() {
  group('Question Banks Repository & Model Tests', () {
    late LocalQuestionBankRepository repo;

    setUp(() {
      repo = LocalQuestionBankRepository();
    });

    test('Parses QuestionBankModel JSON and formats file sizes cleanly', () {
      final model = QuestionBankModel.fromJson({
        'id': 'uuid-1',
        'department': 'Computer Science & Engineering',
        'scheme': '2024 Scheme',
        'semester': 'Semester 3',
        'course_code': '24CST301',
        'course_name': 'Data Structures',
        'file_name': '24CST301_Data_Structures_Question_Bank.pdf',
        'storage_path': 'Computer_Science_and_Engineering/2024_Scheme/Semester_3/24CST301.pdf',
        'size_bytes': 15360,
        'created_at': '2026-12-08T12:00:00Z',
      });

      expect(model.courseCode, equals('24CST301'));
      expect(model.formattedSize, equals('15 KB'));
      expect(model.safeCacheFileName, endsWith('.pdf'));
    });

    test('Filters question banks by department, scheme, semester, and search query', () async {
      final cseItems = await repo.getQuestionBanks(
        department: 'Computer Science & Engineering',
      );
      expect(cseItems.length, equals(1));
      expect(cseItems.first.courseCode, equals('24MAT101'));

      final searchItems = await repo.getQuestionBanks(search: 'Artificial');
      expect(searchItems.length, equals(1));
      expect(searchItems.first.courseCode, equals('24AIT105'));

      final sem3Items = await repo.getQuestionBanks(
        scheme: '2023 Scheme',
        semester: 'Semester 3',
      );
      expect(sem3Items.length, equals(1));
      expect(sem3Items.first.courseCode, equals('23CET301'));
    });
  });
}
