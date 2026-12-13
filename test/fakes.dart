import 'package:resala/models/student_entity.dart';
import 'package:resala/models/user_entity.dart';
import 'package:resala/repositories/auth_repository.dart';
import 'package:resala/repositories/subscription_repository.dart';
import 'package:resala/repositories/user_repository.dart';

UserEntity testUser({
  String uid = 'uid',
  String? email = 'student@example.com',
  String? photoUrl,
  String fullName = 'Test Student',
  bool isProfileComplete = true,
  bool subscriptionActive = false,
  DateTime? subscriptionEndDate,
}) {
  return UserEntity(
    uid: uid,
    email: email,
    photoUrl: photoUrl,
    fullName: fullName,
    studentPhone: '01000000000',
    parentPhone: '',
    academicGrade: '3rd_prep',
    isProfileComplete: isProfileComplete,
    subscriptionActive: subscriptionActive,
    subscriptionEndDate: subscriptionEndDate,
  );
}

const testStudent = StudentEntity(
  id: 'student-id',
  name: 'Test Student',
  phone: '01000000000',
  grade: '3rd_prep',
  centerName: 'Test Center',
);

class FakeAuthRepository implements AuthRepository {
  @override
  AuthSession? currentSession;

  AuthSession? signInResult;
  Object? signInError;
  Object? signOutError;
  int signOutCalls = 0;

  @override
  Future<AuthSession?> signInWithGoogle() async {
    if (signInError != null) throw signInError!;
    return signInResult;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    if (signOutError != null) throw signOutError!;
    currentSession = null;
  }
}

class FakeUserRepository implements UserRepository {
  UserEntity? registeredUser;
  List<StudentEntity> students = const [];
  Object? error;
  int linkCalls = 0;
  int createCalls = 0;
  StudentEntity? linkedStudent;
  StudentEntity? createdStudent;
  String? lastEmail;

  @override
  Future<UserEntity?> getRegisteredUser(String uid, {String? email}) async {
    if (error != null) throw error!;
    return registeredUser;
  }

  @override
  Future<List<StudentEntity>> getStudentsByPhone(String phone) async {
    if (error != null) throw error!;
    return students;
  }

  @override
  Future<UserEntity> linkStudentToAccount({
    required StudentEntity student,
    required String uid,
    String? email,
  }) async {
    if (error != null) throw error!;
    linkCalls++;
    linkedStudent = student;
    lastEmail = email;
    return testUser(uid: uid, email: email, fullName: student.name);
  }

  @override
  Future<UserEntity> createStudentProfile({
    required StudentEntity student,
    required String uid,
    String? email,
  }) async {
    if (error != null) throw error!;
    createCalls++;
    createdStudent = student;
    lastEmail = email;
    return testUser(uid: uid, email: email, fullName: student.name);
  }
}

class FakeSubscriptionRepository implements SubscriptionRepository {
  UserEntity? updatedUser;
  Object? error;
  String? lastCode;

  @override
  Future<UserEntity> redeemCode({
    required String uid,
    required String code,
  }) async {
    lastCode = code;
    if (error != null) throw error!;
    return updatedUser ??
        testUser(
          uid: uid,
          subscriptionActive: true,
          subscriptionEndDate: DateTime.now().add(const Duration(days: 30)),
        );
  }
}
