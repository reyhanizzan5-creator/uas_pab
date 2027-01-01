import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';
import '../models/app_user.dart';
import '../models/distribusi.dart';
import '../models/pangkalan.dart';
import '../models/pesanan.dart';
import '../services/foto_service.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/common_widgets.dart';
import '../widgets/logout_button.dart';
import '../widgets/pesanan_agen_list.dart';
import '../widgets/peta_widgets.dart';
import '../widgets/v4_widgets.dart';
import 'batch_agen_tab.dart';
import 'jadwal_agen_screen.dart';
import 'offline_warga_sheet.dart';

class AgenHome extends StatefulWidget {
  final AppUser user;
  const AgenHome({super.key, required this.user});

  @override
  State<AgenHome> createState() => _AgenHomeState();
}

class _AgenHomeState extends State<AgenHome> {
  final _svc = SupabaseService.instance;

  int _tab = 0;
  Pangkalan? _pangkalan;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _streamError;
  int? _jumlahFollower;

  List<Distribusi> _distribusi = [];
  List<Pesanan> _pesanan = [];
  StreamSubscription<List<Distribusi>>? _subDist;
  StreamSubscription<List<Pesanan>>? _subPesanan;
  String? _pesananDistId;

  Distribusi? get _aktif {
    for (final d in _distribusi) {
      if (d.aktif) return d;
    }
    return null;
  }

  int get _jumlahOtw => _pesanan.where((p) => p.sedangOtw).length;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _subDist?.cancel();
    _subPesanan?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await _svc.getPangkalanMilikku(widget.user.id);
      int? follower;
      if (p != null) {
        try {
          follower = await _svc.jumlahFollower();
        } catch (_) {
          follower = null; // tidak kritis
        }
      }
      if (!mounted) return;
      setState(() {
        _pangkalan = p;
        _jumlahFollower = follower;
        _loading = false;
      });
      if (p != null) _subscribeDistribusi(p.id);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  Future<void> _muatPangkalanSaja() async {
    try {
      final p = await _svc.getPangkalanMilikku(widget.user.id);
      if (mounted) setState(() => _pangkalan = p);
    } catch (_) {}
  }

  void _subscribeDistribusi(String pangkalanId) {
    _subDist?.cancel();
    _streamError = null;
    _subDist = _svc.streamDistribusiAgen(pangkalanId).listen(
      (data) {
        if (!mounted) return;
        setState(() => _distribusi = data);
        _sinkronPesanan();
      },
      onError: (Object e) {
        if (mounted) setState(() => _streamError = friendlyError(e));
      },
    );
  }

  /// Berlangganan pesanan hanya untuk sesi yang sudah disiarkan.
  void _sinkronPesanan() {
    final a = _aktif;
    final id = (a != null && !a.dijadwalkan) ? a.id : null;
    if (id == _pesananDistId) return;
    _subPesanan?.cancel();
    _pesananDistId = id;
    if (id == null) {
      setState(() => _pesanan = []);
      return;
    }
    _subPesanan = _svc.streamPesananByDistribusi(id).listen(
      (data) {
        if (mounted) setState(() => _pesanan = data);
      },
      onError: (Object e) {
        if (mounted) setState(() => _streamError = friendlyError(e));
      },
    );
  }

  // --- aksi sesi ----------------------------------------------------------
  Future<void> _bukaSesi() async {
    final input = await showDialog<_SesiInput>(
      context: context,
      builder: (_) => const _BukaSesiDialog(),
    );
    if (input == null) return;
    setState(() => _busy = true);
    try {
      await _svc.buatDistribusi(stok: input.stok, waktu: input.waktu, kuotaOffline: input.kuotaOffline);
      if (mounted) {
        showSnack(context,
            'Sesi dibuat. Tekan "Bagikan Gas" saat gas siap dibagikan.');
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _bagikan(Distribusi d) async {
    final p = _pangkalan!;
    final ok = await confirmDialog(
      context,
      title: 'Bagikan gas sekarang?',
      message:
          'Pengikut ${p.namaPangkalan} yang notifikasinya aktif akan diberi tahu bahwa pembagian gas telah dimulai. '
          'Stok online dibuka: ${d.stokSisa} tabung.',
      confirmLabel: 'Bagikan Gas',
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await _svc.bagikanGas(d.id);
      if (mounted) {
        showSnack(context,
            'Gas dibuka! Notifikasi dikirim ke pengikut ${p.namaPangkalan} yang mengaktifkannya.');
        setState(() => _tab = 1); // lanjut memantau pesanan
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _tutup(Distribusi d) async {
    final ok = await confirmDialog(
      context,
      title: d.dijadwalkan ? 'Batalkan sesi?' : 'Tutup distribusi?',
      message: d.dijadwalkan
          ? 'Sesi belum disiarkan dan akan dibatalkan.'
          : 'Sesi ditutup. Pesanan yang masih berstatus Sedang OTW akan dibatalkan otomatis.',
      confirmLabel: d.dijadwalkan ? 'Batalkan sesi' : 'Tutup',
      destructive: true,
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await _svc.tutupDistribusi(d.id);
      if (mounted) showSnack(context, 'Sesi distribusi ditutup.');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // --- aksi foto ----------------------------------------------------------
  Future<void> _gantiFoto() async {
    final p = _pangkalan;
    if (p == null) return;
    try {
      final foto = await FotoService.pilihDariGaleri();
      if (foto == null) return;
      setState(() => _busy = true);
      await FotoService.ganti(
          pangkalanId: p.id, foto: foto, fotoLama: p.fotoPath);
      await _muatPangkalanSaja();
      if (mounted) showSnack(context, 'Foto pangkalan diperbarui.');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _hapusFoto() async {
    final p = _pangkalan;
    if (p == null || p.fotoPath == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Hapus foto?',
      message: 'Foto pangkalan akan dihapus.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await FotoService.hapus(pangkalanId: p.id, fotoLama: p.fotoPath);
      await _muatPangkalanSaja();
      if (mounted) showSnack(context, 'Foto dihapus.');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // --- kerangka -----------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final p = _pangkalan;
    final punyaPangkalan = !_loading && _error == null && p != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SiGas • Agen'),
        actions: const [LogoutButton()],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : p == null
                  ? EmptyState(
                      icon: Icons.link_off_rounded,
                      title: 'Belum terhubung ke pangkalan',
                      message:
                          'Minta Admin menghubungkan akun ${widget.user.email} ke pangkalan Anda.',
                      action: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(160, 44)),
                        onPressed: _load,
                        child: const Text('Periksa lagi'),
                      ),
                    )
                  : IndexedStack(
                      index: _tab,
                      children: [
                        _tabSesi(p),
                        _tabPesanan(),
                        BatchAgenTab(pangkalan: p),
                        _tabPangkalan(p),
                      ],
                    ),
      bottomNavigationBar: punyaPangkalan
          ? NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                const NavigationDestination(
                    icon: Icon(Icons.local_fire_department_outlined),
                    selectedIcon: Icon(Icons.local_fire_department_rounded),
                    label: 'Sesi'),
                NavigationDestination(
                    icon: Badge(
                      isLabelVisible: _jumlahOtw > 0,
                      label: Text('$_jumlahOtw'),
                      child: const Icon(Icons.receipt_long_outlined),
                    ),
                    selectedIcon: const Icon(Icons.receipt_long_rounded),
                    label: 'Pesanan'),
                const NavigationDestination(
                    icon: Icon(Icons.local_shipping_outlined),
                    selectedIcon: Icon(Icons.local_shipping_rounded),
                    label: 'Batch'),
                const NavigationDestination(
                    icon: Icon(Icons.storefront_outlined),
                    selectedIcon: Icon(Icons.storefront_rounded),
                    label: 'Pangkalan'),
              ],
            )
          : null,
    );
  }

  Widget _bannerGalat() {
    if (_streamError == null) return const SizedBox.shrink();
    return Card(
      color: Theme.of(context).colorScheme.errorContainer,
      child: ListTile(
        leading: const Icon(Icons.wifi_off_rounded),
        title: const Text('Pembaruan real-time terputus'),
        subtitle: Text(_streamError!),
        trailing: TextButton(onPressed: _load, child: const Text('Sambungkan')),
      ),
    );
  }

  // =======================================================================
  // TAB 1: SESI
  // =======================================================================
  Widget _tabSesi(Pangkalan p) {
    final aktif = _aktif;
    final riwayat = _distribusi.where((d) => !d.aktif).take(8).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        GradientHeader(
          judul: p.namaPangkalan,
          subjudul: p.alamat,
          icon: Icons.storefront_rounded,
          bawah: Row(
            children: [
              HeaderStat(
                  nilai: _jumlahFollower == null ? '-' : '$_jumlahFollower',
                  label: 'Pengikut'),
              const SizedBox(width: 10),
              HeaderStat(
                  nilai: aktif == null ? '-' : '${aktif.stokSisa}',
                  label: 'Stok sisa'),
              const SizedBox(width: 10),
              HeaderStat(nilai: '$_jumlahOtw', label: 'Sedang OTW'),
            ],
          ),
        ),
        _bannerGalat(),
        const SizedBox(height: 8),
        if (aktif == null) _kartuKosong(p) else _kartuSesi(aktif),
        JadwalRingkasSection(pangkalan: p),
        if (riwayat.isNotEmpty) ...[
          const SectionTitle('Riwayat sesi'),
          for (final d in riwayat)
            Card(
              child: ListTile(
                leading: const Icon(Icons.history_rounded),
                title: Text(
                    '${d.stokAwal} tabung • ${Fmt.tanggalSingkat(d.waktuBagikan)}'),
                subtitle: Text('Sisa akhir: ${d.stokSisa} tabung'),
                trailing: StatusChip.distribusi(d.status),
              ),
            ),
        ],
      ],
    );
  }

  Widget _kartuKosong(Pangkalan p) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Belum ada sesi distribusi aktif',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text(
                'Buka sesi dengan jumlah stok, lalu tekan "Bagikan Gas" untuk memberi tahu pelanggan.'),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: (_busy || !p.statusAktif) ? null : _bukaSesi,
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('Buka sesi distribusi'),
            ),
            if (!p.statusAktif)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Pangkalan dinonaktifkan oleh Admin.',
                    style: TextStyle(color: AppTheme.merahBatal)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _kartuSesi(Distribusi d) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Sesi distribusi',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800)),
                const Spacer(),
                StatusChip.distribusi(d.status),
              ],
            ),
            const SizedBox(height: 12),
            DualPoolMeter(
              onlineSisa: d.stokSisa,
              onlineAwal: d.kuotaOnline,
              offlineSisa: d.stokOfflineSisa,
              offlineAwal: d.kuotaOffline,
            ),
            if (d.dibuka || d.habis) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.unguOffline,
                  side: const BorderSide(color: AppTheme.unguOffline),
                ),
                onPressed: _busy || d.stokOfflineSisa <= 0
                    ? null
                    : () async {
                        final res = await showJualOfflineSheet(
                          context,
                          distribusi: d,
                        );
                        if (res != null && mounted) {
                          showSnack(context,
                              'Warga offline dicatat: ${res.kodeBooking} (${res.namaPelanggan}).');
                        }
                      },
                icon: const Icon(Icons.diversity_3_rounded),
                label: Text(
                  d.stokOfflineSisa > 0
                      ? 'Layani Warga Offline / Gaptek (sisa ${d.stokOfflineSisa})'
                      : 'Kuota Offline Habis',
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text('Waktu pembagian: ${Fmt.tanggalJam(d.waktuBagikan)}'),
            const SizedBox(height: 16),
            if (d.dijadwalkan) ...[
              FilledButton.icon(
                onPressed: _busy ? null : () => _bagikan(d),
                icon: const Icon(Icons.campaign_rounded),
                label: const Text('Bagikan Gas'),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.merahBatal,
                side: const BorderSide(color: AppTheme.merahBatal),
              ),
              onPressed: _busy ? null : () => _tutup(d),
              icon: const Icon(Icons.stop_circle_outlined),
              label: Text(d.dijadwalkan ? 'Batalkan sesi' : 'Tutup distribusi'),
            ),
          ],
        ),
      ),
    );
  }

  // =======================================================================
  // TAB 2: PESANAN
  // =======================================================================
  Widget _tabPesanan() {
    final a = _aktif;
    if (a == null) {
      return EmptyState(
        icon: Icons.inbox_outlined,
        title: 'Belum ada sesi berjalan',
        message: 'Buka sesi di tab Sesi untuk mulai menerima pesanan.',
        action: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(190, 46)),
          onPressed: () => setState(() => _tab = 0),
          icon: const Icon(Icons.local_fire_department_rounded),
          label: const Text('Buka tab Sesi'),
        ),
      );
    }
    if (a.dijadwalkan) {
      return EmptyState(
        icon: Icons.campaign_outlined,
        title: 'Sesi belum disiarkan',
        message: 'Tekan "Bagikan Gas" di tab Sesi agar pelanggan dapat memesan.',
        action: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(190, 46)),
          onPressed: () => setState(() => _tab = 0),
          icon: const Icon(Icons.campaign_rounded),
          label: const Text('Siarkan di tab Sesi'),
        ),
      );
    }
    return Column(
      children: [
        if (_streamError != null) _bannerGalat(),
        Expanded(child: PesananAgenList(pesanan: _pesanan)),
      ],
    );
  }

  // =======================================================================
  // TAB 4: PANGKALAN (foto, lokasi, info)
  // =======================================================================
  Widget _tabPangkalan(Pangkalan p) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.garisHalus),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              PangkalanFoto(
                url: p.fotoUrl,
                width: double.infinity,
                height: 200,
                radius: 0,
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: (p.statusAktif
                            ? AppTheme.hijauTabung
                            : AppTheme.merahBatal)
                        .withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    p.statusAktif ? 'Aktif' : 'Nonaktif',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.hijauTabung,
                ),
                onPressed: _busy ? null : _gantiFoto,
                icon: const Icon(Icons.add_a_photo_outlined, size: 19),
                label: Text(p.fotoPath == null ? 'Unggah foto' : 'Ganti foto'),
              ),
            ),
            if (p.fotoPath != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.merahBatal,
                  ),
                  onPressed: _busy ? null : _hapusFoto,
                  icon: const Icon(Icons.delete_outline_rounded, size: 19),
                  label: const Text('Hapus foto'),
                ),
              ),
            ],
          ],
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          ),
        const SectionTitle('Informasi pangkalan'),
        Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppTheme.garisHalus),
          ),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.storefront_rounded,
                    color: AppTheme.hijauTabung),
                title: const Text('Nama pangkalan',
                    style:
                        TextStyle(fontSize: 12, color: AppTheme.teksSekunder)),
                subtitle: Text(p.namaPangkalan,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.teksUtama)),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.place_outlined,
                    color: AppTheme.hijauTabung),
                title: const Text('Alamat lengkap',
                    style:
                        TextStyle(fontSize: 12, color: AppTheme.teksSekunder)),
                subtitle: Text(p.alamat,
                    style: const TextStyle(
                        fontSize: 14, color: AppTheme.teksUtama)),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.verified_outlined,
                    color: AppTheme.hijauTabung),
                title: const Text('Status operasional',
                    style:
                        TextStyle(fontSize: 12, color: AppTheme.teksSekunder)),
                trailing: StatusChip(
                  label: p.statusAktif ? 'Aktif' : 'Nonaktif',
                  color: p.statusAktif
                      ? AppTheme.hijauTabung
                      : AppTheme.merahBatal,
                ),
              ),
              if (_jumlahFollower != null) ...[
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.groups_rounded,
                      color: AppTheme.biruPosisi),
                  title: const Text('Pengikut aktif',
                      style: TextStyle(
                          fontSize: 12, color: AppTheme.teksSekunder)),
                  trailing: Text(
                    '$_jumlahFollower warga',
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.biruPosisi),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SectionTitle('Lokasi di peta'),
        Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppTheme.garisHalus),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (p.titik != null)
                MiniPeta(titik: p.titik!, height: 200)
              else
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                      'Lokasi pangkalan belum diatur. Minta Admin mengatur lokasi agar pangkalan tampil di peta pelanggan.'),
                ),
              Container(
                color: AppTheme.latar,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.lock_outline_rounded,
                        size: 16, color: AppTheme.teksSekunder),
                    const SizedBox(width: 6),
                    Text('Titik lokasi hanya dapat diubah oleh Admin.',
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SesiInput {
  final int stok;
  final int kuotaOffline;
  final DateTime waktu;
  const _SesiInput(this.stok, this.kuotaOffline, this.waktu);
}

class _BukaSesiDialog extends StatefulWidget {
  const _BukaSesiDialog();

  @override
  State<_BukaSesiDialog> createState() => _BukaSesiDialogState();
}

class _BukaSesiDialogState extends State<_BukaSesiDialog> {
  final _formKey = GlobalKey<FormState>();
  final _stok = TextEditingController();
  final _kuotaOffline = TextEditingController(text: '0');
  DateTime _waktu = DateTime.now();

  @override
  void dispose() {
    _stok.dispose();
    _kuotaOffline.dispose();
    super.dispose();
  }

  Future<void> _pilihWaktu() async {
    final tgl = await showDatePicker(
      context: context,
      initialDate: _waktu,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (tgl == null || !mounted) return;
    final jam = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_waktu),
    );
    if (jam == null || !mounted) return;
    setState(() {
      _waktu = DateTime(tgl.year, tgl.month, tgl.day, jam.hour, jam.minute);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Buka sesi distribusi'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _stok,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Jumlah stok awal (tabung)',
                prefixIcon: Icon(Icons.propane_tank_outlined),
              ),
              validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                if (n == null) return 'Masukkan angka yang valid';
                if (n <= 0) return 'Stok harus lebih dari 0';
                if (n > 10000) return 'Stok terlalu besar';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _kuotaOffline,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Cadangkan kuota warga offline/gaptek',
                helperText: 'Rekomendasi: 30% dari stok awal (tidak bisa dipesan via HP)',
                prefixIcon: Icon(Icons.diversity_3_rounded),
              ),
              validator: (v) {
                final off = int.tryParse((v ?? '').trim()) ?? -1;
                final total = int.tryParse(_stok.text.trim()) ?? 0;
                if (off < 0) return 'Angka tidak valid';
                if (total > 0 && off >= total) {
                  return 'Harus lebih kecil dari stok awal';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_rounded),
              title: Text(Fmt.tanggalJam(_waktu)),
              subtitle: const Text('Waktu pembagian'),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: _pilihWaktu,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context)
                .pop(_SesiInput(int.parse(_stok.text.trim()), int.tryParse(_kuotaOffline.text.trim()) ?? 0, _waktu));
          },
          child: const Text('Buat sesi'),
        ),
      ],
    );
  }
}
