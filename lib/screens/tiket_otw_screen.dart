import 'dart:async';
import 'package:material_ui/material_ui.dart';

import '../config/app_config.dart';
import '../config/app_theme.dart';
import '../models/pangkalan.dart';
import '../models/pesanan.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/common_widgets.dart';
import '../widgets/v4_widgets.dart';

class TiketOtwScreen extends StatefulWidget {
  final String pesananId;
  final Pangkalan? pangkalan;

  const TiketOtwScreen({super.key, required this.pesananId, this.pangkalan});

  @override
  State<TiketOtwScreen> createState() => _TiketOtwScreenState();
}

class _TiketOtwScreenState extends State<TiketOtwScreen> {
  final _svc = SupabaseService.instance;
  late final Stream<Pesanan?> _stream;
  Timer? _syncTimer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _stream = _svc.streamPesananById(widget.pesananId);

    _syncTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _svc.kadaluarsakanOtomatis(),
    );
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  Future<void> _batalkan(Pesanan p) async {
    final ok = await confirmDialog(
      context,
      title: 'Batalkan pesanan?',
      message:
          'Jatah ${p.kodeBooking} akan dikembalikan ke warga lain. '
          'Anda tidak bisa memesan lagi hari ini bila sudah melewati batas.',
      confirmLabel: 'Batalkan',
      destructive: true,
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await _svc.batalkanPesanan(p.id);
      if (mounted) showSnack(context, 'Pesanan dibatalkan.');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tiket OTW')),
      body: StreamBuilder<Pesanan?>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return ErrorState(
                message: 'Gagal memuat tiket: ${friendlyError(snap.error!)}');
          }
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final p = snap.data;
          if (p == null) {
            return const EmptyState(
              icon: Icons.confirmation_number_outlined,
              title: 'Tiket tidak ditemukan',
              message: 'Pesanan ini tidak tersedia atau bukan milik Anda.',
            );
          }
          return _isi(p);
        },
      ),
    );
  }

  Widget _isi(Pesanan p) {
    final theme = Theme.of(context);
    final lewatBatas = p.kedaluwarsa || p.sudahLewatBatas();
    final warna = lewatBatas
        ? AppTheme.abuNetral
        : p.sedangOtw
            ? AppTheme.jinggaApi
            : (p.sudahDiambil ? AppTheme.hijauTabung : AppTheme.merahBatal);
    final ikon = lewatBatas
        ? Icons.timer_off_rounded
        : p.sedangOtw
            ? Icons.directions_walk_rounded
            : (p.sudahDiambil
                ? Icons.check_circle_rounded
                : Icons.cancel_rounded);
    final labelHeader = lewatBatas
        ? 'Kedaluwarsa (Lewat ${AppConfig.tiketBatasMenit} Menit)'
        : p.sedangOtw
            ? 'Sedang OTW'
            : (p.sudahDiambil ? 'Sudah Diambil' : 'Dibatalkan');
    final keterangan = lewatBatas
        ? 'Batas waktu ${AppConfig.tiketBatasMenit} menit telah berakhir sehingga stok otomatis '
            'dikembalikan ke warga lain. Silakan pesan tiket baru bila stok masih tersedia.'
        : p.sedangOtw
            ? 'Segera menuju pangkalan sebelum waktu habis (${AppConfig.tiketBatasMenit} menit). '
                'Tunjukkan kode booking & KTP kepada petugas.'
            : p.sudahDiambil
                ? 'Gas sudah Anda ambil. Terima kasih telah menggunakan SiGas!'
                : 'Pesanan dibatalkan dan jatah dikembalikan ke warga lain.';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                color: warna,
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(ikon, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(
                      labelHeader,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    if (p.sedangOtw) ...[
                      LiveCountdownBadge(pesanan: p, besar: true),
                      const SizedBox(height: 16),
                    ],
                    Text('Kode booking', style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 6),
                    Text(
                      p.kodeBooking,
                      style: theme.textTheme.displayMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                        color: (p.dibatalkan || lewatBatas)
                            ? theme.disabledColor
                            : AppTheme.teksUtama,
                        decoration: (p.dibatalkan || lewatBatas)
                            ? TextDecoration.lineThrough
                            : null,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 6),
                    _baris('Nama', p.namaPelanggan),
                    _baris('Jumlah', '${p.jumlah} tabung (batas 1/hari)'),
                    if (widget.pangkalan != null)
                      _baris('Pangkalan', widget.pangkalan!.namaPangkalan),
                    if (widget.pangkalan != null)
                      _baris('Alamat', widget.pangkalan!.alamat),
                    _baris('Dipesan', Fmt.tanggalJam(p.createdAt)),
                    _baris('Batas ambil', Fmt.tanggalJam(p.kedaluwarsaAt)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        InfoBanner(
          icon: lewatBatas
              ? Icons.info_outline_rounded
              : Icons.timer_outlined,
          color: lewatBatas ? AppTheme.abuNetral : AppTheme.jinggaApi,
          text: keterangan,
        ),
        if (p.sedangOtw && !lewatBatas) ...[
          const SizedBox(height: 18),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.merahBatal,
              side: const BorderSide(color: AppTheme.merahBatal),
            ),
            onPressed: _busy ? null : () => _batalkan(p),
            icon: const Icon(Icons.cancel_outlined),
            label: const Text('Batalkan pesanan'),
          ),
        ],
      ],
    );
  }

  Widget _baris(String label, String nilai) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(label,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          Expanded(
            child: Text(nilai,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
