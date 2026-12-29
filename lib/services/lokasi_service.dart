import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class HasilLokasi {
  final LatLng? posisi;
  final String? pesan;
  const HasilLokasi({this.posisi, this.pesan});
  bool get ok => posisi != null;
}

class LokasiService {
  LokasiService._();
  static final LokasiService instance = LokasiService._();

  Future<HasilLokasi> ambilPosisi() async {
    try {
      final aktif = await Geolocator.isLocationServiceEnabled();
      if (!aktif) {
        return const HasilLokasi(
            pesan: 'Layanan lokasi (GPS) di HP belum aktif. Aktifkan lalu coba lagi.');
      }

      var izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) {
        izin = await Geolocator.requestPermission();
      }
      if (izin == LocationPermission.denied) {
        return const HasilLokasi(
            pesan: 'Izin lokasi ditolak, posisi Anda tidak dapat ditampilkan.');
      }
      if (izin == LocationPermission.deniedForever) {
        return const HasilLokasi(
            pesan:
                'Izin lokasi diblokir. Buka Pengaturan > Aplikasi > SiGas > Izin > Lokasi untuk mengaktifkan.');
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return HasilLokasi(posisi: LatLng(pos.latitude, pos.longitude));
    } on TimeoutException {
      return const HasilLokasi(
          pesan: 'Posisi belum didapat (waktu habis). Coba di tempat terbuka.');
    } catch (e) {
      return HasilLokasi(pesan: 'Tidak dapat membaca lokasi: $e');
    }
  }

  double jarakMeter(LatLng a, LatLng b) => Geolocator.distanceBetween(
      a.latitude, a.longitude, b.latitude, b.longitude);

  static String formatJarak(double meter) => meter < 1000
      ? '${meter.round()} m'
      : '${(meter / 1000).toStringAsFixed(1)} km';
}
