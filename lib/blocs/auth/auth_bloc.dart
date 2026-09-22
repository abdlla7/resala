import 'package:equatable/equatable.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../models/student_entity.dart';
import '../../models/user_entity.dart';
import '../../services/firestore_service.dart';
import '../../constants/app_strings.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
    FirestoreService? firestoreService,
  })  : _auth = firebaseAuth ?? FirebaseAuth.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn(),
        _firestoreService = firestoreService ?? FirestoreService(),
        super(const AuthInitial()) {
    on<CheckAuthStatusRequested>(_onCheckAuthStatus);
    on<GoogleSignInRequested>(_onGoogleSignIn);
    on<PhoneSearchRequested>(_onPhoneSearch);
    on<ExistingStudentSelected>(_onSelectExistingStudent);
    on<NewStudentRequested>(_onNewStudentRequested);
    on<CompleteProfileSubmitted>(_onCompleteProfile);
    on<SignOutRequested>(_onSignOut);
  }

  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;
  final FirestoreService _firestoreService;

  // ────────────────────────────────────────────────────────────────────────
  // Handlers
  // ────────────────────────────────────────────────────────────────────────

  /// Cold-start: checks whether Firebase still has a session and resolves the
  /// user's registration status.
  Future<void> _onCheckAuthStatus(
    CheckAuthStatusRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final firebaseUser = _auth.currentUser;
      if (firebaseUser == null) {
        emit(const Unauthenticated());
        return;
      }
      await _resolveUserState(firebaseUser, emit);
    } catch (e, st) {
      debugPrint('[AuthBloc] _onCheckAuthStatus error: $e\n$st');
      emit(const AuthFailure(AppStrings.errorOccurred));
    }
  }

  /// Runs the full Google OAuth flow, then resolves the user's registration.
  Future<void> _onGoogleSignIn(
    GoogleSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final googleAccount = await _googleSignIn.signIn();
      if (googleAccount == null) {
        // User dismissed the account picker.
        emit(const Unauthenticated());
        return;
      }

      final googleAuth = await googleAccount.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      final firebaseUser = userCredential.user;

      if (firebaseUser == null) {
        emit(const AuthFailure(AppStrings.googleSignInFailed));
        return;
      }

      await _resolveUserState(firebaseUser, emit);
    } on FirebaseAuthException catch (e, st) {
      debugPrint('[AuthBloc] _onGoogleSignIn FirebaseAuthException: $e\n$st');
      emit(AuthFailure(_mapFirebaseError(e.code)));
    } catch (e, st) {
      debugPrint('[AuthBloc] _onGoogleSignIn error: $e\n$st');
      emit(const AuthFailure(AppStrings.errorOccurred));
    }
  }

  // ── Complete-profile flow ─────────────────────────────────────────────────

  /// Phase 1 → searches `/students` by phone number.
  ///
  /// Transitions:
  /// - Results found → [SiblingChoiceNeeded] (Phase 2)
  /// - No results   → [NewStudentFormReady]  (Phase 3)
  /// - Error        → [AuthFailure] then restores [ProfileIncomplete]
  Future<void> _onPhoneSearch(
    PhoneSearchRequested event,
    Emitter<AuthState> emit,
  ) async {
    final currentState = state;
    if (currentState is! ProfileIncomplete) return;

    final uid = currentState.uid;
    final email = currentState.email;

    emit(const AuthLoading());
    try {
      final students =
          await _firestoreService.getStudentsByPhone(event.phone);

      if (students.isEmpty) {
        emit(NewStudentFormReady(uid: uid, email: email, phone: event.phone));
      } else {
        emit(SiblingChoiceNeeded(
          students: students,
          uid: uid,
          email: email,
          phone: event.phone,
        ));
      }
    } catch (e, st) {
      debugPrint('[AuthBloc] _onPhoneSearch error: $e\n$st');
      // Show error snackbar via listener, then restore Phase 1.
      emit(const AuthFailure(AppStrings.errorOccurred));
      emit(ProfileIncomplete(uid: uid, email: email));
    }
  }

  /// Phase 2 → links the current Google UID to an existing student document.
  ///
  /// Uses `FieldValue.arrayUnion` — idempotent if called twice.
  Future<void> _onSelectExistingStudent(
    ExistingStudentSelected event,
    Emitter<AuthState> emit,
  ) async {
    final currentState = state;
    if (currentState is! SiblingChoiceNeeded) return;

    final uid = currentState.uid;
    final email = currentState.email;

    emit(const AuthLoading());
    try {
      // 1. Link UID → student doc.
      await _firestoreService.linkUidToStudent(event.docId, uid);

      // 2. Find the chosen student entity from the already-loaded list.
      final student = currentState.students.firstWhere(
        (s) => s.id == event.docId,
        orElse: () => const StudentEntity(
          id: '',
          name: '',
          phone: '',
          grade: '',
          centerName: '',
        ),
      );

      // 3. Ensure /users/{uid} exists for the subscription system.
      final userDoc = await _firestoreService.getUserDocument(uid);
      if (userDoc == null) {
        await _firestoreService.saveUserProfile(
          uid: uid,
          fullName: student.name,
          studentPhone: student.phone,
          academicGrade: student.grade,
          email: email,
        );
      }

      // 4. Load the authoritative UserEntity and authenticate.
      final entity = await _firestoreService.getUserDocument(uid) ??
          UserEntity(
            uid: uid,
            email: email,
            fullName: student.name,
            studentPhone: student.phone,
            parentPhone: '',
            academicGrade: student.grade,
            isProfileComplete: true,
          );

      emit(Authenticated(entity));
    } catch (e, st) {
      debugPrint('[AuthBloc] _onSelectExistingStudent error: $e\n$st');
      emit(const AuthFailure(AppStrings.errorOccurred));
      emit(currentState); // restore sibling picker
    }
  }

  /// Phase 2 → user pressed "أنا طالب جديد": advance to Phase 3.
  Future<void> _onNewStudentRequested(
    NewStudentRequested event,
    Emitter<AuthState> emit,
  ) async {
    final currentState = state;
    if (currentState is! SiblingChoiceNeeded) return;

    emit(NewStudentFormReady(
      uid: currentState.uid,
      email: currentState.email,
      phone: event.phone,
    ));
  }

  /// Phase 3 → creates a new student document and seeds `/users/{uid}`.
  Future<void> _onCompleteProfile(
    CompleteProfileSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    final currentState = state;
    if (currentState is! NewStudentFormReady) return;

    final uid = currentState.uid;
    final email = currentState.email;

    emit(const AuthLoading());
    try {
      // 1. Create /students/{auto-id} with uid in linked_uids.
      final student = StudentEntity(
        id: '',
        name: event.name,
        phone: event.phone,
        grade: event.grade,
        centerName: event.centerName,
      );
      await _firestoreService.createStudentAndLinkUid(student, uid);

      // 2. Seed /users/{uid} so the subscription system can resolve the user.
      await _firestoreService.saveUserProfile(
        uid: uid,
        fullName: event.name,
        studentPhone: event.phone,
        academicGrade: event.grade,
        email: email,
      );

      // 3. Build the UserEntity and emit Authenticated.
      final entity = await _firestoreService.getUserDocument(uid) ??
          UserEntity(
            uid: uid,
            email: email,
            fullName: event.name,
            studentPhone: event.phone,
            parentPhone: '',
            academicGrade: event.grade,
            isProfileComplete: true,
          );

      emit(Authenticated(entity));
    } catch (e, st) {
      debugPrint('[AuthBloc] _onCompleteProfile error: $e\n$st');
      emit(const AuthFailure(AppStrings.errorOccurred));
      emit(currentState); // restore form
    }
  }

  /// Signs out from both Google and Firebase.
  Future<void> _onSignOut(
    SignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      await _googleSignIn.signOut();
      await _auth.signOut();
      emit(const Unauthenticated());
    } catch (e, st) {
      debugPrint('[AuthBloc] _onSignOut error: $e\n$st');
      emit(const AuthFailure(AppStrings.errorOccurred));
    }
  }

  // ────────────────────────────────────────────────────────────────────────
  // Private helpers
  // ────────────────────────────────────────────────────────────────────────

  /// Central post-sign-in resolver.
  ///
  /// Resolution order:
  /// 1. `/students` arrayContains query → found → seed `/users/{uid}` if
  ///    needed → [Authenticated].
  /// 2. Legacy `/users/{uid}` doc (backward compat for existing users) →
  ///    found and complete → [Authenticated].
  /// 3. Nothing found → [ProfileIncomplete].
  Future<void> _resolveUserState(
    User firebaseUser,
    Emitter<AuthState> emit,
  ) async {
    final uid = firebaseUser.uid;
    final email = firebaseUser.email;

    // ── 1. New model: look up /students by linked_uid ─────────────────────
    final student = await _firestoreService.getUserByUid(uid);

    if (student != null) {
      // Ensure /users/{uid} exists (for subscription cubit).
      var userDoc = await _firestoreService.getUserDocument(uid);
      if (userDoc == null) {
        await _firestoreService.saveUserProfile(
          uid: uid,
          fullName: student.name,
          studentPhone: student.phone,
          academicGrade: student.grade,
          email: email,
        );
        userDoc = await _firestoreService.getUserDocument(uid);
      }

      final entity = userDoc ??
          UserEntity(
            uid: uid,
            email: email,
            fullName: student.name,
            studentPhone: student.phone,
            parentPhone: '',
            academicGrade: student.grade,
            isProfileComplete: true,
          );

      emit(Authenticated(entity));
      return;
    }

    // ── 2. Legacy model: check /users/{uid} directly ──────────────────────
    final userDoc = await _firestoreService.getUserDocument(uid);
    if (userDoc != null && userDoc.isProfileComplete) {
      emit(Authenticated(userDoc));
      return;
    }

    // ── 3. No record → prompt profile completion ──────────────────────────
    emit(ProfileIncomplete(uid: uid, email: email));
  }

  String _mapFirebaseError(String code) {
    switch (code) {
      case 'account-exists-with-different-credential':
        return AppStrings.accountExistsDifferentCredential;
      case 'network-request-failed':
        return AppStrings.networkError;
      default:
        return AppStrings.errorOccurred;
    }
  }
}
