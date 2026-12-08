class QuestionBankModel {
  final String id;
  final String department;
  final String scheme;
  final String semester;
  final String courseCode;
  final String courseName;
  final String fileName;
  final String storagePath;
  final int sizeBytes;
  final DateTime createdAt;

  const QuestionBankModel({
    required this.id,
    required this.department,
    required this.scheme,
    required this.semester,
    required this.courseCode,
    required this.courseName,
    required this.fileName,
    required this.storagePath,
    this.sizeBytes = 0,
    required this.createdAt,
  });

  String get formattedSize {
    if (sizeBytes <= 0) return 'PDF';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String get safeCacheFileName {
    final clean = storagePath.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return clean.length > 140 ? clean.substring(clean.length - 140) : clean;
  }

  factory QuestionBankModel.fromJson(Map<String, dynamic> json) {
    return QuestionBankModel(
      id: (json['id'] ?? '').toString(),
      department: json['department'] as String? ?? 'General',
      scheme: json['scheme'] as String? ?? '2024 Scheme',
      semester: json['semester'] as String? ?? 'Semester 1',
      courseCode: json['course_code'] as String? ?? '',
      courseName: json['course_name'] as String? ?? '',
      fileName: json['file_name'] as String? ?? '',
      storagePath: json['storage_path'] as String? ?? '',
      sizeBytes: json['size_bytes'] as int? ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }
}
