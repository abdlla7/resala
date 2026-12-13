import '../models/student_entity.dart';
import '../models/user_entity.dart';

abstract interface class UserRepository {
  Future<UserEntity?> getRegisteredUser(String uid, {String? email});

  Future<List<StudentEntity>> getStudentsByPhone(String phone);

  Future<UserEntity> linkStudentToAccount({
    required StudentEntity student,
    required String uid,
    String? email,
  });

  Future<UserEntity> createStudentProfile({
    required StudentEntity student,
    required String uid,
    String? email,
  });
}
