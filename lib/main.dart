import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_config.dart';
import 'config/app_theme.dart';
import 'screens/auth_gate.dart';
import 'services/local_notification_service.dart';
import 'services/onesignal_service.dart';

Future<void> main() async {
  await runZonedGuarded<Future<void>>(() async {
    WidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('id_ID');

    if (!AppConfig.supabaseConfigured) {
      runApp(const ConfigErrorApp());
      return;
    }

    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
    await LocalNotificationService.instance.init();
    await OneSignalService.instance.init();

    runApp(const SiGasApp());
  }, (error, stack) {
    debugPrint('Uncaught error: $error\n$stack');
  });
}

class SiGasApp extends StatelessWidget {
  const SiGasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SiGas Sungailiat',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const AuthGate(),
    );
  }
}

class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const Scaffold(
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text(
                'Konfigurasi belum lengkap.\n\n'
                'Isi SUPABASE_URL dan SUPABASE_ANON_KEY di '
                'lib/config/app_config.dart (atau lewat --dart-define), '
                'lalu jalankan ulang aplikasi.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, height: 1.5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
