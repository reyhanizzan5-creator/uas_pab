class Jadwal {
  final String id;
  final String agenId;
  final int hari;
  final String jamMulai;
  final String jamSelesai;
  final String? catatan;

  const Jadwal({
    required this.id,
    required this.agenId,
    required this.hari,
    required this.jamMulai,
    required this.jamSelesai,
    this.catatan,
  });

  static const List<String> namaHari = [
    'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
  ];

  String get hariLengkap => namaHari[(hari - 1).clamp(0, 6)];
  String get hariSingkat => hariLengkap.substring(0, 3);
  String get rentangJam => '$jamMulai–$jamSelesai';
  bool get hariIni => DateTime.now().weekday == hari;

  static String _hhmm(String v) => v.length >= 5 ? v.substring(0, 5) : v;

  factory Jadwal.fromMap(Map<String, dynamic> m) => Jadwal(
        id: m['id'] as String,
        agenId: m['agen_id'] as String,
        hari: (m['hari'] as num).toInt(),
        jamMulai: _hhmm(m['jam_mulai'] as String),
        jamSelesai: _hhmm(m['jam_selesai'] as String),
        catatan: m['catatan'] as String?,
      );
}
