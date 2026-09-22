part of 'auth_bloc.dart';

abstract class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

/// Before any auth check has been performed (app just launched).
class AuthInitial extends AuthState {
  const AuthInitial();
}

/// An async operation is in progress (sign-in, Firestore query, …).
class AuthLoading extends AuthState {
  const AuthLoading();
}

/// No authenticated user — show the Welcome screen.
class Unauthenticated extends AuthState {
  const Unauthenticated();
}

/// The user is authenticated with Firebase but has no student record yet.
///
/// Route to `/complete-profile` (Phase 1 — phone search).
class ProfileIncomplete extends AuthState {
  const ProfileIncomplete({required this.uid, this.email});

  final String uid;
  final String? email;

  @override
  List<Object?> get props => [uid, email];
}

/// Phone search returned one or more existing student documents.
///
/// Route to `/complete-profile` (Phase 2 — sibling picker).
class SiblingChoiceNeeded extends AuthState {
  const SiblingChoiceNeeded({
    required this.students,
    required this.uid,
    required this.phone,
    this.email,
  });

  final List<StudentEntity> students;
  final String uid;
  final String? email;

  /// The phone number typed in Phase 1, carried forward so Phase 3 can
  /// pre-fill the field without re-typing.
  final String phone;

  @override
  List<Object?> get props => [students, uid, email, phone];
}

/// Phone search returned no results, or the user pressed "أنا طالب جديد".
///
/// Route to `/complete-profile` (Phase 3 — new student form).
class NewStudentFormReady extends AuthState {
  const NewStudentFormReady({
    required this.uid,
    required this.phone,
    this.email,
  });

  final String uid;
  final String? email;

  /// Pre-filled phone number from Phase 1.
  final String phone;

  @override
  List<Object?> get props => [uid, email, phone];
}

/// The user is fully authenticated and their student record exists.
///
/// [user] is the `/users/{uid}` document (subscription-aware domain model).
class Authenticated extends AuthState {
  const Authenticated(this.user);

  final UserEntity user;

  @override
  List<Object?> get props => [user];
}

/// An error occurred during an auth operation.
class AuthFailure extends AuthState {
  const AuthFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
