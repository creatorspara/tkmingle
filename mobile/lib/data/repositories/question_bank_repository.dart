import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/question_bank_model.dart';

abstract class QuestionBankRepository {
  Future<List<QuestionBankModel>> getQuestionBanks({
    String? department,
    String? scheme,
    String? semester,
    String? search,
  });

  Future<bool> isCachedLocally(QuestionBankModel item);
  Future<String> downloadAndCachePdf(QuestionBankModel item);
  Future<void> openQuestionBank(QuestionBankModel item);
}

class SupabaseQuestionBankRepository implements QuestionBankRepository {
  static const String bucketName = 'question-banks';
  static const MethodChannel _channel = MethodChannel('com.tkmingle.app/updater');

  final SupabaseClient _client;

  SupabaseQuestionBankRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  @override
  Future<List<QuestionBankModel>> getQuestionBanks({
    String? department,
    String? scheme,
    String? semester,
    String? search,
  }) async {
    final user = _client.auth.currentUser ?? _client.auth.currentSession?.user;
    if (user == null) {
      throw Exception('Authentication required to access TKMCE Question Banks.');
    }

    var query = _client.from('question_banks').select();

    if (department != null && department != 'All') {
      query = query.eq('department', department);
    }
    if (scheme != null && scheme != 'All') {
      query = query.eq('scheme', scheme);
    }
    if (semester != null && semester != 'All') {
      query = query.eq('semester', semester);
    }
    if (search != null && search.trim().isNotEmpty) {
      final q = search.trim().replaceAll(',', ' ');
      query = query.or('course_code.ilike.%$q%,course_name.ilike.%$q%');
    }

    final res = await query
        .order('semester', ascending: true)
        .order('course_code', ascending: true)
        .limit(1000);

    return (res as List)
        .map((row) => QuestionBankModel.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<File> _getCacheFile(QuestionBankModel item) async {
    final dir = await getTemporaryDirectory();
    final qbDir = Directory('${dir.path}/question_banks');
    if (!await qbDir.exists()) {
      await qbDir.create(recursive: true);
    }
    return File('${qbDir.path}/${item.safeCacheFileName}');
  }

  @override
  Future<bool> isCachedLocally(QuestionBankModel item) async {
    try {
      final file = await _getCacheFile(item);
      return await file.exists() && await file.length() > 0;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> downloadAndCachePdf(QuestionBankModel item) async {
    final user = _client.auth.currentUser ?? _client.auth.currentSession?.user;
    if (user == null) {
      throw Exception('Please sign in with your TKMCE account to download PDFs.');
    }

    final file = await _getCacheFile(item);
    if (await file.exists() && await file.length() > 0) {
      return file.path;
    }

    final bytes = await _client.storage.from(bucketName).download(item.storagePath);
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  @override
  Future<void> openQuestionBank(QuestionBankModel item) async {
    try {
      final path = await downloadAndCachePdf(item);
      await _channel.invokeMethod('openPdf', {'filePath': path});
    } on PlatformException {
      // Fallback to authenticated short-lived signed URL in browser/PDF handler
      final signedUrl = await _client.storage
          .from(bucketName)
          .createSignedUrl(item.storagePath, 300);
      await _channel.invokeMethod('openUrl', {'url': signedUrl});
    }
  }
}

class LocalQuestionBankRepository implements QuestionBankRepository {
  final List<QuestionBankModel> _items = [
    QuestionBankModel(
      id: 'qb_1',
      department: 'Computer Science & Engineering',
      scheme: '2024 Scheme',
      semester: 'Semester 1',
      courseCode: '24MAT101',
      courseName: 'Calculus and Linear Algebra',
      fileName: '24MAT101_CALCULUS_and_LINEAR_ALGEBRA_Question_Bank.pdf',
      storagePath: 'Computer_Science_and_Engineering/2024_Scheme/Semester_1/24MAT101_CALCULUS_and_LINEAR_ALGEBRA_Question_Bank.pdf',
      sizeBytes: 17038,
      createdAt: DateTime(2026, 12, 8),
    ),
    QuestionBankModel(
      id: 'qb_2',
      department: 'Artificial Intelligence (CSE AI)',
      scheme: '2024 Scheme',
      semester: 'Semester 1',
      courseCode: '24AIT105',
      courseName: 'Introduction to Artificial Intelligence',
      fileName: '24AIT105_Introduction_to_Artificial_Intelligence_Question_Bank.pdf',
      storagePath: 'Artificial_Intelligence_CSE_AI/2024_Scheme/Semester_1/24AIT105_Introduction_to_Artificial_Intelligence_Question_Bank.pdf',
      sizeBytes: 13662,
      createdAt: DateTime(2026, 12, 8),
    ),
    QuestionBankModel(
      id: 'qb_3',
      department: 'Civil Engineering',
      scheme: '2023 Scheme',
      semester: 'Semester 3',
      courseCode: '23CET301',
      courseName: 'Mechanics of Solids',
      fileName: '23CET301_Mechanics_of_Solids_Question_Bank.pdf',
      storagePath: 'Civil_Engineering/2023_Scheme/Semester_3/23CET301_Mechanics_of_Solids_Question_Bank.pdf',
      sizeBytes: 15240,
      createdAt: DateTime(2026, 12, 8),
    ),
  ];

  @override
  Future<List<QuestionBankModel>> getQuestionBanks({
    String? department,
    String? scheme,
    String? semester,
    String? search,
  }) async {
    return _items.where((item) {
      if (department != null && department != 'All' && item.department != department) {
        return false;
      }
      if (scheme != null && scheme != 'All' && item.scheme != scheme) {
        return false;
      }
      if (semester != null && semester != 'All' && item.semester != semester) {
        return false;
      }
      if (search != null && search.trim().isNotEmpty) {
        final q = search.trim().toLowerCase();
        if (!item.courseCode.toLowerCase().contains(q) &&
            !item.courseName.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  @override
  Future<bool> isCachedLocally(QuestionBankModel item) async => false;

  @override
  Future<String> downloadAndCachePdf(QuestionBankModel item) async => item.storagePath;

  @override
  Future<void> openQuestionBank(QuestionBankModel item) async {}
}
