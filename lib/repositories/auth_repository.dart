abstract interface class AuthRepository {
  AuthSession? get currentSession;

  Future<AuthSession?> signInWithGoogle();

  Future<void> signOut();
}

class AuthSession {
  const AuthSession({required this.uid, this.email, this.photoUrl});

  final String uid;
  final String? email;
  final String? photoUrl;
}

class AuthenticationException implements Exception {
  const AuthenticationException(this.code);

  final String code;
}
