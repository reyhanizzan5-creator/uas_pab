import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  SupabaseClient get _db => Supabase.instance.client;
  static const Duration _timeout = Duration(seconds: 20);

  Session? get currentSession => _db.auth.currentSession;
  User? get currentUser => _db.auth.currentUser;
  Stream<AuthState> get authChanges => _db.auth.onAuthStateChange;

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return _db.auth
        .signInWithPassword(email: email.trim(), password: password)
        .timeout(_timeout);
  }

  Future<AuthResponse> signUp({
    required String nama,
    required String email,
    required String password,
  }) {
    return _db.auth
        .signUp(
          email: email.trim(),
          password: password,
          emailRedirectTo: AppConfig.emailRedirectUrl,
          data: {'nama': nama.trim()},
        )
        .timeout(_timeout);
  }

  Future<void> resendConfirmation(String email) {
    return _db.auth
        .resend(
          type: OtpType.signup,
          email: email.trim(),
          emailRedirectTo: AppConfig.emailRedirectUrl,
        )
        .timeout(_timeout);
  }

  Future<void> resetSandi(String email) => _db.auth
      .resetPasswordForEmail(email.trim(),
          redirectTo: AppConfig.emailRedirectUrl)
      .timeout(_timeout);

  Future<void> ubahSandi(String sandi) => _db.auth
      .updateUser(UserAttributes(password: sandi))
      .timeout(_timeout);

  Future<void> signOut() async {
    await _db.auth.signOut();
  }
}
