import 'package:supabase_flutter/supabase_flutter.dart';

class BatchPengiriman {
  final String id;
  final String agenId;
  final String? namaPangkalan;
  final String kodeBatch;
  final int stokAwal;
  final int terjualOnline;
  final int terjualOffline;
  final int returPenyalur;
  final int tabungKosongKembali;
  final int tabungRusak;
  final int selisih;
  final DateTime tanggalDatang;
  final DateTime batasAkhir;
  final String status;
  final String? catatanRetur;
  final String? fotoBuktiPath;
  final DateTime? ditutupAt;
  final DateTime createdAt;

  const BatchPengiriman({
    required this.id,
    required this.agenId,
    this.namaPangkalan,
    required this.kodeBatch,
    required this.stokAwal,
    required this.terjualOnline,
    required this.terjualOffline,
    required this.returPenyalur,
    required this.tabungKosongKembali,
    required this.tabungRusak,
    required this.selisih,
    required this.tanggalDatang,
    required this.batasAkhir,
    required this.status,
    this.catatanRetur,
    this.fotoBuktiPath,
    this.ditutupAt,
    required this.createdAt,
  });

  bool get aktif => status == 'aktif';
  bool get selesai => status == 'selesai';
  bool get perluAudit => status == 'perlu_audit';

  int get totalTerjual => terjualOnline + terjualOffline;
  int get sisaBelumTerjual => (stokAwal - totalTerjual - tabungRusak).clamp(0, stokAwal);

  bool get sudahLewatMasa =>
      aktif && DateTime.now().isAfter(batasAkhir);

  Duration sisaMasa() {
    final d = batasAkhir.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  String? get fotoBuktiUrl {
    final path = fotoBuktiPath;
    if (path == null || path.isEmpty) return null;
    return Supabase.instance.client.storage
        .from('bukti-retur')
        .getPublicUrl(path);
  }

  factory BatchPengiriman.fromMap(Map<String, dynamic> m) {
    final pangkalanMap = m['agen_pangkalan'];
    String? namaP;
    if (pangkalanMap is Map) {
      namaP = pangkalanMap['nama_pangkalan'] as String?;
    }
    return BatchPengiriman(
      id: m['id'] as String,
      agenId: m['agen_id'] as String,
      namaPangkalan: namaP ?? (m['nama_pangkalan'] as String?),
      kodeBatch: (m['kode_batch'] as String?) ?? '-',
      stokAwal: ((m['stok_awal'] as num?) ?? 0).toInt(),
      terjualOnline: ((m['terjual_online'] as num?) ?? 0).toInt(),
      terjualOffline: ((m['terjual_offline'] as num?) ?? 0).toInt(),
      returPenyalur: ((m['retur_penyalur'] as num?) ?? 0).toInt(),
      tabungKosongKembali: ((m['tabung_kosong_kembali'] as num?) ?? 0).toInt(),
      tabungRusak: ((m['tabung_rusak'] as num?) ?? 0).toInt(),
      selisih: ((m['selisih'] as num?) ?? 0).toInt(),
      tanggalDatang: DateTime.parse(m['tanggal_datang'] as String).toLocal(),
      batasAkhir: DateTime.parse(m['batas_akhir'] as String).toLocal(),
      status: (m['status'] as String?) ?? 'aktif',
      catatanRetur: m['catatan_retur'] as String?,
      fotoBuktiPath: m['foto_bukti_path'] as String?,
      ditutupAt: m['ditutup_at'] == null
          ? null
          : DateTime.parse(m['ditutup_at'] as String).toLocal(),
      createdAt: DateTime.parse(m['created_at'] as String).toLocal(),
    );
  }
}
