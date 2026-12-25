int _i(dynamic v) => (v as num?)?.toInt() ?? 0;

class HarianStat {
  final DateTime tanggal;
  final int diambil;
  final int dibatalkan;
  const HarianStat(this.tanggal, this.diambil, this.dibatalkan);
  int get total => diambil + dibatalkan;
}

class RealisasiPangkalan {
  final String nama;
  final int diambil;
  const RealisasiPangkalan(this.nama, this.diambil);
}

class DashboardStats {
  final int pangkalanTotal;
  final int pangkalanAktif;
  final int pangkalanTanpaAgen;
  final int pangkalanTanpaLokasi;
  final int pangkalanTanpaFoto;
  final int agenTotal;
  final int pelangganTotal;
  final int followTotal;
  final int sesiTotal;
  final int sesiBerjalan;
  final int sesiDijadwalkan;
  final int stokTersisaLive;
  final int stokOfflineLive;
  final int pesananTotal;
  final int pesananOtw;
  final int pesananDiambil;
  final int pesananBatal;
  final int pesananKedaluwarsa;
  final int terjualOffline;
  final int batchAktif;
  final int batchPerluAudit;
  final int selisihTotal;
  final int laporanBaru;
  final List<HarianStat> harian;
  final List<RealisasiPangkalan> realisasi;

  const DashboardStats({
    required this.pangkalanTotal,
    required this.pangkalanAktif,
    required this.pangkalanTanpaAgen,
    required this.pangkalanTanpaLokasi,
    required this.pangkalanTanpaFoto,
    required this.agenTotal,
    required this.pelangganTotal,
    required this.followTotal,
    required this.sesiTotal,
    required this.sesiBerjalan,
    required this.sesiDijadwalkan,
    required this.stokTersisaLive,
    this.stokOfflineLive = 0,
    required this.pesananTotal,
    required this.pesananOtw,
    required this.pesananDiambil,
    required this.pesananBatal,
    this.pesananKedaluwarsa = 0,
    this.terjualOffline = 0,
    this.batchAktif = 0,
    this.batchPerluAudit = 0,
    this.selisihTotal = 0,
    this.laporanBaru = 0,
    required this.harian,
    required this.realisasi,
  });

  factory DashboardStats.fromMap(Map<String, dynamic> m) {
    final harianRaw = (m['harian'] as List?) ?? const [];
    final topRaw = (m['top_pangkalan'] as List?) ?? const [];
    return DashboardStats(
      pangkalanTotal: _i(m['pangkalan_total']),
      pangkalanAktif: _i(m['pangkalan_aktif']),
      pangkalanTanpaAgen: _i(m['pangkalan_tanpa_agen']),
      pangkalanTanpaLokasi: _i(m['pangkalan_tanpa_lokasi']),
      pangkalanTanpaFoto: _i(m['pangkalan_tanpa_foto']),
      agenTotal: _i(m['agen_total']),
      pelangganTotal: _i(m['pelanggan_total']),
      followTotal: _i(m['follow_total']),
      sesiTotal: _i(m['sesi_total']),
      sesiBerjalan: _i(m['sesi_berjalan']),
      sesiDijadwalkan: _i(m['sesi_dijadwalkan']),
      stokTersisaLive: _i(m['stok_tersisa_live']),
      stokOfflineLive: _i(m['stok_offline_live']),
      pesananTotal: _i(m['pesanan_total']),
      pesananOtw: _i(m['pesanan_otw']),
      pesananDiambil: _i(m['pesanan_diambil']),
      pesananBatal: _i(m['pesanan_batal']),
      pesananKedaluwarsa: _i(m['pesanan_kedaluwarsa']),
      terjualOffline: _i(m['terjual_offline']),
      batchAktif: _i(m['batch_aktif']),
      batchPerluAudit: _i(m['batch_perlu_audit']),
      selisihTotal: _i(m['selisih_total']),
      laporanBaru: _i(m['laporan_baru']),
      harian: [
        for (final e in harianRaw)
          HarianStat(
            DateTime.parse((e as Map)['tanggal'] as String),
            _i(e['diambil']),
            _i(e['dibatalkan']),
          ),
      ],
      realisasi: [
        for (final e in topRaw)
          RealisasiPangkalan(
            ((e as Map)['nama'] as String?) ?? '-',
            _i(e['diambil']),
          ),
      ],
    );
  }
}
