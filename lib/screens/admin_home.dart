import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../config/app_theme.dart';
import '../models/app_user.dart';
import '../models/dashboard_stats.dart';
import '../models/distribusi.dart';
import '../models/pangkalan.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/avatar_pengguna.dart';
import '../widgets/common_widgets.dart';
import '../widgets/logout_button.dart';
import '../widgets/peta_widgets.dart';
import 'admin_audit_tab.dart';
import 'pangkalan_form_screen.dart';

class AdminHome extends StatefulWidget {
  final AppUser user;
  const AdminHome({super.key, required this.user});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  final _svc = SupabaseService.instance;

  int _tab = 0;
  bool _petaDibuka = false; // peta dibuat saat tab dibuka pertama kali (izin lokasi)
  bool _loading = true;
  String? _error;
  Timer? _timer;
  String _cari = '';
  String _cariUser = '';
  bool _urutUserAZ = true;

  List<Pangkalan> _pangkalan = [];
  List<AppUser> _users = [];
  DashboardStats? _stats;
  List<Distribusi> _sesi = [];

  @override
  void initState() {
    super.initState();
    _load();
    // Segarkan dashboard otomatis tiap 30 detik (tanpa memunculkan loading).
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _load(senyap: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool senyap = false}) async {
    if (!mounted) return;
    if (!senyap) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final r = await Future.wait<Object>([
        _svc.listPangkalanAdmin(),
        _svc.listUsers(),
        _svc.dashboardAdmin(),
        _svc.listSesiBerjalan(),
      ]);
      if (!mounted) return;
      setState(() {
        _pangkalan = r[0] as List<Pangkalan>;
        _users = r[1] as List<AppUser>;
        _stats = r[2] as DashboardStats;
        _sesi = r[3] as List<Distribusi>;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || senyap) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  // --- helper -------------------------------------------------------------
  AppUser? _userById(String? id) {
    if (id == null) return null;
    for (final u in _users) {
      if (u.id == id) return u;
    }
    return null;
  }

  Pangkalan? _pangkalanById(String id) {
    for (final p in _pangkalan) {
      if (p.id == id) return p;
    }
    return null;
  }

  Map<String, Distribusi> get _sesiPerPangkalan =>
      {for (final d in _sesi) d.agenId: d};

  // --- aksi ---------------------------------------------------------------
  Future<void> _tambahAtauUbah([Pangkalan? p]) async {
    final berubah = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => PangkalanFormScreen(pangkalan: p)),
    );
    if (berubah == true) {
      if (mounted) showSnack(context, 'Data pangkalan disimpan.');
      await _load();
    }
  }

  Future<void> _toggleAktif(Pangkalan p) async {
    final target = !p.statusAktif;
    final ok = await confirmDialog(
      context,
      title: target ? 'Aktifkan pangkalan?' : 'Nonaktifkan pangkalan?',
      message: target
          ? '${p.namaPangkalan} akan tampil kembali bagi pelanggan.'
          : '${p.namaPangkalan} tidak akan tampil bagi pelanggan dan agen tidak dapat membuka sesi baru.',
      confirmLabel: target ? 'Aktifkan' : 'Nonaktifkan',
      destructive: !target,
    );
    if (!ok) return;
    try {
      await _svc.setPangkalanAktif(p.id, target);
      if (mounted) {
        showSnack(context,
            target ? 'Pangkalan diaktifkan.' : 'Pangkalan dinonaktifkan.');
      }
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    }
  }

  Future<void> _hubungkanAgen(Pangkalan p) async {
    final kandidat = _users.where((u) => !u.isAdmin).toList();
    final pilihan = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Agen untuk ${p.namaPangkalan}'),
        children: [
          if (p.agenUserId != null)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(''),
              child: const Text('Lepas agen dari pangkalan ini',
                  style: TextStyle(color: AppTheme.merahBatal)),
            ),
          if (kandidat.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Belum ada pengguna lain yang terdaftar.'),
            ),
          for (final u in kandidat)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(u.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(u.nama,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('${u.email} • ${u.role}',
                      style: Theme.of(ctx).textTheme.bodySmall),
                ],
              ),
            ),
        ],
      ),
    );
    if (pilihan == null) return;
    try {
      await _svc.assignAgen(p.id, pilihan.isEmpty ? null : pilihan);
      if (mounted) {
        showSnack(
            context,
            pilihan.isEmpty
                ? 'Agen dilepas dari pangkalan.'
                : 'Akun agen berhasil dihubungkan.');
      }
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    }
  }

  // --- kerangka -----------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SiGas • Admin'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : () => _load(),
          ),
          const LogoutButton(),
        ],
      ),
      floatingActionButton: _tab == 1
          ? FloatingActionButton.extended(
              onPressed: () => _tambahAtauUbah(),
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Tambah pangkalan'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : IndexedStack(
                  index: _tab,
                  children: [
                    _tabDashboard(),
                    _tabPangkalan(),
                    _petaDibuka
                        ? PetaPangkalanView(
                            pangkalan: _pangkalan,
                            distribusiTerbaru: _sesiPerPangkalan,
                            aksiLabel: 'Ubah data pangkalan',
                            onAksi: _tambahAtauUbah,
                          )
                        : const SizedBox.shrink(),
                    _tabPengguna(),
                    AdminAuditTab(onChanged: () => _load(senyap: true)),
                  ],
                ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() {
          _tab = i;
          if (i == 2) _petaDibuka = true;
        }),
        destinations: [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard_rounded),
              label: 'Dashboard'),
          NavigationDestination(
              icon: Icon(Icons.storefront_outlined),
              selectedIcon: Icon(Icons.storefront_rounded),
              label: 'Pangkalan'),
          NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map_rounded),
              label: 'Peta'),
          NavigationDestination(
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people_rounded),
              label: 'Pengguna'),
          NavigationDestination(
              icon: Badge(
                isLabelVisible:
                    ((_stats?.batchPerluAudit ?? 0) + (_stats?.laporanBaru ?? 0)) > 0,
                label: Text(
                    '${(_stats?.batchPerluAudit ?? 0) + (_stats?.laporanBaru ?? 0)}'),
                child: Icon(Icons.fact_check_outlined),
              ),
              selectedIcon: Icon(Icons.fact_check_rounded),
              label: 'Audit'),
        ],
      ),
    );
  }

  // =======================================================================
  // TAB 1: DASHBOARD
  // =======================================================================
  Widget _tabDashboard() {
    final s = _stats;
    if (s == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final nama = widget.user.nama.trim().split(' ').first;
    final tanggal =
        DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(DateTime.now());
    final maksTop = s.realisasi.fold<int>(0, (a, b) => b.diambil > a ? b.diambil : a);

    return RefreshIndicator(
      onRefresh: () => _load(senyap: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          GradientHeader(
            judul: 'Halo, $nama',
            subjudul: tanggal,
            icon: Icons.admin_panel_settings_rounded,
            bawah: Row(
              children: [
                HeaderStat(nilai: '${s.sesiBerjalan}', label: 'Sesi berjalan'),
                const SizedBox(width: 10),
                HeaderStat(nilai: '${s.pesananOtw}', label: 'Sedang OTW'),
                const SizedBox(width: 10),
                HeaderStat(nilai: '${s.stokTersisaLive}', label: 'Stok tersisa'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 170,
            ),
            children: [
              StatCard(
                icon: Icons.storefront_rounded,
                nilai: '${s.pangkalanAktif}/${s.pangkalanTotal}',
                label: 'Pangkalan aktif',
                warna: AppTheme.hijauTabung,
                catatan: '${s.sesiTotal} sesi tercatat',
              ),
              StatCard(
                icon: Icons.badge_rounded,
                nilai: '${s.agenTotal}',
                label: 'Agen gas',
                warna: AppTheme.jinggaApi,
                catatan: s.pangkalanTanpaAgen == 0
                    ? 'Semua pangkalan punya agen'
                    : '${s.pangkalanTanpaAgen} pangkalan tanpa agen',
              ),
              StatCard(
                icon: Icons.groups_rounded,
                nilai: '${s.pelangganTotal}',
                label: 'Pelanggan',
                warna: AppTheme.biruPosisi,
                catatan: '${s.followTotal} follow aktif',
              ),
              StatCard(
                icon: Icons.local_fire_department_rounded,
                nilai: '${s.pesananDiambil}',
                label: 'Tabung terdistribusi',
                warna: AppTheme.merahBatal,
                catatan: 'dari ${s.pesananTotal} pesanan',
              ),
            ],
          ),
          const SectionTitle('Status pesanan'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SegmentBar(data: [
                SegmentData('Diambil', s.pesananDiambil, AppTheme.hijauTabung),
                SegmentData('Sedang OTW', s.pesananOtw, AppTheme.jinggaApi),
                SegmentData('Dibatalkan', s.pesananBatal, AppTheme.merahBatal),
              ]),
            ),
          ),
          const SectionTitle('7 hari terakhir'),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MiniBarChart(data: s.harian),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.circle, size: 10, color: AppTheme.hijauTabung),
                      const SizedBox(width: 6),
                      Text('Diambil', style: theme.textTheme.bodySmall),
                      const SizedBox(width: 16),
                      Icon(Icons.circle, size: 10, color: AppTheme.merahBatal),
                      const SizedBox(width: 6),
                      Text('Dibatalkan', style: theme.textTheme.bodySmall),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SectionTitle('Sesi berlangsung (${_sesi.length})'),
          if (_sesi.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Tidak ada sesi distribusi yang sedang berjalan.'),
              ),
            ),
          for (final d in _sesi) _kartuSesi(d),
          const SectionTitle('Realisasi distribusi pangkalan'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: s.realisasi.isEmpty
                  ? const Text('Belum ada data.')
                  : Column(
                      children: [
                        for (var i = 0; i < s.realisasi.length; i++)
                          RankRow(
                            urutan: i + 1,
                            nama: s.realisasi[i].nama,
                            nilai: s.realisasi[i].diambil,
                            maks: maksTop,
                          ),
                      ],
                    ),
            ),
          ),
          const SectionTitle('Perlu perhatian'),
          Card(child: _perluPerhatian(s)),
        ],
      ),
    );
  }

  Widget _kartuSesi(Distribusi d) {
    final p = _pangkalanById(d.agenId);
    final rasio =
        d.stokAwal == 0 ? 0.0 : (d.stokSisa / d.stokAwal).clamp(0.0, 1.0).toDouble();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(p?.namaPangkalan ?? 'Pangkalan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15)),
                ),
                StatusChip.distribusi(d.status),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: rasio,
                minHeight: 8,
                color: d.habis ? AppTheme.jinggaApi : AppTheme.hijauTabung,
                backgroundColor: AppTheme.hijauTabung.withValues(alpha: 0.1),
              ),
            ),
            const SizedBox(height: 6),
            Text(
                'Sisa ${d.stokSisa} dari ${d.stokAwal} tabung • ${Fmt.tanggalSingkat(d.waktuBagikan)}',
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  Widget _perluPerhatian(DashboardStats s) {
    final item = <Widget>[];
    void tambah(int n, IconData icon, String teks) {
      if (n <= 0) return;
      item.add(ListTile(
        leading: Icon(icon, color: AppTheme.jinggaApi),
        title: Text('$n $teks'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => setState(() => _tab = 1),
      ));
    }

    tambah(s.pangkalanTanpaAgen, Icons.person_off_outlined,
        'pangkalan belum punya agen');
    tambah(s.pangkalanTanpaLokasi, Icons.location_off_outlined,
        'pangkalan belum diatur lokasinya');
    tambah(s.pangkalanTanpaFoto, Icons.no_photography_outlined,
        'pangkalan belum punya foto');
    if (s.batchPerluAudit > 0) {
      item.add(ListTile(
        leading: const Icon(Icons.warning_amber_rounded, color: AppTheme.merahBatal),
        title: Text('${s.batchPerluAudit} batch selisih / perlu audit'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => setState(() => _tab = 4),
      ));
    }
    if (s.laporanBaru > 0) {
      item.add(ListTile(
        leading: const Icon(Icons.flag_rounded, color: AppTheme.merahBatal),
        title: Text('${s.laporanBaru} laporan penyimpangan baru'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => setState(() => _tab = 4),
      ));
    }

    if (item.isEmpty) {
      return const ListTile(
        leading: Icon(Icons.verified_rounded, color: AppTheme.hijauTabung),
        title: Text('Semua data pangkalan sudah lengkap'),
      );
    }
    return Column(children: item);
  }

  // =======================================================================
  // TAB 2: PANGKALAN
  // =======================================================================
  Widget _tabPangkalan() {
    final kata = _cari.trim().toLowerCase();
    final daftar = _pangkalan
        .where((p) =>
            kata.isEmpty ||
            p.namaPangkalan.toLowerCase().contains(kata) ||
            p.alamat.toLowerCase().contains(kata))
        .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => _cari = v),
            decoration: const InputDecoration(
              hintText: 'Cari nama atau alamat pangkalan',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
        ),
        Expanded(
          child: _pangkalan.isEmpty
              ? const EmptyState(
                  icon: Icons.storefront_outlined,
                  title: 'Belum ada pangkalan',
                  message:
                      'Tambahkan pangkalan gas, atur lokasi & foto, lalu hubungkan akun agennya.',
                )
              : RefreshIndicator(
                  onRefresh: () => _load(senyap: true),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    itemCount: daftar.length,
                    itemBuilder: (context, i) => _kartuPangkalan(daftar[i]),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _kartuPangkalan(Pangkalan p) {
    final agen = _userById(p.agenUserId);
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _tambahAtauUbah(p),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PangkalanFoto(url: p.fotoUrl, width: 84, height: 84, radius: 16),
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
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        StatusChip(
                          label: p.statusAktif ? 'Aktif' : 'Nonaktif',
                          color: p.statusAktif
                              ? AppTheme.hijauTabung
                              : AppTheme.merahBatal,
                        ),
                        StatusChip(
                          label: p.punyaLokasi ? 'Lokasi' : 'Tanpa lokasi',
                          color: p.punyaLokasi
                              ? AppTheme.biruPosisi
                              : AppTheme.jinggaApi,
                          icon: p.punyaLokasi
                              ? Icons.place_rounded
                              : Icons.location_off_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.badge_outlined, size: 15),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            agen == null ? 'Belum ada agen' : agen.nama,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: agen == null ? AppTheme.jinggaApi : null,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  switch (v) {
                    case 'ubah':
                      _tambahAtauUbah(p);
                    case 'agen':
                      _hubungkanAgen(p);
                    case 'aktif':
                      _toggleAktif(p);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'ubah', child: Text('Ubah data')),
                  const PopupMenuItem(
                      value: 'agen', child: Text('Hubungkan agen')),
                  PopupMenuItem(
                      value: 'aktif',
                      child: Text(p.statusAktif ? 'Nonaktifkan' : 'Aktifkan')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =======================================================================
  // TAB 4: PENGGUNA
  // =======================================================================
  List<AppUser> _filterDanUrutUser(List<AppUser> sumber) {
    final kata = _cariUser.trim().toLowerCase();
    final hasil = sumber.where((u) {
      if (kata.isEmpty) return true;
      return u.nama.toLowerCase().contains(kata) ||
          u.email.toLowerCase().contains(kata);
    }).toList();
    hasil.sort((a, b) {
      final cmp = a.nama.toLowerCase().compareTo(b.nama.toLowerCase());
      return _urutUserAZ ? cmp : -cmp;
    });
    return hasil;
  }

  Widget _tabPengguna() {
    final admin = _users.where((u) => u.isAdmin).toList();
    final agen = _users.where((u) => u.isAgen).toList();
    final pelanggan = _users.where((u) => u.isPelanggan).toList();

    Widget daftar(List<AppUser> semuaRole, String labelRole, String kosong) {
      final isi = _filterDanUrutUser(semuaRole);
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => _cariUser = v),
                    decoration: InputDecoration(
                      hintText: 'Cari nama $labelRole...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      isDense: true,
                      suffixIcon: _cariUser.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () => setState(() => _cariUser = ''),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _urutUserAZ = !_urutUserAZ),
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.garisHalus),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _urutUserAZ
                                ? Icons.sort_by_alpha_rounded
                                : Icons.sort_by_alpha_rounded,
                            size: 18,
                            color: AppTheme.hijauTabung,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _urutUserAZ ? 'A–Z' : 'Z–A',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: AppTheme.teksUtama,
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
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(
              children: [
                StatusChip(
                  label: 'Total $labelRole: ${semuaRole.length}',
                  color: switch (labelRole) {
                    'Admin' => AppTheme.merahBatal,
                    'Agen' => AppTheme.jinggaApi,
                    _ => AppTheme.hijauTabung,
                  },
                ),
                if (_cariUser.trim().isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    'Ditemukan: ${isi.length}',
                    style: const TextStyle(
                        fontSize: 12, color: AppTheme.teksSekunder),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _load(senyap: true),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                children: [
                  if (isi.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 40),
                      child: EmptyState(
                        icon: Icons.people_outline,
                        title: _cariUser.trim().isEmpty
                            ? kosong
                            : 'Pengguna tidak ditemukan',
                        message: _cariUser.trim().isEmpty
                            ? 'Tarik ke bawah untuk memuat ulang.'
                            : 'Coba kata kunci nama yang lain.',
                      ),
                    ),
                  for (final u in isi) _barisPengguna(u),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const Material(
            color: Colors.white,
            child: TabBar(
              labelStyle: TextStyle(fontWeight: FontWeight.w800),
              tabs: [
                Tab(text: 'Admin'),
                Tab(text: 'Agen'),
                Tab(text: 'Pelanggan'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                daftar(admin, 'Admin', 'Belum ada admin'),
                daftar(agen, 'Agen', 'Belum ada agen'),
                daftar(pelanggan, 'Pelanggan', 'Belum ada pelanggan'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _barisPengguna(AppUser u) {
    final warna = switch (u.role) {
      'admin' => AppTheme.merahBatal,
      'agen' => AppTheme.jinggaApi,
      _ => AppTheme.hijauTabung,
    };
    return Card(
      child: ListTile(
        leading: AvatarPengguna(url: u.fotoUrl, nama: u.nama, warna: warna),
        title: Text(u.nama, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(u.email),
        trailing: StatusChip(label: u.role, color: warna),
      ),
    );
  }
}
