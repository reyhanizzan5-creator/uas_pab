import '../config/app_config.dart';

class Pesanan {
  final String id;
  final String distribusiId;
  final String pelangganId;
  final String namaPelanggan;
  final String kodeBooking;
  final int jumlah;
  final String status;
  final String jalur;
  final String? alasanOffline;
  final String? nikLast4;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime kedaluwarsaAt;

  const Pesanan({
    required this.id,
    required this.distribusiId,
    required this.pelangganId,
    required this.namaPelanggan,
    required this.kodeBooking,
    required this.jumlah,
    required this.status,
    this.jalur = 'online',
    this.alasanOffline,
    this.nikLast4,
    required this.createdAt,
    required this.updatedAt,
    required this.kedaluwarsaAt,
  });

  bool get sedangOtw => status == 'sedang_otw';
  bool get sudahDiambil => status == 'sudah_diambil';
  bool get dibatalkan => status == 'dibatalkan';
  bool get kedaluwarsa => status == 'kedaluwarsa';
  bool get isOffline => jalur == 'offline';

  Duration sisaWaktu([DateTime? sekarang]) {
    final now = sekarang ?? DateTime.now();
    final diff = kedaluwarsaAt.difference(now);
    return diff.isNegative ? Duration.zero : diff;
  }

  bool sudahLewatBatas([DateTime? sekarang]) =>
      sedangOtw && sisaWaktu(sekarang) == Duration.zero;

  factory Pesanan.fromMap(Map<String, dynamic> m) {
    final created = DateTime.parse(m['created_at'] as String).toLocal();
    final expRaw = m['kedaluwarsa_at'] as String?;
    final exp = expRaw != null
        ? DateTime.parse(expRaw).toLocal()
        : created.add(const Duration(minutes: AppConfig.tiketBatasMenit));
    return Pesanan(
      id: m['id'] as String,
      distribusiId: m['distribusi_id'] as String,
      pelangganId: m['pelanggan_id'] as String,
      namaPelanggan: (m['nama_pelanggan'] as String?) ?? '-',
      kodeBooking: (m['kode_booking'] as String?) ?? '-',
      jumlah: ((m['jumlah'] as num?) ?? 1).toInt(),
      status: m['status'] as String,
      jalur: (m['jalur'] as String?) ?? 'online',
      alasanOffline: m['alasan_offline'] as String?,
      nikLast4: m['nik_last4'] as String?,
      createdAt: created,
      updatedAt: DateTime.parse(m['updated_at'] as String).toLocal(),
      kedaluwarsaAt: exp,
    );
  }
}
