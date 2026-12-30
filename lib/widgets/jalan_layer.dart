// layer jalan dari overpass
import 'dart:convert';

import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';

class Jalan {
  final String? nama;
  final String jenis;
  final List<LatLng> titik;
  const Jalan(this.nama, this.jenis, this.titik);
}

class JalanService {
  static List<Jalan>? _cache;

  static Future<List<Jalan>> ambil() async {
    if (_cache != null) return _cache!;
    final prefs = await SharedPreferences.getInstance();
    var raw = prefs.getString('jalan_sungailiat_v1');
    if (raw == null) {
      final a = AppConfig.sungaiLiatSW, b = AppConfig.sungaiLiatNE;
      final res = await http.post(
        Uri.parse('https://overpass-api.de/api/interpreter'),
        headers: {'User-Agent': 'SiGas/1.1 (io.sigas.app)'},
        body: {
          'data': '[out:json][timeout:60];way["highway"]'
              '(${a.latitude},${a.longitude},${b.latitude},${b.longitude});'
              'out geom;'
        },
      ).timeout(const Duration(seconds: 75));
      if (res.statusCode != 200) {
        throw Exception('Server data jalan sibuk (${res.statusCode}).');
      }
      raw = utf8.decode(res.bodyBytes);
      await prefs.setString('jalan_sungailiat_v1', raw);
    }
    return _cache = [
      for (final e in jsonDecode(raw)['elements'] as List)
        Jalan(
          e['tags']?['name'] as String?,
          '${e['tags']?['highway']}',
          [
            for (final p in e['geometry'] as List)
              LatLng((p['lat'] as num).toDouble(), (p['lon'] as num).toDouble())
          ],
        ),
    ];
  }
}

Polyline _garis(Jalan j) {
  final (double lebar, Color warna) = switch (j.jenis) {
    'trunk' || 'primary' || 'secondary' => (5.0, const Color(0xFFE8710A)),
    'tertiary' => (4.0, const Color(0xFFF2B01E)),
    'residential' ||
    'unclassified' ||
    'living_street' =>
      (2.5, const Color(0xFF2563EB)),
    _ => (1.5, const Color(0xFF6B7280)),
  };
  return Polyline(points: j.titik, strokeWidth: lebar, color: warna);
}

Widget layerJalan(List<Jalan> jalan, String? sorot) => PolylineLayer(
      polylines: [
        for (final j in jalan) _garis(j),
        for (final j in jalan)
          if (sorot != null && j.nama == sorot)
            Polyline(
                points: j.titik,
                strokeWidth: 8,
                color: const Color(0xFFD6006E)),
      ],
    );

Future<String?> cariNamaJalan(BuildContext context, List<Jalan> jalan) {
  final nama = {
    for (final j in jalan)
      if (j.nama != null) j.nama!
  }.toList()
    ..sort();
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Cari jalan (${nama.length} nama)'),
      content: Autocomplete<String>(
        optionsBuilder: (v) => nama
            .where((n) => n.toLowerCase().contains(v.text.toLowerCase()))
            .take(30),
        onSelected: (n) => Navigator.of(c).pop(n),
      ),
    ),
  );
}
