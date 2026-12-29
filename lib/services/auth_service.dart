import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';
import 'onesignal_service.dart';
import 'realtime_notification_service.dart';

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
    String? nikHash,
    String? nikLast4,
  }) {
    return _db.auth
        .signUp(
          email: email.trim(),
          password: password,
          emailRedirectTo: AppConfig.emailRedirectUrl,
          data: {
            'nama': nama.trim(),
            if (nikHash != null && nikHash.isNotEmpty) 'nik_hash': nikHash,
            if (nikLast4 != null && nikLast4.isNotEmpty) 'nik_last4': nikLast4,
          },
        )
        .timeout(_timeout);
  }

  /// Kirim ulang tautan konfirmasi email menggunakan URL redirect produksi/deep link.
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
    await RealtimeNotificationService.instance.stop();
    await OneSignalService.instance.logout();
    await _db.auth.signOut();
  }
}
