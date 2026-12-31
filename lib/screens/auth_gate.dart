import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/onesignal_service.dart';
import '../services/realtime_notification_service.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/common_widgets.dart';
import 'admin_home.dart';
import 'akun_screens.dart';
import 'agen_home.dart';
import 'email_verified_screen.dart';
import 'login_screen.dart';
import 'pelanggan_home.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _sub;
  bool _baruVerifikasiEmail = false;
  bool _pulihkanSandi = false;

  @override
  void initState() {
    super.initState();
    _sub = AuthService.instance.authChanges.listen((data) {
      if (!mounted) return;

      if (data.event == AuthChangeEvent.passwordRecovery) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        setState(() => _pulihkanSandi = true);
        return;
      }
      final user = data.session?.user;
      if (data.event == AuthChangeEvent.signedIn && user != null) {
        final confirmedAt = user.emailConfirmedAt;
        if (confirmedAt != null) {
          final parsed = DateTime.tryParse(confirmedAt);
          if (parsed != null &&
              DateTime.now().toUtc().difference(parsed.toUtc()).inMinutes < 2) {
            setState(() => _baruVerifikasiEmail = true);
            return;
          }
        }
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = AuthService.instance.currentSession;
    if (session == null) {
      _baruVerifikasiEmail = false;
      _pulihkanSandi = false;
      return const LoginScreen();
    }
    if (_pulihkanSandi) {
      return SandiBaruScreen(
          onSelesai: () => setState(() => _pulihkanSandi = false));
    }
    if (_baruVerifikasiEmail) {
      return EmailVerifiedScreen(
        onLanjut: () => setState(() => _baruVerifikasiEmail = false),
      );
    }
    return RoleRouter(
      key: ValueKey(session.user.id),
      userId: session.user.id,
    );
  }
}

class RoleRouter extends StatefulWidget {
  final String userId;
  const RoleRouter({super.key, required this.userId});

  @override
  State<RoleRouter> createState() => _RoleRouterState();
}

class _RoleRouterState extends State<RoleRouter> {
  late Future<AppUser> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<void> _initNotifications(AppUser user, String? pangkalanId) async {

    await OneSignalService.instance.login(user, pangkalanId: pangkalanId);
    if (user.isPelanggan) {
      try {
        final follows = await SupabaseService.instance.getFollows(user.id);
        await OneSignalService.instance.syncFollowedTags(follows);
      } catch (_) {}
    }

    await RealtimeNotificationService.instance.start(user);
  }

  Future<AppUser> _load() async {
    final svc = SupabaseService.instance;
    final user = await svc.fetchProfile(widget.userId);
    if (user == null) {
      throw Exception(
          'Profil pengguna tidak ditemukan. Pastikan trigger handle_new_user '
          'sudah dibuat di Supabase (jalankan schema.sql / migration_v4.sql).');
    }

    unawaited(svc.kadaluarsakanOtomatis());

    String? pangkalanId;
    if (user.isAgen) {
      try {
        final p = await svc.getPangkalanMilikku(user.id);
        pangkalanId = p?.id;
      } catch (_) {}
    }
    unawaited(_initNotifications(user, pangkalanId));
    return user;
  }

  @override
  void dispose() {
    unawaited(RealtimeNotificationService.instance.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppUser>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError || snap.data == null) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('SiGas'),
              actions: const [PlainLogoutButton()],
            ),
            body: ErrorState(
              message: friendlyError(snap.error ?? 'Gagal memuat profil'),
              onRetry: () => setState(() => _future = _load()),
            ),
          );
        }
        final user = snap.data!;
        switch (user.role) {
          case 'admin':
            return AdminHome(user: user);
          case 'agen':
            return AgenHome(user: user);
          default:
            return PelangganHome(user: user);
        }
      },
    );
  }
}

class PlainLogoutButton extends StatelessWidget {
  const PlainLogoutButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Keluar',
      icon: const Icon(Icons.logout_rounded),
      onPressed: () async {
        try {
          await AuthService.instance.signOut();
        } catch (e) {
          if (context.mounted) {
            showSnack(context, friendlyError(e), isError: true);
          }
        }
      },
    );
  }
}
