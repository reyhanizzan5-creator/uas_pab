import 'package:supabase_flutter/supabase_flutter.dart';

class AppUser {
  final String id;
  final String nama;
  final String email;
  final String role;
  final String? noHp;
  final String? nikLast4;
  final String? nikHash;

  final String? fotoPath;

  const AppUser({
    required this.id,
    required this.nama,
    required this.email,
    required this.role,
    this.noHp,
    this.nikLast4,
    this.nikHash,
    this.fotoPath,
  });

  String? get fotoUrl => (fotoPath == null || fotoPath!.isEmpty)
      ? null
      : Supabase.instance.client.storage
          .from('foto-profil')
          .getPublicUrl(fotoPath!);

  bool get isAdmin => role == 'admin';
  bool get isAgen => role == 'agen';
  bool get isPelanggan => role == 'pelanggan';

  bool get identitasLengkap =>
      (noHp != null && noHp!.trim().isNotEmpty) &&
      (nikHash != null && nikHash!.trim().isNotEmpty);

  factory AppUser.fromMap(Map<String, dynamic> m) => AppUser(
        id: m['id'] as String,
        nama: (m['nama'] as String?) ?? '',
        email: (m['email'] as String?) ?? '',
        role: (m['role'] as String?) ?? 'pelanggan',
        noHp: m['no_hp'] as String?,
        nikLast4: m['nik_last4'] as String?,
        nikHash: m['nik_hash'] as String?,
        fotoPath: m['foto_path'] as String?,
      );
}
