class LaporanPenyimpangan {
  final String id;
  final String agenId;
  final String? namaPangkalan;
  final String pelaporId;
  final String kategori;
  final String deskripsi;
  final String status;
  final String? catatanAdmin;
  final DateTime createdAt;

  const LaporanPenyimpangan({
    required this.id,
    required this.agenId,
    this.namaPangkalan,
    required this.pelaporId,
    required this.kategori,
    required this.deskripsi,
    required this.status,
    this.catatanAdmin,
    required this.createdAt,
  });

  static String labelKategori(String k) {
    switch (k) {
      case 'jual_ke_toko':
        return 'Dijual ke toko / pengecer';
      case 'harga_di_atas_het':
        return 'Harga di atas HET';
      case 'tutup_saat_jadwal':
        return 'Tutup saat jadwal buka';
      default:
        return 'Lainnya';
    }
  }

  factory LaporanPenyimpangan.fromMap(Map<String, dynamic> m) {
    final pangkalanMap = m['agen_pangkalan'];
    String? namaP;
    if (pangkalanMap is Map) {
      namaP = pangkalanMap['nama_pangkalan'] as String?;
    }
    return LaporanPenyimpangan(
      id: m['id'] as String,
      agenId: m['agen_id'] as String,
      namaPangkalan: namaP ?? (m['nama_pangkalan'] as String?),
      pelaporId: m['pelapor_id'] as String,
      kategori: (m['kategori'] as String?) ?? 'lainnya',
      deskripsi: (m['deskripsi'] as String?) ?? '',
      status: (m['status'] as String?) ?? 'baru',
      catatanAdmin: m['catatan_admin'] as String?,
      createdAt: DateTime.parse(m['created_at'] as String).toLocal(),
    );
  }
}
