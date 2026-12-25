class Distribusi {
  final String id;
  final String agenId;
  final String? batchId;
  final DateTime waktuBagikan;
  final int stokAwal;
  final int stokSisa;
  final int kuotaOnline;
  final int kuotaOffline;
  final int stokOfflineSisa;
  final String status;
  final int kodeCounter;
  final int offlineCounter;
  final DateTime createdAt;

  const Distribusi({
    required this.id,
    required this.agenId,
    this.batchId,
    required this.waktuBagikan,
    required this.stokAwal,
    required this.stokSisa,
    required this.kuotaOnline,
    required this.kuotaOffline,
    required this.stokOfflineSisa,
    required this.status,
    required this.kodeCounter,
    this.offlineCounter = 0,
    required this.createdAt,
  });

  bool get dijadwalkan => status == 'dijadwalkan';
  bool get dibuka => status == 'dibuka';
  bool get habis => status == 'habis';
  bool get selesai => status == 'selesai';

  bool get aktif => dijadwalkan || dibuka || habis;

  int get totalSisaSemua => stokSisa + stokOfflineSisa;

  factory Distribusi.fromMap(Map<String, dynamic> m) {
    final awal = (m['stok_awal'] as num).toInt();
    final sisa = (m['stok_sisa'] as num).toInt();
    final kOffline = ((m['kuota_offline'] as num?) ?? 0).toInt();
    final kOnline = ((m['kuota_online'] as num?) ?? (awal - kOffline)).toInt();
    final offSisa = ((m['stok_offline_sisa'] as num?) ?? kOffline).toInt();
    return Distribusi(
      id: m['id'] as String,
      agenId: m['agen_id'] as String,
      batchId: m['batch_id'] as String?,
      waktuBagikan: DateTime.parse(m['waktu_bagikan'] as String).toLocal(),
      stokAwal: awal,
      stokSisa: sisa,
      kuotaOnline: kOnline < 0 ? 0 : kOnline,
      kuotaOffline: kOffline < 0 ? 0 : kOffline,
      stokOfflineSisa: offSisa < 0 ? 0 : offSisa,
      status: m['status'] as String,
      kodeCounter: ((m['kode_counter'] as num?) ?? 0).toInt(),
      offlineCounter: ((m['offline_counter'] as num?) ?? 0).toInt(),
      createdAt: DateTime.parse(m['created_at'] as String).toLocal(),
    );
  }
}
