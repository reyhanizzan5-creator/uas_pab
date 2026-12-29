import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DeviceService {
  DeviceService._();
  static const String _keyDeviceId = 'sigas_device_id_v1';
  static const String _pepper = 'sigas-sungailiat-v4::';

  static String? _cachedId;

  static Future<String> getDeviceId() async {
    if (_cachedId != null) return _cachedId!;
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_keyDeviceId);
    if (id == null || id.isEmpty) {
      final rnd = Random.secure();
      final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
      id = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      await prefs.setString(_keyDeviceId, id);
    }
    _cachedId = id;
    return id;
  }

  static bool isValidNik(String raw) {
    final clean = raw.replaceAll(RegExp(r'\D'), '');
    return clean.length == 16;
  }

  static String hashNik(String raw) {
    final clean = raw.replaceAll(RegExp(r'\D'), '');
    final bytes = utf8.encode('$_pepper$clean');
    return sha256.convert(bytes).toString();
  }

  static String nikLast4(String raw) {
    final clean = raw.replaceAll(RegExp(r'\D'), '');
    if (clean.length < 4) return clean;
    return clean.substring(clean.length - 4);
  }

  static String normalizePhone(String raw) {
    var s = raw.replaceAll(RegExp(r'\D'), '');
    if (s.startsWith('0')) {
      s = '62${s.substring(1)}';
    } else if (!s.startsWith('62') && s.startsWith('8')) {
      s = '62$s';
    }
    return s;
  }

  static bool isValidPhone(String raw) {
    final s = normalizePhone(raw);
    return s.length >= 10 && s.length <= 15 && s.startsWith('62');
  }
}
