// konfigurasi aplikasi
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class AppConfig {
  AppConfig._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://hvqhkspvabugbupqtaqv.supabase.co',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable__rxzvFF6aYOdMSeFmREuJw_OkE9554-',
  );

  static const String oneSignalAppId = String.fromEnvironment(
    'ONESIGNAL_APP_ID',
    defaultValue: '5e6aee4f-594f-4b7c-b869-967b2dad1820',
  );

  static const String emailRedirectUrl = String.fromEnvironment(
    'EMAIL_REDIRECT_URL',
    defaultValue: 'io.sigas.app://login-callback/',
  );

  static const int tiketBatasMenit = 30;

  static const int persenKuotaOfflineDefault = 30;

  static const int hetAcuanRupiah = 18000;

  static const String alarmChannelId = 'sigas_gas_dibagikan';
  static const String alarmChannelName = 'Gas Dibagikan (Alarm)';

  static const LatLng pusatSungailiat = LatLng(-1.8544, 106.1222);
  static const LatLng sungaiLiatSW = LatLng(-1.9250, 106.0650);
  static const LatLng sungaiLiatNE = LatLng(-1.7850, 106.1900);
  static final LatLngBounds batasSungailiat =
      LatLngBounds(sungaiLiatSW, sungaiLiatNE);

  static bool get supabaseConfigured =>
      !supabaseUrl.contains('GANTI-DENGAN') &&
      !supabaseAnonKey.contains('GANTI-DENGAN');

  static bool get oneSignalConfigured =>
      oneSignalAppId.isNotEmpty && !oneSignalAppId.contains('GANTI-DENGAN');
}
