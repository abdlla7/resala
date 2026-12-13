import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../constants/app_strings.dart';
import '../../models/student_entity.dart';
import '../../models/user_entity.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/user_repository.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required AuthRepository authRepository,
    required UserRepository userRepository,
  }) : _authRepository = authRepository,
       _userRepository = userRepository,
       super(const AuthInitial()) {
    on<CheckAuthStatusRequested>(_onCheckAuthStatus);
    on<GoogleSignInRequested>(_onGoogleSignIn);
    on<PhoneSearchRequested>(_onPhoneSearch);
    on<ExistingStudentSelected>(_onSelectExistingStudent);
    on<NewStudentRequested>(_onNewStudentRequested);
    on<CompleteProfileSubmitted>(_onCompleteProfile);
    on<SignOutRequested>(_onSignOut);
  }

  final AuthRepository _authRepository;
  final UserRepository _userRepository;

  Future<void> _onCheckAuthStatus(
    CheckAuthStatusRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final session = _authRepository.currentSession;
      if (session == null) {
        emit(const Unauthenticated());
        return;
      }
      await _resolveUserState(session, emit);
    } catch (error, stackTrace) {
      _logError('checkAuthStatus', error, stackTrace);
      emit(const AuthFailure(AppStrings.errorOccurred));
    }
  }

  Future<void> _onGoogleSignIn(
    GoogleSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final session = await _authRepository.signInWithGoogle();
      if (session == null) {
        emit(const Unauthenticated());
        return;
      }
      await _resolveUserState(session, emit);
    } on AuthenticationException catch (error, stackTrace) {
      _logError('googleSignIn', error, stackTrace);
      emit(AuthFailure(_mapFirebaseError(error.code)));
    } catch (error, stackTrace) {
      _logError('googleSignIn', error, stackTrace);
      emit(const AuthFailure(AppStrings.errorOccurred));
    }
  }

  Future<void> _onPhoneSearch(
    PhoneSearchRequested event,
    Emitter<AuthState> emit,
  ) async {
    final currentState = state;
    if (currentState is! ProfileIncomplete) return;

    emit(const AuthLoading());
    try {
      final students = await _userRepository.getStudentsByPhone(event.phone);
      if (students.isEmpty) {
        emit(
          NewStudentFormReady(
            uid: currentState.uid,
            email: currentState.email,
            phone: event.phone,
          ),
        );
      } else {
        emit(
          SiblingChoiceNeeded(
            students: students,
            uid: currentState.uid,
            email: currentState.email,
            phone: event.phone,
          ),
        );
      }
    } catch (error, stackTrace) {
      _logError('phoneSearch', error, stackTrace);
      emit(const AuthFailure(AppStrings.errorOccurred));
      emit(currentState);
    }
  }

  Future<void> _onSelectExistingStudent(
    ExistingStudentSelected event,
    Emitter<AuthState> emit,
  ) async {
    final currentState = state;
    if (currentState is! SiblingChoiceNeeded) return;

    final matches = currentState.students.where(
      (student) => student.id == event.docId,
    );
    if (matches.isEmpty) {
      emit(const AuthFailure(AppStrings.errorOccurred));
      emit(currentState);
      return;
    }

    emit(const AuthLoading());
    try {
      final user = await _userRepository.linkStudentToAccount(
        student: matches.first,
        uid: currentState.uid,
        email: currentState.email,
      );
      emit(Authenticated(_withSessionPhoto(user)));
    } catch (error, stackTrace) {
      _logError('selectExistingStudent', error, stackTrace);
      emit(const AuthFailure(AppStrings.errorOccurred));
      emit(currentState);
    }
  }

  void _onNewStudentRequested(
    NewStudentRequested event,
    Emitter<AuthState> emit,
  ) {
    final currentState = state;
    if (currentState is! SiblingChoiceNeeded) return;
    emit(
      NewStudentFormReady(
        uid: currentState.uid,
        email: currentState.email,
        phone: event.phone,
      ),
    );
  }

  Future<void> _onCompleteProfile(
    CompleteProfileSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    final currentState = state;
    if (currentState is! NewStudentFormReady) return;

    emit(const AuthLoading());
    try {
      final user = await _userRepository.createStudentProfile(
        student: StudentEntity(
          id: '',
          name: event.name,
          phone: event.phone,
          grade: event.grade,
          centerName: event.centerName,
        ),
        uid: currentState.uid,
        email: currentState.email,
      );
      emit(Authenticated(_withSessionPhoto(user)));
    } catch (error, stackTrace) {
      _logError('completeProfile', error, stackTrace);
      emit(const AuthFailure(AppStrings.errorOccurred));
      emit(currentState);
    }
  }

  Future<void> _onSignOut(
    SignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    final previousState = state;
    emit(const AuthLoading());
    try {
      await _authRepository.signOut();
      emit(const Unauthenticated());
    } catch (error, stackTrace) {
      _logError('signOut', error, stackTrace);
      emit(const AuthFailure(AppStrings.errorOccurred));
      emit(previousState);
    }
  }

  Future<void> _resolveUserState(
    AuthSession session,
    Emitter<AuthState> emit,
  ) async {
    final user = await _userRepository.getRegisteredUser(
      session.uid,
      email: session.email,
    );
    if (user == null) {
      emit(ProfileIncomplete(uid: session.uid, email: session.email));
      return;
    }
    emit(Authenticated(user.copyWith(photoUrl: session.photoUrl)));
  }

  UserEntity _withSessionPhoto(UserEntity user) {
    return user.copyWith(photoUrl: _authRepository.currentSession?.photoUrl);
  }

  void _logError(String operation, Object error, StackTrace stackTrace) {
    debugPrint('[AuthBloc] $operation failed: $error\n$stackTrace');
  }

  String _mapFirebaseError(String code) {
    return switch (code) {
      'account-exists-with-different-credential' =>
        AppStrings.accountExistsDifferentCredential,
      'network-request-failed' => AppStrings.networkError,
      _ => AppStrings.errorOccurred,
    };
  }
}
