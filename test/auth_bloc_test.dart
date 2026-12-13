import 'package:flutter_test/flutter_test.dart';
import 'package:resala/blocs/auth/auth_bloc.dart';
import 'package:resala/repositories/auth_repository.dart';

import 'fakes.dart';

Future<T> _nextState<T extends AuthState>(AuthBloc bloc) {
  return bloc.stream.where((state) => state is T).cast<T>().first;
}

void main() {
  late FakeAuthRepository authRepository;
  late FakeUserRepository userRepository;
  late AuthBloc bloc;

  setUp(() {
    authRepository = FakeAuthRepository();
    userRepository = FakeUserRepository();
    bloc = AuthBloc(
      authRepository: authRepository,
      userRepository: userRepository,
    );
  });

  tearDown(() => bloc.close());

  test('cold start without a session emits unauthenticated', () async {
    final states = expectLater(
      bloc.stream,
      emitsInOrder([isA<AuthLoading>(), isA<Unauthenticated>()]),
    );

    bloc.add(const CheckAuthStatusRequested());
    await states;
  });

  test('cancelled Google sign-in restores unauthenticated', () async {
    final states = expectLater(
      bloc.stream,
      emitsInOrder([isA<AuthLoading>(), isA<Unauthenticated>()]),
    );

    bloc.add(const GoogleSignInRequested());
    await states;
  });

  test('registered session restores profile and Google photo', () async {
    authRepository.currentSession = const AuthSession(
      uid: 'uid',
      email: 'student@example.com',
      photoUrl: 'https://example.com/photo.jpg',
    );
    userRepository.registeredUser = testUser();
    final authenticated = _nextState<Authenticated>(bloc);

    bloc.add(const CheckAuthStatusRequested());

    expect(
      (await authenticated).user.photoUrl,
      'https://example.com/photo.jpg',
    );
  });

  test('existing student flow links the selected profile', () async {
    authRepository.currentSession = const AuthSession(uid: 'uid');
    final incomplete = _nextState<ProfileIncomplete>(bloc);
    bloc.add(const CheckAuthStatusRequested());
    await incomplete;

    userRepository.students = const [testStudent];
    final siblings = _nextState<SiblingChoiceNeeded>(bloc);
    bloc.add(PhoneSearchRequested(phone: testStudent.phone));
    await siblings;

    final authenticated = _nextState<Authenticated>(bloc);
    bloc.add(ExistingStudentSelected(docId: testStudent.id));
    final state = await authenticated;

    expect(userRepository.linkCalls, 1);
    expect(userRepository.linkedStudent, testStudent);
    expect(state.user.fullName, testStudent.name);
    expect(state.user.isProfileComplete, isTrue);
  });

  test('new student flow creates one complete profile', () async {
    authRepository.currentSession = const AuthSession(uid: 'uid');
    final incomplete = _nextState<ProfileIncomplete>(bloc);
    bloc.add(const CheckAuthStatusRequested());
    await incomplete;

    final form = _nextState<NewStudentFormReady>(bloc);
    bloc.add(PhoneSearchRequested(phone: testStudent.phone));
    await form;

    final authenticated = _nextState<Authenticated>(bloc);
    bloc.add(
      CompleteProfileSubmitted(
        name: testStudent.name,
        phone: testStudent.phone,
        grade: testStudent.grade,
        centerName: testStudent.centerName,
      ),
    );
    await authenticated;

    expect(userRepository.createCalls, 1);
    expect(userRepository.createdStudent, testStudent.copyWith(id: ''));
    expect(userRepository.linkCalls, 0);
  });

  test('failed sign-out restores the authenticated state', () async {
    authRepository.currentSession = const AuthSession(uid: 'uid');
    userRepository.registeredUser = testUser();
    final signedIn = _nextState<Authenticated>(bloc);
    bloc.add(const CheckAuthStatusRequested());
    final previous = await signedIn;

    authRepository.signOutError = StateError('offline');
    final failure = _nextState<AuthFailure>(bloc);
    final restored = _nextState<Authenticated>(bloc);
    bloc.add(const SignOutRequested());

    await failure;
    expect((await restored).user, previous.user);
    expect(bloc.state, isA<Authenticated>());
    expect(authRepository.signOutCalls, 1);
  });
}
