import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/student_entity.dart';
import '../models/user_entity.dart';
import '../repositories/subscription_repository.dart';
import '../repositories/user_repository.dart';

class FirestoreService implements UserRepository, SubscriptionRepository {
  FirestoreService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const _users = 'users';
  static const _codes = 'codes';
  static const _students = 'students';

  @override
  Future<UserEntity?> getRegisteredUser(String uid, {String? email}) async {
    final (student, user) = await (
      _getStudentByUid(uid),
      _getUserDocument(uid),
    ).wait;

    if (student != null) {
      if (user == null) {
        await _saveUserProfile(uid: uid, student: student, email: email);
        return _userFromStudent(student: student, uid: uid, email: email);
      }
      if (!user.isProfileComplete) {
        await _saveUserProfile(
          uid: uid,
          student: student,
          email: user.email ?? email,
          parentPhone: user.parentPhone,
        );
        return user.copyWith(
          fullName: student.name,
          studentPhone: student.phone,
          academicGrade: student.grade,
          isProfileComplete: true,
        );
      }
      return user;
    }

    if (user != null && user.isProfileComplete) return user;
    return null;
  }

  @override
  Future<List<StudentEntity>> getStudentsByPhone(String phone) async {
    final snapshot = await _db
        .collection(_students)
        .where('phone', isEqualTo: phone)
        .get();
    return snapshot.docs
        .map((doc) => StudentEntity.fromMap(doc.data(), doc.id))
        .toList(growable: false);
  }

  @override
  Future<UserEntity> linkStudentToAccount({
    required StudentEntity student,
    required String uid,
    String? email,
  }) async {
    final studentRef = _db.collection(_students).doc(student.id);
    final userRef = _db.collection(_users).doc(uid);

    return _db.runTransaction((transaction) async {
      final userSnapshot = await transaction.get(userRef);
      final userData = userSnapshot.data();
      final existingUser = userData == null
          ? null
          : UserEntity.fromFirestore(userData, uid);
      final updatedUser =
          (existingUser ??
                  UserEntity(
                    uid: uid,
                    fullName: '',
                    studentPhone: '',
                    parentPhone: '',
                    academicGrade: '',
                  ))
              .copyWith(
                email: email ?? existingUser?.email,
                fullName: student.name,
                studentPhone: student.phone,
                academicGrade: student.grade,
                isProfileComplete: true,
              );

      transaction.update(studentRef, {
        'linked_uids': FieldValue.arrayUnion([uid]),
      });
      transaction.set(
        userRef,
        _profileData(
          student: student,
          email: updatedUser.email,
          parentPhone: updatedUser.parentPhone,
          includeCreatedAt: !userSnapshot.exists,
        ),
        SetOptions(merge: true),
      );
      return updatedUser;
    });
  }

  @override
  Future<UserEntity> createStudentProfile({
    required StudentEntity student,
    required String uid,
    String? email,
  }) async {
    final studentRef = _db.collection(_students).doc();
    final userRef = _db.collection(_users).doc(uid);
    final batch = _db.batch()
      ..set(studentRef, {
        ...student.toMap(),
        'linked_uids': [uid],
        'created_at': FieldValue.serverTimestamp(),
      })
      ..set(
        userRef,
        _profileData(student: student, email: email, includeCreatedAt: true),
      );
    await batch.commit();
    return _userFromStudent(student: student, uid: uid, email: email);
  }

  Future<StudentEntity?> _getStudentByUid(String uid) async {
    final snapshot = await _db
        .collection(_students)
        .where('linked_uids', arrayContains: uid)
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) return null;
    final doc = snapshot.docs.first;
    return StudentEntity.fromMap(doc.data(), doc.id);
  }

  Future<UserEntity?> _getUserDocument(String uid) async {
    final doc = await _db.collection(_users).doc(uid).get();
    final data = doc.data();
    if (!doc.exists || data == null) return null;
    return UserEntity.fromFirestore(data, uid);
  }

  Future<void> _saveUserProfile({
    required String uid,
    required StudentEntity student,
    String? email,
    String parentPhone = '',
  }) async {
    final ref = _db.collection(_users).doc(uid);
    final existing = await ref.get();
    await ref.set(
      _profileData(
        student: student,
        email: email,
        parentPhone: parentPhone,
        includeCreatedAt: !existing.exists,
      ),
      SetOptions(merge: true),
    );
  }

  Map<String, dynamic> _profileData({
    required StudentEntity student,
    required String? email,
    required bool includeCreatedAt,
    String parentPhone = '',
  }) {
    return {
      'full_name': student.name,
      'student_phone': student.phone,
      'parent_phone': parentPhone,
      'academic_grade': student.grade,
      'email': email,
      'is_profile_complete': true,
      if (includeCreatedAt) 'created_at': FieldValue.serverTimestamp(),
    };
  }

  UserEntity _userFromStudent({
    required StudentEntity student,
    required String uid,
    String? email,
  }) {
    return UserEntity(
      uid: uid,
      email: email,
      fullName: student.name,
      studentPhone: student.phone,
      parentPhone: '',
      academicGrade: student.grade,
      isProfileComplete: true,
    );
  }

  @override
  Future<UserEntity> redeemCode({
    required String uid,
    required String code,
  }) async {
    final codeRef = _db.collection(_codes).doc(code.trim().toUpperCase());
    final userRef = _db.collection(_users).doc(uid);
    late UserEntity updatedUser;

    await _db.runTransaction((transaction) async {
      final codeSnapshot = await transaction.get(codeRef);
      final userSnapshot = await transaction.get(userRef);
      final codeData = codeSnapshot.data();

      if (!codeSnapshot.exists || codeData == null) {
        throw const RedemptionException(RedemptionFailure.invalidCode);
      }
      if (codeData['is_redeemed'] as bool? ?? false) {
        throw const RedemptionException(RedemptionFailure.alreadyRedeemed);
      }

      final durationDays = (codeData['duration_days'] as num?)?.toInt() ?? 30;
      if (durationDays <= 0) {
        throw const RedemptionException(RedemptionFailure.invalidCode);
      }

      final now = DateTime.now();
      final userData = userSnapshot.data();
      final existingEnd = userData?['subscription_end_date'];
      final existingEndDate = switch (existingEnd) {
        Timestamp value => value.toDate(),
        DateTime value => value,
        _ => null,
      };
      final baseDate = existingEndDate != null && existingEndDate.isAfter(now)
          ? existingEndDate
          : now;
      final newEndDate = baseDate.add(Duration(days: durationDays));

      transaction.update(codeRef, {
        'is_redeemed': true,
        'redeemed_by': uid,
        'redeemed_at': FieldValue.serverTimestamp(),
      });
      transaction.set(userRef, {
        'subscription_active': true,
        'subscription_start_date': FieldValue.serverTimestamp(),
        'subscription_end_date': Timestamp.fromDate(newEndDate),
      }, SetOptions(merge: true));

      final currentUser = userData != null
          ? UserEntity.fromFirestore(userData, uid)
          : UserEntity(
              uid: uid,
              fullName: '',
              studentPhone: '',
              parentPhone: '',
              academicGrade: '',
            );
      updatedUser = currentUser.copyWith(
        subscriptionActive: true,
        subscriptionStartDate: now,
        subscriptionEndDate: newEndDate,
      );
    });

    return updatedUser;
  }
}
