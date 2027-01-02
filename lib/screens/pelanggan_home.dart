import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../config/app_theme.dart';
import '../models/app_user.dart';
import '../models/distribusi.dart';
import '../models/jadwal.dart';
import '../models/pangkalan.dart';
import '../models/pesanan.dart';
import '../services/lokasi_service.dart';
import '../services/onesignal_service.dart';
import '../services/realtime_notification_service.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/common_widgets.dart';
import '../widgets/jadwal_widgets.dart';
import '../widgets/logout_button.dart';
import '../widgets/peta_widgets.dart';
import 'detail_distribusi_screen.dart';
import 'tiket_otw_screen.dart';

class PelangganHome extends StatefulWidget {
  final AppUser user;
  const PelangganHome({super.key, required this.user});

  @override
  State<PelangganHome> createState() => _PelangganHomeState();
}

class _PelangganHomeState extends State<PelangganHome> {
  final _svc = SupabaseService.instance;

  int _tab = 0;
  bool _petaDibuka = false; // peta dibuat saat tab dibuka (izin lokasi diminta di sini)
  bool _loading = true;
  String? _error;
  String? _streamError;

  List<Pangkalan> _pangkalan = [];
  Set<String> _diikuti = {};
  Set<String> _notifMati = {}; // diikuti, tetapi notifikasinya dimatikan
  Map<String, List<Jadwal>> _jadwal = {};
  List<Distribusi> _distribusi = [];
  List<Pesanan> _pesanan = [];
  final Set<String> _sedangToggle = {};

  LatLng? _posisiSaya;
  bool _urutTerdekat = false;
  bool _mencariPosisi = false;
  String _cari = '';
  String _filterRiwayat = 'semua'; // semua | minggu | bulan

  StreamSubscription<List<Distribusi>>? _subDistribusi;
  StreamSubscription<List<Pesanan>>? _subPesanan;

  @override
  void initState() {
    super.initState();
    _load();
    _subscribe();
    RealtimeNotificationService.instance.setInAppListener((title, body) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.hijauTua,
            duration: const Duration(seconds: 6),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
            content: Row(
              children: [
                const Icon(Icons.campaign_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                      Text(body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.5, color: Colors.white70)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    });
  }

  @override
  void dispose() {
    RealtimeNotificationService.instance.setInAppListener(null);
    _subDistribusi?.cancel();
    _subPesanan?.cancel();
    super.dispose();
  }

  void _subscribe() {
    _subDistribusi?.cancel();
    _subPesanan?.cancel();
    _streamError = null;
    _subDistribusi = _svc.streamDistribusiPublik().listen(
      (data) {
        if (mounted) setState(() => _distribusi = data);
      },
      onError: (Object e) {
        if (mounted) setState(() => _streamError = friendlyError(e));
      },
    );
    _subPesanan = _svc.streamPesananSaya(widget.user.id).listen(
      (data) {
        if (mounted) setState(() => _pesanan = data);
      },
      onError: (Object e) {
        if (mounted) setState(() => _streamError = friendlyError(e));
      },
    );
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object>([
        _svc.listPangkalanAktif(),
        _svc.getFollows(widget.user.id),
        _svc.listJadwal(),
      ]);
      if (!mounted) return;
      final peta = <String, List<Jadwal>>{};
      for (final j in results[2] as List<Jadwal>) {
        peta.putIfAbsent(j.agenId, () => []).add(j);
      }
      setState(() {
        _pangkalan = results[0] as List<Pangkalan>;
        final follows = results[1] as Map<String, bool>;
        _diikuti = follows.keys.toSet();
        _notifMati = _diikuti.where((id) => follows[id] == false).toSet();
        _jadwal = peta;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  void _muatUlang() {
    _subscribe();
    _load();
  }

  // --- helper -------------------------------------------------------------
  Distribusi? _terbaru(String pangkalanId) {
    for (final d in _distribusi) {
      if (d.agenId == pangkalanId) return d; // urut terbaru dulu
    }
    return null;
  }

  Map<String, Distribusi> get _terbaruPerPangkalan {
    final m = <String, Distribusi>{};
    for (final d in _distribusi) {
      m.putIfAbsent(d.agenId, () => d);
    }
    return m;
  }

  List<Jadwal> _jadwalDari(String id) => _jadwal[id] ?? const [];

  Pangkalan? _pangkalanById(String id) {
    for (final p in _pangkalan) {
      if (p.id == id) return p;
    }
    return null;
  }

  Pangkalan? _pangkalanUntukPesanan(Pesanan ps) {
    for (final d in _distribusi) {
      if (d.id == ps.distribusiId) return _pangkalanById(d.agenId);
    }
    return null;
  }

  Pesanan? get _pesananAktif {
    for (final p in _pesanan) {
      if (p.sedangOtw) return p;
    }
    return null;
  }

  double? _jarakKe(Pangkalan p) {
    if (_posisiSaya == null || p.titik == null) return null;
    return LokasiService.instance.jarakMeter(_posisiSaya!, p.titik!);
  }

  // --- aksi ---------------------------------------------------------------
  Future<void> _toggleFollow(Pangkalan p) async {
    if (_sedangToggle.contains(p.id)) return;
    final mengikuti = _diikuti.contains(p.id);
    setState(() => _sedangToggle.add(p.id));
    try {
      if (mengikuti) {
        await _svc.unfollow(widget.user.id, p.id);
        await OneSignalService.instance.setFollowTag(p.id, false);
      } else {
        await _svc.follow(widget.user.id, p.id);
        await OneSignalService.instance.setFollowTag(p.id, true);
      }
      if (!mounted) return;
      setState(() {
        if (mengikuti) {
          _diikuti.remove(p.id);
        } else {
          _diikuti.add(p.id);
        }
        _notifMati.remove(p.id); // pengikut baru selalu aktif
      });
      showSnack(
          context,
          mengikuti
              ? 'Berhenti mengikuti ${p.namaPangkalan}.'
              : 'Anda akan dikabari saat ${p.namaPangkalan} membagikan gas.');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _sedangToggle.remove(p.id));
    }
  }

  Future<void> _ubahNotif(Pangkalan p, bool aktif) async {
    if (_sedangToggle.contains(p.id)) return;
    void terapkan(bool nilai) {
      if (nilai) {
        _notifMati.remove(p.id);
      } else {
        _notifMati.add(p.id);
      }
    }

    // Sakelar langsung berpindah; dikembalikan bila penyimpanan gagal.
    setState(() {
      _sedangToggle.add(p.id);
      terapkan(aktif);
    });
    try {
      await _svc.setNotifPangkalan(widget.user.id, p.id, aktif);
      await OneSignalService.instance.setFollowTag(p.id, aktif);
      if (!mounted) return;
      showSnack(
          context,
          aktif
              ? 'Notifikasi ${p.namaPangkalan} diaktifkan.'
              : 'Notifikasi ${p.namaPangkalan} dimatikan. Anda tetap mengikuti pangkalan ini.');
    } catch (e) {
      if (!mounted) return;
      setState(() => terapkan(!aktif));
      showSnack(
          context,
          '$e'.contains('notif_aktif')
              ? 'Pengaturan notifikasi belum disiapkan. Jalankan migrasi_notif_pangkalan.sql di Supabase.'
              : friendlyError(e),
          isError: true);
    } finally {
      if (mounted) setState(() => _sedangToggle.remove(p.id));
    }
  }

  Future<void> _aktifkanUrutTerdekat() async {
    if (_urutTerdekat) {
      setState(() => _urutTerdekat = false);
      return;
    }
    if (_posisiSaya == null) {
      setState(() => _mencariPosisi = true);
      final hasil = await LokasiService.instance.ambilPosisi();
      if (!mounted) return;
      setState(() => _mencariPosisi = false);
      if (!hasil.ok) {
        showSnack(context, hasil.pesan ?? 'Posisi tidak tersedia.', isError: true);
        return;
      }
      _posisiSaya = hasil.posisi;
    }
    setState(() => _urutTerdekat = true);
  }

  void _bukaDetail(Pangkalan p, Distribusi d) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => DetailDistribusiScreen(
        distribusiId: d.id,
        pangkalan: p,
        userId: widget.user.id,
        jadwal: _jadwalDari(p.id),
      ),
    ));
  }

  /// Dari peta/kartu: ke detail bila ada sesi, kalau tidak tampilkan jadwal.
  void _bukaPangkalan(Pangkalan p) {
    final d = _terbaru(p.id);
    if (d == null) {
      _bukaJadwal(p);
    } else {
      _bukaDetail(p, d);
    }
  }

  void _bukaTiket(Pesanan ps) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TiketOtwScreen(
        pesananId: ps.id,
        pangkalan: _pangkalanUntukPesanan(ps),
      ),
    ));
  }

  void _bukaJadwal(Pangkalan p) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (p.fotoUrl != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: PangkalanFoto(
                        url: p.fotoUrl,
                        width: double.infinity,
                        height: 150,
                        radius: 16),
                  ),
                Text(p.namaPangkalan,
                    style: Theme.of(ctx)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800)),
                Text(p.alamat, style: Theme.of(ctx).textTheme.bodySmall),
                const SizedBox(height: 16),
                Text('Jadwal pembagian rutin',
                    style: Theme.of(ctx)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                JadwalList(jadwal: _jadwalDari(p.id)),
                const SizedBox(height: 12),
                Text('Belum ada pembagian gas yang dibuka agen saat ini.',
                    style: Theme.of(ctx).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- kerangka -----------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SiGas'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : _muatUlang,
          ),
          const LogoutButton(),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorState(message: _error!, onRetry: _muatUlang)
              : IndexedStack(
                  index: _tab,
                  children: [
                    _tabBeranda(),
                    _petaDibuka
                        ? PetaPangkalanView(
                            pangkalan: _pangkalan,
                            distribusiTerbaru: _terbaruPerPangkalan,
                            aksiLabel: 'Lihat detail & jadwal',
                            onAksi: _bukaPangkalan,
                            posisiSaya: _posisiSaya,
                            onPosisiBaru: (p) {
                              if (mounted) setState(() => _posisiSaya = p);
                            },
                          )
                        : const SizedBox.shrink(),
                    _tabCari(),
                    _tabRiwayat(),
                  ],
                ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() {
          _tab = i;
          if (i == 1) _petaDibuka = true;
        }),
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Beranda'),
          const NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map_rounded),
              label: 'Peta'),
          const NavigationDestination(
              icon: Icon(Icons.storefront_outlined),
              selectedIcon: Icon(Icons.storefront_rounded),
              label: 'Pangkalan'),
          NavigationDestination(
              icon: Badge(
                isLabelVisible: _pesananAktif != null,
                smallSize: 9,
                child: const Icon(Icons.receipt_long_outlined),
              ),
              selectedIcon: const Icon(Icons.receipt_long_rounded),
              label: 'Riwayat'),
        ],
      ),
    );
  }

  // =======================================================================
  // TAB 1: BERANDA
  // =======================================================================
  Widget _tabBeranda() {
    final diikuti = _pangkalan.where((p) => _diikuti.contains(p.id)).toList();
    final dibuka =
        diikuti.where((p) => _terbaru(p.id)?.dibuka == true).length;
    final aktif = _pesananAktif;
    final nama = widget.user.nama.trim().split(' ').first;

    return RefreshIndicator(
      onRefresh: () async => _muatUlang(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          GradientHeader(
            judul: 'Halo, $nama',
            subjudul: 'Pantau dan amankan jatah gas elpiji Anda.',
            bawah: Row(
              children: [
                HeaderStat(nilai: '${diikuti.length}', label: 'Diikuti'),
                const SizedBox(width: 10),
                HeaderStat(nilai: '$dibuka', label: 'Gas dibuka'),
                const SizedBox(width: 10),
                HeaderStat(
                    nilai: aktif == null ? '0' : '1', label: 'Pesanan aktif'),
              ],
            ),
          ),
          if (_streamError != null)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: const Icon(Icons.wifi_off_rounded),
                title: const Text('Pembaruan real-time terputus'),
                subtitle: Text(_streamError!),
                trailing: TextButton(
                    onPressed: _muatUlang, child: const Text('Sambungkan')),
              ),
            ),
          if (aktif != null) ...[
            const SizedBox(height: 8),
            Card(
              color: AppTheme.jinggaApi.withValues(alpha: 0.12),
              child: ListTile(
                leading: const Icon(Icons.directions_walk_rounded,
                    color: AppTheme.jinggaApi),
                title: Text('Pesanan aktif ${aktif.kodeBooking}',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(_pangkalanUntukPesanan(aktif)?.namaPangkalan ??
                    'Sedang OTW ke pangkalan'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _bukaTiket(aktif),
              ),
            ),
          ],
          const SectionTitle('Pangkalan yang Anda ikuti'),
          if (diikuti.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text(
                      'Ikuti satu atau lebih pangkalan terdekat agar Anda mudah memantau saat gas dibagikan.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(200, 46)),
                      onPressed: () => setState(() => _tab = 2),
                      child: const Text('Cari pangkalan'),
                    ),
                  ],
                ),
              ),
            ),
          for (final p in diikuti) _kartuPangkalan(p),
        ],
      ),
    );
  }

  Widget _kartuPangkalan(Pangkalan p) {
    final d = _terbaru(p.id);
    final theme = Theme.of(context);
    final sorot = d?.dibuka == true;
    final jarak = _jarakKe(p);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias, // efek sentuh mengikuti sudut kartu
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: sorot
              ? AppTheme.hijauTabung
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          width: sorot ? 2 : 1,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => _bukaPangkalan(p),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AppTheme.latar,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.garisHalus),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: PangkalanFoto(url: p.fotoUrl, width: 80, height: 80, radius: 0),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.namaPangkalan,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        Text(p.alamat,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall),
                        const SizedBox(height: 6),
                        if (d == null)
                          Text('Belum ada pembagian • ketuk untuk jadwal',
                              style: theme.textTheme.bodySmall)
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              StatusChip.distribusi(d.status),
                              if (d.dibuka || d.habis)
                                Text('Sisa ${d.stokSisa} tabung',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                            ],
                          ),
                        if (jarak != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                                '${LokasiService.formatJarak(jarak)} dari Anda',
                                style: theme.textTheme.bodySmall),
                          ),
                        if (_jadwalDari(p.id).isNotEmpty) ...[
                          const SizedBox(height: 6),
                          JadwalList(jadwal: _jadwalDari(p.id), kompak: true),
                        ],
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          _sakelarNotif(p,
              padding: const EdgeInsets.symmetric(horizontal: 14)),
        ],
      ),
    );
  }

  /// Sakelar notifikasi "gas dibagikan" untuk pangkalan yang diikuti.
  Widget _sakelarNotif(Pangkalan p, {required EdgeInsetsGeometry padding}) {
    final aktif = !_notifMati.contains(p.id);
    return SwitchListTile(
      dense: true,
      contentPadding: padding,
      secondary: Icon(
        aktif
            ? Icons.notifications_active_rounded
            : Icons.notifications_off_outlined,
        color: aktif ? AppTheme.hijauTabung : AppTheme.abuNetral,
      ),
      title: Text(
        aktif ? 'Notifikasi aktif' : 'Notifikasi nonaktif',
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(aktif
          ? 'Anda dikabari saat gas dibagikan'
          : 'Anda tidak dikabari saat gas dibagikan'),
      value: aktif,
      onChanged: (v) => _ubahNotif(p, v),
    );
  }

  // =======================================================================
  // TAB 3: PANGKALAN (cari + ikuti)
  // =======================================================================
  Widget _tabCari() {
    final kata = _cari.trim().toLowerCase();
    var daftar = _pangkalan
        .where((p) =>
            kata.isEmpty ||
            p.namaPangkalan.toLowerCase().contains(kata) ||
            p.alamat.toLowerCase().contains(kata))
        .toList();
    if (_urutTerdekat && _posisiSaya != null) {
      daftar.sort((a, b) {
        final ja = _jarakKe(a);
        final jb = _jarakKe(b);
        if (ja == null && jb == null) return 0;
        if (ja == null) return 1;
        if (jb == null) return -1;
        return ja.compareTo(jb);
      });
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _cari = v),
                  decoration: const InputDecoration(
                    hintText: 'Cari pangkalan',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: _urutTerdekat ? AppTheme.hijauTabung : Colors.white,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _mencariPosisi ? null : _aktifkanUrutTerdekat,
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _urutTerdekat
                            ? AppTheme.hijauTabung
                            : AppTheme.garisHalus,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_mencariPosisi)
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _urutTerdekat
                                  ? Colors.white
                                  : AppTheme.hijauTabung,
                            ),
                          )
                        else
                          Icon(
                            Icons.near_me_rounded,
                            size: 18,
                            color: _urutTerdekat
                                ? Colors.white
                                : AppTheme.hijauTabung,
                          ),
                        const SizedBox(width: 6),
                        Text(
                          'Terdekat',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _urutTerdekat
                                ? Colors.white
                                : AppTheme.teksUtama,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              StatusChip(
                label: '${daftar.length} pangkalan',
                color: AppTheme.hijauTabung,
                icon: Icons.storefront_rounded,
              ),
              const SizedBox(width: 8),
              if (daftar.any((p) => _terbaru(p.id)?.dibuka == true))
                StatusChip(
                  label:
                      '${daftar.where((p) => _terbaru(p.id)?.dibuka == true).length} gas dibuka',
                  color: AppTheme.jinggaApi,
                  icon: Icons.local_fire_department_rounded,
                ),
            ],
          ),
        ),
        Expanded(
          child: daftar.isEmpty
              ? const EmptyState(
                  icon: Icons.storefront_outlined,
                  title: 'Pangkalan tidak ditemukan',
                  message: 'Coba kata kunci lain atau tanyakan Admin.',
                )
              : RefreshIndicator(
                  onRefresh: () async => _muatUlang(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: daftar.length,
                    itemBuilder: (context, i) => _kartuCari(daftar[i]),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _kartuCari(Pangkalan p) {
    final theme = Theme.of(context);
    final mengikuti = _diikuti.contains(p.id);
    final sibuk = _sedangToggle.contains(p.id);
    final d = _terbaru(p.id);
    final jarak = _jarakKe(p);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: (d != null && d.dibuka)
              ? AppTheme.hijauTabung
              : AppTheme.garisHalus,
          width: (d != null && d.dibuka) ? 1.8 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.latar,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.garisHalus),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: PangkalanFoto(
                      url: p.fotoUrl, width: 80, height: 80, radius: 0),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.namaPangkalan,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      Text(p.alamat,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (d != null && d.dibuka)
                            const StatusChip(
                                label: 'Gas dibagikan',
                                color: AppTheme.hijauTabung,
                                icon: Icons.campaign_rounded),
                          if (jarak != null)
                            Text(LokasiService.formatJarak(jarak),
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_jadwalDari(p.id).isNotEmpty) ...[
              const SizedBox(height: 10),
              JadwalList(jadwal: _jadwalDari(p.id), kompak: true),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(44)),
                    onPressed: () => _bukaPangkalan(p),
                    child: const Text('Detail'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: mengikuti
                      ? OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(44)),
                          onPressed: sibuk ? null : () => _toggleFollow(p),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Mengikuti'),
                        )
                      : FilledButton(
                          style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(44)),
                          onPressed: sibuk ? null : () => _toggleFollow(p),
                          child: const Text('Ikuti'),
                        ),
                ),
              ],
            ),
            if (mengikuti) ...[
              const Divider(height: 17),
              _sakelarNotif(p, padding: EdgeInsets.zero),
            ],
          ],
        ),
      ),
    );
  }

  // =======================================================================
  // TAB 4: RIWAYAT
  // =======================================================================
  Widget _tabRiwayat() {
    final now = DateTime.now();
    final awalMinggu = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    final awalBulan = DateTime(now.year, now.month, 1);

    final daftar = _pesanan.where((ps) {
      final tgl = ps.createdAt.toLocal();
      if (_filterRiwayat == 'minggu') return !tgl.isBefore(awalMinggu);
      if (_filterRiwayat == 'bulan') return !tgl.isBefore(awalBulan);
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              for (final item in const [
                ('semua', 'Semua'),
                ('minggu', 'Minggu ini'),
                ('bulan', 'Bulan ini'),
              ]) ...[
                if (item.$1 != 'semua') const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(item.$2),
                  selected: _filterRiwayat == item.$1,
                  selectedColor: AppTheme.hijauTabung,
                  backgroundColor: Colors.white,
                  checkmarkColor: Colors.white,
                  side: BorderSide(
                    color: _filterRiwayat == item.$1
                        ? AppTheme.hijauTabung
                        : AppTheme.garisHalus,
                    width: 1.2,
                  ),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: _filterRiwayat == item.$1
                        ? Colors.white
                        : AppTheme.teksUtama,
                  ),
                  onSelected: (_) => setState(() => _filterRiwayat = item.$1),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: daftar.isEmpty
              ? EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: _pesanan.isEmpty
                      ? 'Belum ada riwayat'
                      : 'Tidak ada pembelian di periode ini',
                  message: _pesanan.isEmpty
                      ? 'Pesanan "Saya OTW" Anda akan tercatat di sini.'
                      : 'Pilih filter lain untuk melihat riwayat sebelumnya.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: daftar.length,
                  itemBuilder: (context, i) {
                    final ps = daftar[i];
                    final p = _pangkalanUntukPesanan(ps);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        onTap: () => _bukaTiket(ps),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        title: Text(ps.kodeBooking,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 18)),
                        subtitle: Text(
                            '${p?.namaPangkalan ?? 'Pangkalan'}\n${Fmt.tanggalSingkat(ps.createdAt)}'),
                        isThreeLine: true,
                        trailing: StatusChip.pesanan(ps.status),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
