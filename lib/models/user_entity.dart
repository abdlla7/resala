import 'package:equatable/equatable.dart';

class UserEntity extends Equatable {
  const UserEntity({
    required this.uid,
    this.email,
    this.photoUrl,
    required this.fullName,
    required this.studentPhone,
    required this.parentPhone,
    required this.academicGrade,
    this.isProfileComplete = false,
    this.subscriptionActive = false,
    this.subscriptionStartDate,
    this.subscriptionEndDate,
  });

  final String uid;
  final String? email;
  final String? photoUrl;
  final String fullName;
  final String studentPhone;
  final String parentPhone;
  final String academicGrade;
  final bool isProfileComplete;
  final bool subscriptionActive;
  final DateTime? subscriptionStartDate;
  final DateTime? subscriptionEndDate;

  bool get hasActiveSubscription {
    final endDate = subscriptionEndDate;
    return endDate != null && endDate.isAfter(DateTime.now());
  }

  int get remainingDays {
    final endDate = subscriptionEndDate;
    final now = DateTime.now();
    if (endDate == null || !endDate.isAfter(now)) return 0;
    return endDate.difference(now).inDays;
  }

  factory UserEntity.fromFirestore(Map<String, dynamic> data, String uid) {
    return UserEntity(
      uid: uid,
      email: data['email'] as String?,
      photoUrl: data['photo_url'] as String?,
      fullName: data['full_name'] as String? ?? '',
      studentPhone: data['student_phone'] as String? ?? '',
      parentPhone: data['parent_phone'] as String? ?? '',
      academicGrade: data['academic_grade'] as String? ?? '',
      isProfileComplete: data['is_profile_complete'] as bool? ?? false,
      subscriptionActive: data['subscription_active'] as bool? ?? false,
      subscriptionStartDate: _parseDate(data['subscription_start_date']),
      subscriptionEndDate: _parseDate(data['subscription_end_date']),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'email': email,
    'photo_url': photoUrl,
    'full_name': fullName,
    'student_phone': studentPhone,
    'parent_phone': parentPhone,
    'academic_grade': academicGrade,
    'is_profile_complete': isProfileComplete,
    'subscription_active': subscriptionActive,
  };

  UserEntity copyWith({
    String? uid,
    String? email,
    String? photoUrl,
    String? fullName,
    String? studentPhone,
    String? parentPhone,
    String? academicGrade,
    bool? isProfileComplete,
    bool? subscriptionActive,
    DateTime? subscriptionStartDate,
    DateTime? subscriptionEndDate,
  }) {
    return UserEntity(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      fullName: fullName ?? this.fullName,
      studentPhone: studentPhone ?? this.studentPhone,
      parentPhone: parentPhone ?? this.parentPhone,
      academicGrade: academicGrade ?? this.academicGrade,
      isProfileComplete: isProfileComplete ?? this.isProfileComplete,
      subscriptionActive: subscriptionActive ?? this.subscriptionActive,
      subscriptionStartDate:
          subscriptionStartDate ?? this.subscriptionStartDate,
      subscriptionEndDate: subscriptionEndDate ?? this.subscriptionEndDate,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is DateTime) return value;
    if (value == null) return null;
    try {
      // Firestore timestamps expose toDate; keeping it dynamic isolates the SDK.
      // ignore: avoid_dynamic_calls
      return (value as dynamic).toDate() as DateTime;
    } catch (_) {
      return null;
    }
  }

  @override
  List<Object?> get props => [
    uid,
    email,
    photoUrl,
    fullName,
    studentPhone,
    parentPhone,
    academicGrade,
    isProfileComplete,
    subscriptionActive,
    subscriptionStartDate,
    subscriptionEndDate,
  ];
}
