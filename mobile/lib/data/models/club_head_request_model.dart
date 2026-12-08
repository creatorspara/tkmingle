class ClubHeadRequestModel {
  final String id;
  final String circleId;
  final String circleName;
  final String userId;
  final String userName;
  final String userDept;
  final String userRoll;
  final String reason;
  final String status; // 'pending' | 'approved' | 'rejected'
  final DateTime createdAt;
  final DateTime? reviewedAt;

  ClubHeadRequestModel({
    required this.id,
    required this.circleId,
    required this.circleName,
    required this.userId,
    required this.userName,
    this.userDept = 'TKMCE',
    this.userRoll = '',
    required this.reason,
    this.status = 'pending',
    DateTime? createdAt,
    this.reviewedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'circle_id': circleId,
      'circle_name': circleName,
      'user_id': userId,
      'user_name': userName,
      'user_dept': userDept,
      'user_roll': userRoll,
      'reason': reason,
      'status': status,
      'created_at': createdAt.toIso8601String(),
      'reviewed_at': reviewedAt?.toIso8601String(),
    };
  }

  factory ClubHeadRequestModel.fromJson(Map<String, dynamic> json) {
    return ClubHeadRequestModel(
      id: json['id'] as String? ?? '',
      circleId: json['circle_id'] as String? ?? '',
      circleName: json['circle_name'] as String? ?? 'Campus Club',
      userId: json['user_id'] as String? ?? '',
      userName: json['user_name'] as String? ?? 'Student',
      userDept: json['user_dept'] as String? ?? 'TKMCE',
      userRoll: json['user_roll'] as String? ?? '',
      reason: json['reason'] as String? ?? '',
      status: json['status'] as String? ?? 'pending',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.parse(json['reviewed_at'] as String)
          : null,
    );
  }
}
