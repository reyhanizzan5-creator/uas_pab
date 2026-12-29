import 'package:material_ui/material_ui.dart';

import '../config/app_config.dart';
import '../config/app_theme.dart';
import '../models/distribusi.dart';
import '../models/jadwal.dart';
import '../models/pangkalan.dart';
import '../models/pesanan.dart';
import '../services/auth_service.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/common_widgets.dart';
import '../widgets/jadwal_widgets.dart';
import '../widgets/peta_widgets.dart';
import '../widgets/v4_widgets.dart';
import 'lapor_penyimpangan_screen.dart';
import 'profil_verifikasi_dialog.dart';
import 'tiket_otw_screen.dart';

class DetailDistribusiScreen extends StatefulWidget {
  final String distribusiId;
  final Pangkalan pangkalan;
  final String userId;
  final List<Jadwal> jadwal;

  const DetailDistribusiScreen({
    super.key,
    required this.distribusiId,
    required this.pangkalan,
    required this.userId,
    this.jadwal = const [],
  });

  @override
  State<DetailDistribusiScreen> createState() => _DetailDistribusiScreenState();
}

class _DetailDistribusiScreenState extends State<DetailDistribusiScreen> {
  final _svc = SupabaseService.instance;
  late final Stream<Distribusi?> _distStream;
  late final Stream<Pesanan?> _pesananStream;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _distStream = _svc.streamDistribusi(widget.distribusiId);
    _pesananStream = _svc.streamPesananSayaPadaDistribusi(
        widget.distribusiId, widget.userId);
  }

  Future<void> _sayaOtw(Distribusi d) async {
    setState(() => _busy = true);
    try {

      final uid = AuthService.instance.currentUser?.id ?? widget.userId;
      final profile = await _svc.fetchProfile(uid);
      if (!mounted) return;
      if (profile != null && !profile.identitasLengkap) {
        setState(() => _busy = false);
        final updated =
            await showVerifikasiIdentitasDialog(context, user: profile);
        if (updated == null || !mounted) return;
        setState(() => _busy = true);
      }

      if (!mounted) return;
      final ok = await confirmDialog(
        context,
        title: 'Pesan & menuju lokasi?',
        message:
            'Anda mengamankan 1 tabung dari ${widget.pangkalan.namaPangkalan}. '
            'Batas ambil tepat ${AppConfig.tiketBatasMenit} menit setelah dipesan — '
            'bila lewat, tiket hangus otomatis. Maksimal 1 tabung/hari per orang.',
        confirmLabel: 'Saya OTW',
      );
      if (!ok) return;

      final pesanan = await _svc.klaimGas(d.id);
      if (!mounted) return;
      showSnack(context,
          'Jatah diamankan! Kode ${pesanan.kodeBooking}. Ambil dalam ${AppConfig.tiketBatasMenit} menit.');
      _bukaTiket(pesanan.id);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _bukaTiket(String pesananId) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          TiketOtwScreen(pesananId: pesananId, pangkalan: widget.pangkalan),
    ));
  }

  void _lapor() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => LaporPenyimpanganScreen(pangkalan: widget.pangkalan),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.pangkalan.namaPangkalan),
        actions: [
          IconButton(
            tooltip: 'Lapor penyimpangan',
            icon: const Icon(Icons.flag_outlined),
            onPressed: _lapor,
          ),
        ],
      ),
      body: StreamBuilder<Distribusi?>(
        stream: _distStream,
        builder: (context, ds) {
          if (ds.hasError) {
            return ErrorState(
                message: 'Gagal memuat distribusi: ${friendlyError(ds.error!)}');
          }
          if (ds.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final d = ds.data;
          if (d == null) {
            return const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Distribusi tidak tersedia',
              message: 'Sesi ini belum dibuka atau sudah dihapus.',
            );
          }
          return StreamBuilder<Pesanan?>(
            stream: _pesananStream,
            builder: (context, ps) => _isi(d, ps.data),
          );
        },
      ),
    );
  }

  Widget _isi(Distribusi d, Pesanan? saya) {
    final theme = Theme.of(context);
    final bisaPesanUlang =
        saya != null && (saya.kedaluwarsa || saya.sudahLewatBatas());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.pangkalan.fotoUrl != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PangkalanFoto(
              url: widget.pangkalan.fotoUrl,
              width: double.infinity,
              height: 185,
              radius: 18,
            ),
          ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.place_outlined,
                color: AppTheme.hijauTabung),
            title: Text(widget.pangkalan.namaPangkalan,
                style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(widget.pangkalan.alamat),
          ),
        ),
        if (widget.pangkalan.titik != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: MiniPeta(titik: widget.pangkalan.titik!, height: 150),
          ),
        Card(
          margin: const EdgeInsets.only(top: 10),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Stok saat ini',
                        style: theme.textTheme.titleMedium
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
                const SizedBox(height: 12),
                Text('Dibagikan: ${Fmt.tanggalJam(d.waktuBagikan)}',
                    style: theme.textTheme.bodySmall),
                const SizedBox(height: 8),
                const InfoBanner(
                  icon: Icons.rule_rounded,
                  color: AppTheme.hijauTabung,
                  text:
                      'Maksimal 1 tabung/hari per orang lintas semua pangkalan. '
                      'Tiket aktif selama 30 menit — lewat batas otomatis hangus & stok kembali.',
                ),
              ],
            ),
          ),
        ),
        if (widget.jadwal.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(top: 10),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Jadwal pembagian rutin',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  JadwalList(jadwal: widget.jadwal),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        if (saya != null && !bisaPesanUlang) ...[
          Card(
            color: AppTheme.hijauLembut,
            child: ListTile(
              title: Text('Pesanan Anda ${saya.kodeBooking}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              trailing: StatusChip.pesanan(saya.status),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => _bukaTiket(saya.id),
            icon: const Icon(Icons.confirmation_number_outlined),
            label: const Text('Lihat tiket'),
          ),
        ] else if (d.dibuka && d.stokSisa > 0) ...[
          if (bisaPesanUlang)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: InfoBanner(
                icon: Icons.timer_off_rounded,
                color: AppTheme.jinggaApi,
                text:
                    'Tiket sebelumnya telah kedaluwarsa (lewat 30 menit). '
                    'Anda dapat memesan tiket baru selama stok masih tersedia.',
              ),
            ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.jinggaApi,
              minimumSize: const Size.fromHeight(54),
            ),
            onPressed: _busy ? null : () => _sayaOtw(d),
            icon: _busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white))
                : const Icon(Icons.directions_walk_rounded),
            label: Text(bisaPesanUlang
                ? 'Pesan Tiket Baru (Saya OTW)'
                : 'Pesan & Menuju Lokasi (Saya OTW)'),
          ),
        ] else
          FilledButton(
            onPressed: null,
            child: Text(d.habis || d.stokSisa == 0
                ? 'Kuota online habis'
                : d.selesai
                    ? 'Sesi distribusi sudah ditutup'
                    : 'Menunggu agen membagikan gas'),
          ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: _lapor,
          icon: const Icon(Icons.flag_outlined, size: 18),
          label: const Text('Laporkan penyimpangan (jual ke toko / di atas HET)'),
        ),
      ],
    );
  }
}
