// stream realtime
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user.dart';
import 'local_notification_service.dart';
import 'supabase_service.dart';

typedef InAppNotifCallback = void Function(String title, String body);

class RealtimeNotificationService {
  RealtimeNotificationService._();
  static final RealtimeNotificationService instance =
      RealtimeNotificationService._();

  RealtimeChannel? _channel;
  String? _uid;
  final Map<String, String> _namaPangkalan = {};
  final Map<String, String> _lastStatusDistribusi = {};
  final Set<String> _sudahDinotif = {};
  InAppNotifCallback? _onInAppNotif;

  int _idFrom(Object? v) => (v?.toString() ?? '').hashCode & 0x7fffffff;

  void setInAppListener(InAppNotifCallback? cb) {
    _onInAppNotif = cb;
  }

  Future<void> _kirim({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    await LocalNotificationService.instance.show(
      id: id,
      title: title,
      body: body,
      payload: payload,
    );
    _onInAppNotif?.call(title, body);
  }

  Future<void> start(AppUser user) async {
    await stop();
    _uid = user.id;
    _lastStatusDistribusi.clear();
    _sudahDinotif.clear();
    final db = Supabase.instance.client;
    try {
      if (user.isPelanggan) {
        await Future.wait([
          _muatNamaPangkalan(),
          _muatStatusAwalDistribusi(),
        ]);
        _channel = db
            .channel('notif-pelanggan-${user.id}')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'distribusi_gas',
              callback: (payload) => _onDistribusiChange(payload),
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'pesanan_otw',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'pelanggan_id',
                value: user.id,
              ),
              callback: (payload) => _onPesananUpdate(payload),
            )
            .subscribe();
      } else if (user.isAgen) {
        _channel = db
            .channel('notif-agen-${user.id}')
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'pesanan_otw',
              callback: (payload) => _onPesananBaru(payload),
            )
            .subscribe();
      }
    } catch (e) {
      debugPrint('Realtime notifikasi gagal dimulai: $e');
    }
  }

  Future<void> stop() async {
    final ch = _channel;
    _channel = null;
    _uid = null;
    if (ch != null) {
      try {
        await Supabase.instance.client.removeChannel(ch);
      } catch (e) {
        debugPrint('removeChannel gagal: $e');
      }
    }
  }

  Future<void> _muatNamaPangkalan() async {
    try {
      final list = await SupabaseService.instance.listPangkalanAktif();
      _namaPangkalan
        ..clear()
        ..addEntries(list.map((p) => MapEntry(p.id, p.namaPangkalan)));
    } catch (e) {
      debugPrint('Muat nama pangkalan gagal: $e');
    }
  }

  Future<void> _muatStatusAwalDistribusi() async {
    try {
      final rows = await Supabase.instance.client
          .from('distribusi_gas')
          .select('id, status')
          .order('created_at', ascending: false)
          .limit(100);
      for (final r in rows) {
        final id = r['id']?.toString();
        final st = r['status']?.toString();
        if (id != null && st != null) {
          _lastStatusDistribusi[id] = st;
        }
      }
    } catch (e) {
      debugPrint('Muat status awal distribusi gagal: $e');
    }
  }

  Future<void> _onDistribusiChange(PostgresChangePayload p) async {
    try {
      final n = p.newRecord;
      final o = p.oldRecord;
      final distId = n['id']?.toString();
      final newStatus = n['status']?.toString();
      if (distId == null || newStatus == null) return;

      final prevStatus = o['status']?.toString() ?? _lastStatusDistribusi[distId];
      _lastStatusDistribusi[distId] = newStatus;

      final mulaiDibagikan =
          newStatus == 'dibuka' && prevStatus != 'dibuka';
      if (!mulaiDibagikan) return;

      final notifKey = 'dist_dibuka_$distId';
      if (_sudahDinotif.contains(notifKey)) return;

      final uid = _uid;
      final agenId = n['agen_id']?.toString();
      if (uid == null || agenId == null) return;

      final follows = await SupabaseService.instance.getFollows(uid);
      if (follows[agenId] != true) return;

      _sudahDinotif.add(notifKey);

      if (!_namaPangkalan.containsKey(agenId)) await _muatNamaPangkalan();
      final nama = _namaPangkalan[agenId] ?? 'pangkalan yang Anda ikuti';
      final stok = n['stok_sisa'] ?? 0;

      await _kirim(
        id: _idFrom(distId),
        title: 'Gas dibagikan di $nama',
        body:
            'Pembagian gas telah dimulai! Stok online $stok tabung. Segera pesan sebelum habis.',
        payload: distId,
      );
    } catch (e) {
      debugPrint('_onDistribusiChange error: $e');
    }
  }

  Future<void> _onPesananUpdate(PostgresChangePayload p) async {
    try {
      final n = p.newRecord;
      final o = p.oldRecord;
      final statusBaru = n['status']?.toString();
      final statusLama = o['status']?.toString();
      if (statusLama != null && statusLama != 'sedang_otw') return;

      final kode = n['kode_booking'] ?? '';
      final id = n['id']?.toString() ?? '';
      final notifKey = 'pesanan_${id}_$statusBaru';
      if (_sudahDinotif.contains(notifKey)) return;

      if (statusBaru == 'sudah_diambil') {
        _sudahDinotif.add(notifKey);
        await _kirim(
          id: _idFrom(id),
          title: 'Gas sudah diambil',
          body: 'Pesanan $kode ditandai sudah diambil. Terima kasih!',
        );
      } else if (statusBaru == 'kedaluwarsa') {
        _sudahDinotif.add(notifKey);
        await _kirim(
          id: _idFrom(id),
          title: 'Tiket kedaluwarsa (30 menit)',
          body: 'Tiket $kode lewat batas 30 menit dan stok dikembalikan.',
        );
      } else if (statusBaru == 'dibatalkan') {
        _sudahDinotif.add(notifKey);
        await _kirim(
          id: _idFrom(id),
          title: 'Pesanan dibatalkan',
          body: 'Pesanan $kode dibatalkan. Jatah dikembalikan ke warga lain.',
        );
      }
    } catch (e) {
      debugPrint('_onPesananUpdate error: $e');
    }
  }

  Future<void> _onPesananBaru(PostgresChangePayload p) async {
    try {
      final n = p.newRecord;
      if (n['jalur'] == 'offline') return;
      await _kirim(
        id: _idFrom(n['id']),
        title: 'Pelanggan menuju lokasi',
        body: '${n['nama_pelanggan']} (${n['kode_booking']}) sedang OTW.',
      );
    } catch (e) {
      debugPrint('_onPesananBaru error: $e');
    }
  }
}
