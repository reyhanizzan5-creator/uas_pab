import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user.dart';
import '../models/batch_pengiriman.dart';
import '../models/dashboard_stats.dart';
import '../models/distribusi.dart';
import '../models/jadwal.dart';
import '../models/laporan_penyimpangan.dart';
import '../models/pangkalan.dart';
import '../models/pesanan.dart';
import 'device_service.dart';

class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  SupabaseClient get _db => Supabase.instance.client;
  static const Duration _timeout = Duration(seconds: 15);

  Future<T> _t<T>(Future<T> f) => f.timeout(_timeout);

  Map<String, dynamic> _asMap(dynamic v) =>
      Map<String, dynamic>.from(v as Map);

  final ValueNotifier<AppUser?> profilSaya = ValueNotifier(null);

  // profil dan identitas
  Future<AppUser?> fetchProfile(String uid) async {
    final row =
        await _t(_db.from('users').select().eq('id', uid).maybeSingle());
    final user = row == null ? null : AppUser.fromMap(row);
    if (uid == _db.auth.currentUser?.id) profilSaya.value = user;
    return user;
  }

  // foto profil
  Future<void> gantiFotoProfil(
      Uint8List bytes, String ext, String contentType) async {
    final uid = _db.auth.currentUser!.id;
    final lama = profilSaya.value?.fotoPath;
    final path = '$uid/profil_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _t(_db.storage.from('foto-profil').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType),
        ));
    try {
      await _setFotoProfil(uid, path);
    } catch (_) {
      await _hapusBerkasProfil(path);
      rethrow;
    }
    if (lama != null) await _hapusBerkasProfil(lama);
    await fetchProfile(uid);
  }

  Future<void> hapusFotoProfil() async {
    final uid = _db.auth.currentUser!.id;
    final lama = profilSaya.value?.fotoPath;
    await _setFotoProfil(uid, null);
    if (lama != null) await _hapusBerkasProfil(lama);
    await fetchProfile(uid);
  }

  Future<void> _setFotoProfil(String uid, String? path) => _t(_db
      .from('users')
      .update({'foto_path': path})
      .eq('id', uid)
      .select('id')
      .single());

  Future<void> _hapusBerkasProfil(String path) async {
    try {
      await _t(_db.storage.from('foto-profil').remove([path]));
    } catch (_) {}
  }

  Future<AppUser> simpanIdentitasWarga({
    required String noHpRaw,
    required String nikRaw,
  }) async {
    final hp = DeviceService.normalizePhone(noHpRaw);
    final hash = DeviceService.hashNik(nikRaw);
    final last4 = DeviceService.nikLast4(nikRaw);
    final res = await _t(_db.rpc('set_identitas_warga', params: {
      'p_no_hp': hp,
      'p_nik_hash': hash,
      'p_nik_last4': last4,
    }));
    return AppUser.fromMap(_asMap(res));
  }

  Future<int> kadaluarsakanOtomatis() async {
    try {
      final res = await _t(_db.rpc('kadaluarsakan_pesanan_otw'));
      return (res as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  // bagian admin
  Future<List<Pangkalan>> listPangkalanAdmin() async {
    final rows = await _t(
        _db.from('agen_pangkalan').select().order('nama_pangkalan'));
    return rows.map((e) => Pangkalan.fromMap(e)).toList();
  }

  Future<List<AppUser>> listUsers() async {
    final rows = await _t(_db.from('users').select().order('nama'));
    return rows.map((e) => AppUser.fromMap(e)).toList();
  }

  Future<String> simpanPangkalan({
    String? id,
    required String nama,
    required String alamat,
    required bool aktif,
    double? latitude,
    double? longitude,
  }) async {
    final data = {
      'nama_pangkalan': nama.trim(),
      'alamat': alamat.trim(),
      'status_aktif': aktif,
      'latitude': latitude,
      'longitude': longitude,
    };
    if (id == null) {
      final row = await _t(
          _db.from('agen_pangkalan').insert(data).select('id').single());
      return row['id'] as String;
    }
    await _t(_db.from('agen_pangkalan').update(data).eq('id', id));
    return id;
  }

  Future<DashboardStats> dashboardAdmin() async {
    final res = await _t(_db.rpc('dashboard_admin'));
    return DashboardStats.fromMap(_asMap(res));
  }

  Future<List<Distribusi>> listSesiBerjalan() async {
    final rows = await _t(_db
        .from('distribusi_gas')
        .select()
        .inFilter('status', ['dijadwalkan', 'dibuka', 'habis'])
        .order('created_at', ascending: false));
    return rows.map((e) => Distribusi.fromMap(e)).toList();
  }

  Future<List<BatchPengiriman>> listBatchAdmin() async {
    final rows = await _t(_db
        .from('batch_pengiriman')
        .select('*, agen_pangkalan(nama_pangkalan)')
        .order('created_at', ascending: false)
        .limit(100));
    return rows.map((e) => BatchPengiriman.fromMap(e)).toList();
  }

  Future<void> verifikasiBatchAdmin({
    required String batchId,
    required String statusBaru,
    String? catatan,
  }) async {
    await _t(_db.rpc('verifikasi_batch_admin', params: {
      'p_batch_id': batchId,
      'p_status': statusBaru,
      'p_catatan': (catatan == null || catatan.trim().isEmpty)
          ? null
          : catatan.trim(),
    }));
  }

  Future<List<LaporanPenyimpangan>> listLaporanAdmin() async {
    final rows = await _t(_db
        .from('laporan_penyimpangan')
        .select('*, agen_pangkalan(nama_pangkalan)')
        .order('created_at', ascending: false)
        .limit(100));
    return rows.map((e) => LaporanPenyimpangan.fromMap(e)).toList();
  }

  Future<void> prosesLaporanAdmin({
    required String laporanId,
    required String statusBaru,
    String? catatanAdmin,
  }) async {
    await _t(_db.rpc('proses_laporan_admin', params: {
      'p_laporan_id': laporanId,
      'p_status': statusBaru,
      'p_catatan': (catatanAdmin == null || catatanAdmin.trim().isEmpty)
          ? null
          : catatanAdmin.trim(),
    }));
  }

  // upload foto
  Future<String> uploadFoto(
    String pangkalanId,
    Uint8List bytes,
    String ext,
    String contentType,
  ) async {
    final path =
        '$pangkalanId/foto_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _t(_db.storage.from('foto-pangkalan').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType),
        ));
    return path;
  }

  Future<String> uploadBuktiRetur(
    String pangkalanId,
    String batchId,
    Uint8List bytes,
    String ext,
    String contentType,
  ) async {
    final path =
        '$pangkalanId/retur_${batchId}_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _t(_db.storage.from('bukti-retur').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType),
        ));
    return path;
  }

  Future<void> hapusFile(String path) async {
    try {
      await _t(_db.storage.from('foto-pangkalan').remove([path]));
    } catch (_) {}
  }

  Future<void> setFotoPangkalan(String pangkalanId, String? path) async {
    await _t(_db.rpc('set_foto_pangkalan',
        params: {'p_pangkalan_id': pangkalanId, 'p_path': path}));
  }

  Future<void> setPangkalanAktif(String id, bool aktif) async {
    await _t(_db
        .from('agen_pangkalan')
        .update({'status_aktif': aktif}).eq('id', id));
  }

  Future<void> assignAgen(String pangkalanId, String? userId) async {
    await _t(_db.rpc('assign_agen',
        params: {'p_pangkalan_id': pangkalanId, 'p_user_id': userId}));
  }

  // bagian agen
  Future<Pangkalan?> getPangkalanMilikku(String uid) async {
    final row = await _t(_db
        .from('agen_pangkalan')
        .select()
        .eq('agen_user_id', uid)
        .maybeSingle());
    return row == null ? null : Pangkalan.fromMap(row);
  }

  Future<List<BatchPengiriman>> listBatchAgen(String pangkalanId) async {
    final rows = await _t(_db
        .from('batch_pengiriman')
        .select()
        .eq('agen_id', pangkalanId)
        .order('created_at', ascending: false)
        .limit(50));
    return rows.map((e) => BatchPengiriman.fromMap(e)).toList();
  }

  Future<BatchPengiriman> buatBatchPengiriman({
    required int stokAwal,
    required int masaBerlakuHari,
    String? catatan,
  }) async {
    final res = await _t(_db.rpc('buat_batch_pengiriman', params: {
      'p_stok_awal': stokAwal,
      'p_masa_hari': masaBerlakuHari,
      'p_catatan': (catatan == null || catatan.trim().isEmpty)
          ? null
          : catatan.trim(),
    }));
    return BatchPengiriman.fromMap(_asMap(res));
  }

  Future<BatchPengiriman> tutupBatchRekonsiliasi({
    required String batchId,
    required int returPenyalur,
    required int tabungKosongKembali,
    required int tabungRusak,
    String? catatanRetur,
    String? fotoBuktiPath,
  }) async {
    final res = await _t(_db.rpc('tutup_batch_rekonsiliasi', params: {
      'p_batch_id': batchId,
      'p_retur_penyalur': returPenyalur,
      'p_tabung_kosong': tabungKosongKembali,
      'p_tabung_rusak': tabungRusak,
      'p_catatan': (catatanRetur == null || catatanRetur.trim().isEmpty)
          ? null
          : catatanRetur.trim(),
      'p_foto_path': fotoBuktiPath,
    }));
    return BatchPengiriman.fromMap(_asMap(res));
  }

  Stream<List<Distribusi>> streamDistribusiAgen(String pangkalanId) {
    return _db
        .from('distribusi_gas')
        .stream(primaryKey: ['id'])
        .eq('agen_id', pangkalanId)
        .order('created_at', ascending: false)
        .limit(20)
        .map((rows) => rows.map((e) => Distribusi.fromMap(e)).toList());
  }

  Stream<List<Pesanan>> streamPesananByDistribusi(String distribusiId) {
    return _db
        .from('pesanan_otw')
        .stream(primaryKey: ['id'])
        .eq('distribusi_id', distribusiId)
        .order('created_at', ascending: true)
        .map((rows) => rows.map((e) => Pesanan.fromMap(e)).toList());
  }

  Future<Distribusi> buatDistribusi({
    required int stok,
    required DateTime waktu,
    int kuotaOffline = 0,
    String? batchId,
  }) async {
    final res = await _t(_db.rpc('buat_distribusi', params: {
      'p_stok': stok,
      'p_waktu': waktu.toUtc().toIso8601String(),
      'p_kuota_offline': kuotaOffline,
      'p_batch_id': batchId,
    }));
    return Distribusi.fromMap(_asMap(res));
  }

  Future<Distribusi> bagikanGas(String distribusiId) async {
    final res = await _t(
        _db.rpc('bagikan_gas', params: {'p_distribusi_id': distribusiId}));
    return Distribusi.fromMap(_asMap(res));
  }

  Future<Distribusi> tutupDistribusi(String distribusiId) async {
    final res = await _t(
        _db.rpc('tutup_distribusi', params: {'p_distribusi_id': distribusiId}));
    return Distribusi.fromMap(_asMap(res));
  }

  Future<Distribusi> rilisKuotaOffline(String distribusiId) async {
    final res = await _t(_db.rpc('rilis_kuota_offline',
        params: {'p_distribusi_id': distribusiId}));
    return Distribusi.fromMap(_asMap(res));
  }

  Future<Pesanan> jualOfflineWarga({
    required String distribusiId,
    required String namaWarga,
    required String nikRaw,
    required String alasanOffline,
  }) async {
    final res = await _t(_db.rpc('jual_offline_warga', params: {
      'p_distribusi_id': distribusiId,
      'p_nama_warga': namaWarga.trim(),
      'p_nik_hash': DeviceService.hashNik(nikRaw),
      'p_nik_last4': DeviceService.nikLast4(nikRaw),
      'p_alasan': alasanOffline,
    }));
    return Pesanan.fromMap(_asMap(res));
  }

  Future<Pesanan> tandaiSudahAmbil(String pesananId) async {
    final res = await _t(
        _db.rpc('tandai_sudah_ambil', params: {'p_pesanan_id': pesananId}));
    return Pesanan.fromMap(_asMap(res));
  }

  Future<int> jumlahFollower() async {
    final res = await _t(_db.rpc('jumlah_follower'));
    return (res as num?)?.toInt() ?? 0;
  }

  // jadwal rutin
  Future<List<Jadwal>> listJadwal() async {
    final rows = await _t(_db
        .from('jadwal_pangkalan')
        .select()
        .order('hari', ascending: true)
        .order('jam_mulai', ascending: true));
    return rows.map((e) => Jadwal.fromMap(e)).toList();
  }

  Future<List<Jadwal>> listJadwalPangkalan(String pangkalanId) async {
    final rows = await _t(_db
        .from('jadwal_pangkalan')
        .select()
        .eq('agen_id', pangkalanId)
        .order('hari', ascending: true)
        .order('jam_mulai', ascending: true));
    return rows.map((e) => Jadwal.fromMap(e)).toList();
  }

  Future<void> simpanJadwal({
    String? id,
    required String pangkalanId,
    required int hari,
    required String jamMulai,
    required String jamSelesai,
    String? catatan,
  }) async {
    final data = {
      'agen_id': pangkalanId,
      'hari': hari,
      'jam_mulai': jamMulai,
      'jam_selesai': jamSelesai,
      'catatan': (catatan == null || catatan.trim().isEmpty)
          ? null
          : catatan.trim(),
    };
    if (id == null) {
      await _t(_db.from('jadwal_pangkalan').insert(data));
    } else {
      await _t(_db.from('jadwal_pangkalan').update(data).eq('id', id));
    }
  }

  Future<void> hapusJadwal(String id) async {
    await _t(_db.from('jadwal_pangkalan').delete().eq('id', id));
  }

  // bagian pelanggan
  Future<List<Pangkalan>> listPangkalanAktif() async {
    final rows = await _t(_db
        .from('agen_pangkalan')
        .select()
        .eq('status_aktif', true)
        .order('nama_pangkalan'));
    return rows.map((e) => Pangkalan.fromMap(e)).toList();
  }

  Future<Map<String, bool>> getFollows(String uid) async {

    final rows =
        await _t(_db.from('follow_agen').select().eq('pelanggan_id', uid));
    return {
      for (final r in rows)
        r['agen_id'] as String: (r['notif_aktif'] as bool?) ?? true,
    };
  }

  Future<void> setNotifPangkalan(
      String uid, String pangkalanId, bool aktif) async {
    await _t(_db
        .from('follow_agen')
        .update({'notif_aktif': aktif})
        .eq('pelanggan_id', uid)
        .eq('agen_id', pangkalanId)
        .select('id')
        .single());
  }

  Future<void> follow(String uid, String pangkalanId) async {
    await _t(_db
        .from('follow_agen')
        .insert({'pelanggan_id': uid, 'agen_id': pangkalanId}));
  }

  Future<void> unfollow(String uid, String pangkalanId) async {
    await _t(_db
        .from('follow_agen')
        .delete()
        .eq('pelanggan_id', uid)
        .eq('agen_id', pangkalanId));
  }

  Stream<List<Distribusi>> streamDistribusiPublik() {
    return _db
        .from('distribusi_gas')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .limit(100)
        .map((rows) => rows.map((e) => Distribusi.fromMap(e)).toList());
  }

  Stream<Distribusi?> streamDistribusi(String id) {
    return _db
        .from('distribusi_gas')
        .stream(primaryKey: ['id'])
        .eq('id', id)
        .map((rows) => rows.isEmpty ? null : Distribusi.fromMap(rows.first));
  }

  Stream<List<Pesanan>> streamPesananSaya(String uid) {
    return _db
        .from('pesanan_otw')
        .stream(primaryKey: ['id'])
        .eq('pelanggan_id', uid)
        .order('created_at', ascending: false)
        .map((rows) => rows.map((e) => Pesanan.fromMap(e)).toList());
  }

  Stream<Pesanan?> streamPesananById(String id) {
    return _db
        .from('pesanan_otw')
        .stream(primaryKey: ['id'])
        .eq('id', id)
        .map((rows) => rows.isEmpty ? null : Pesanan.fromMap(rows.first));
  }

  Stream<Pesanan?> streamPesananSayaPadaDistribusi(
      String distribusiId, String uid) {
    return _db
        .from('pesanan_otw')
        .stream(primaryKey: ['id'])
        .eq('distribusi_id', distribusiId)
        .map((rows) {
      for (final r in rows) {
        if (r['pelanggan_id'] == uid) return Pesanan.fromMap(r);
      }
      return null;
    });
  }

  Future<Pesanan> klaimGas(String distribusiId) async {
    final deviceId = await DeviceService.getDeviceId();
    final res = await _t(_db.rpc('klaim_gas', params: {
      'p_distribusi_id': distribusiId,
      'p_device_id': deviceId,
    }));
    return Pesanan.fromMap(_asMap(res));
  }

  Future<Pesanan> batalkanPesanan(String pesananId) async {
    final res = await _t(_db
        .rpc('batalkan_pesanan_otw', params: {'p_pesanan_id': pesananId}));
    return Pesanan.fromMap(_asMap(res));
  }

  Future<void> laporPenyimpangan({
    required String agenId,
    required String kategori,
    required String deskripsi,
  }) async {
    await _t(_db.rpc('kirim_laporan_penyimpangan', params: {
      'p_agen_id': agenId,
      'p_kategori': kategori,
      'p_deskripsi': deskripsi.trim(),
    }));
  }
}
