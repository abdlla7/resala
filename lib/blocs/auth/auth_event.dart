part of 'auth_bloc.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

/// Emitted on cold-start to check the persisted Firebase session.
class CheckAuthStatusRequested extends AuthEvent {
  const CheckAuthStatusRequested();
}

/// Triggers the Google OAuth flow from the Welcome screen.
class GoogleSignInRequested extends AuthEvent {
  const GoogleSignInRequested();
}

// ── Complete-profile flow ─────────────────────────────────────────────────────

/// Phase 1 → searches `/students` for documents matching [phone].
///
/// Emits [SiblingChoiceNeeded] when matches are found, or
/// [NewStudentFormReady] when the phone is unrecognised.
class PhoneSearchRequested extends AuthEvent {
  const PhoneSearchRequested({required this.phone});

  final String phone;

  @override
  List<Object?> get props => [phone];
}

/// Phase 2 → the user chose an existing student card.
///
/// Links the current Google UID to [docId] via `FieldValue.arrayUnion`.
class ExistingStudentSelected extends AuthEvent {
  const ExistingStudentSelected({required this.docId});

  final String docId;

  @override
  List<Object?> get props => [docId];
}

/// Phase 2 → the user pressed "أنا طالب جديد" from the sibling picker.
///
/// Advances from [SiblingChoiceNeeded] → [NewStudentFormReady].
class NewStudentRequested extends AuthEvent {
  const NewStudentRequested({required this.phone});

  final String phone;

  @override
  List<Object?> get props => [phone];
}

/// Phase 3 → the user submitted the new-student form.
///
/// Creates a document in `/students` and seeds `/users/{uid}`.
class CompleteProfileSubmitted extends AuthEvent {
  const CompleteProfileSubmitted({
    required this.name,
    required this.phone,
    required this.grade,
    required this.centerName,
  });

  /// الاسم الثلاثي.
  final String name;

  /// رقم الهاتف (pre-filled from Phase 1).
  final String phone;

  /// Grade key, e.g. `'1st_prep'`.
  final String grade;

  /// اسم السنتر.
  final String centerName;

  @override
  List<Object?> get props => [name, phone, grade, centerName];
}

/// Signs the user out of both Google and Firebase.
class SignOutRequested extends AuthEvent {
  const SignOutRequested();
}
