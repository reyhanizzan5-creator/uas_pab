// tema dan warna aplikasi
import 'package:material_ui/material_ui.dart';

class AppTheme {
  AppTheme._();

  static const Color hijauTua = Color(0xFF0B2E26);
  static const Color hijauTabung = Color(0xFF0F5C4A);
  static const Color hijauMuda = Color(0xFF17795F);
  static const Color hijauLembut = Color(0xFFE8F1EE);
  static const Color hijauPin = Color(0xFF16A34A);

  static const Color jinggaApi = Color(0xFFE06D06);
  static const Color jinggaLembut = Color(0xFFFFF4E8);

  static const Color merahBatal = Color(0xFFBA1A1A);
  static const Color merahLembut = Color(0xFFFFEDEC);

  static const Color biruPosisi = Color(0xFF1A73E8);
  static const Color biruLembut = Color(0xFFEBF3FE);

  static const Color unguOffline = Color(0xFF6B4EFF);
  static const Color unguLembut = Color(0xFFF1EDFF);

  static const Color abuNetral = Color(0xFF64748B);
  static const Color teksUtama = Color(0xFF0F172A);
  static const Color teksSekunder = Color(0xFF475569);
  static const Color garisHalus = Color(0xFFE4E7EC);
  static const Color latar = Color(0xFFF6F7F9);

  static const LinearGradient gradien = LinearGradient(
    colors: [hijauTua, hijauTabung, hijauMuda],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient gradienPeringatan = LinearGradient(
    colors: [Color(0xFFC2410C), jinggaApi],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: hijauTabung,
      secondary: jinggaApi,
      error: merahBatal,
      brightness: Brightness.light,
    );
    final radius = BorderRadius.circular(10);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: latar,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        shape: Border(bottom: BorderSide(color: garisHalus)),
        foregroundColor: teksUtama,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: teksUtama,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.symmetric(vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: garisHalus, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: garisHalus,
        thickness: 1,
        space: 16,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: const BorderSide(color: garisHalus),
        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: Colors.black12,
        height: 70,
        indicatorColor: hijauTabung.withValues(alpha: 0.14),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11.5,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? hijauTua
                : teksSekunder,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: garisHalus),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: garisHalus),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: hijauTabung, width: 1.6),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(
              fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.1),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(borderRadius: radius),
          side: const BorderSide(color: garisHalus),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: hijauTabung,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
