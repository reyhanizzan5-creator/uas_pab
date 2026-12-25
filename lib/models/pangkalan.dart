import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Pangkalan {
  final String id;
  final String? agenUserId;
  final String namaPangkalan;
  final String alamat;
  final bool statusAktif;
  final double? latitude;
  final double? longitude;
  final String? fotoPath;

  const Pangkalan({
    required this.id,
    required this.agenUserId,
    required this.namaPangkalan,
    required this.alamat,
    required this.statusAktif,
    this.latitude,
    this.longitude,
    this.fotoPath,
  });

  LatLng? get titik => (latitude == null || longitude == null)
      ? null
      : LatLng(latitude!, longitude!);

  bool get punyaLokasi => titik != null;

  String? get fotoUrl {
    final path = fotoPath;
    if (path == null || path.isEmpty) return null;
    return Supabase.instance.client.storage
        .from('foto-pangkalan')
        .getPublicUrl(path);
  }

  factory Pangkalan.fromMap(Map<String, dynamic> m) => Pangkalan(
        id: m['id'] as String,
        agenUserId: m['agen_user_id'] as String?,
        namaPangkalan: (m['nama_pangkalan'] as String?) ?? '-',
        alamat: (m['alamat'] as String?) ?? '-',
        statusAktif: (m['status_aktif'] as bool?) ?? true,
        latitude: (m['latitude'] as num?)?.toDouble(),
        longitude: (m['longitude'] as num?)?.toDouble(),
        fotoPath: m['foto_path'] as String?,
      );
}
