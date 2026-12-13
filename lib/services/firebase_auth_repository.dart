import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../repositories/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
  }) : _auth = firebaseAuth ?? FirebaseAuth.instance,
       _googleSignIn = googleSignIn;

  final FirebaseAuth _auth;
  GoogleSignIn? _googleSignIn;

  GoogleSignIn get _google => _googleSignIn ??= GoogleSignIn();

  @override
  AuthSession? get currentSession => _sessionFrom(_auth.currentUser);

  @override
  Future<AuthSession?> signInWithGoogle() async {
    try {
      final account = await _google.signIn();
      if (account == null) return null;

      final authentication = await account.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: authentication.accessToken,
        idToken: authentication.idToken,
      );
      final credentialResult = await _auth.signInWithCredential(credential);
      return _sessionFrom(credentialResult.user);
    } on FirebaseAuthException catch (error) {
      throw AuthenticationException(error.code);
    }
  }

  @override
  Future<void> signOut() async {
    await Future.wait([_google.signOut(), _auth.signOut()]);
  }

  AuthSession? _sessionFrom(User? user) {
    if (user == null) return null;
    return AuthSession(
      uid: user.uid,
      email: user.email,
      photoUrl: user.photoURL,
    );
  }
}
