import 'package:material_ui/material_ui.dart';
import '../config/app_theme.dart';
import '../models/pesanan.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import 'common_widgets.dart';
import 'v4_widgets.dart';

class PesananAgenList extends StatefulWidget {
  final List<Pesanan> pesanan;
  const PesananAgenList({super.key, required this.pesanan});

  @override
  State<PesananAgenList> createState() => _PesananAgenListState();
}

class _PesananAgenListState extends State<PesananAgenList> {
  final _svc = SupabaseService.instance;
  final Set<String> _sibuk = {};

  Future<void> _ambil(Pesanan p) async {
    setState(() => _sibuk.add(p.id));
    try {
      await _svc.tandaiSudahAmbil(p.id);
      if (mounted) {
        showSnack(context, '${p.kodeBooking} ditandai sudah diambil.');
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _sibuk.remove(p.id));
    }
  }

  Future<void> _batal(Pesanan p) async {
    final ok = await confirmDialog(
      context,
      title: 'Tolak / batalkan pesanan?',
      message:
          '${p.kodeBooking} atas nama ${p.namaPelanggan} akan dibatalkan dan stok bertambah 1 untuk warga lain.',
      confirmLabel: 'Batalkan',
      destructive: true,
    );
    if (!ok) return;
    setState(() => _sibuk.add(p.id));
    try {
      await _svc.batalkanPesanan(p.id);
      if (mounted) {
        showSnack(context, '${p.kodeBooking} dibatalkan, stok dikembalikan.');
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _sibuk.remove(p.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final otw = widget.pesanan.where((p) => p.sedangOtw).toList();
    final riwayat =
        widget.pesanan.where((p) => !p.sedangOtw).toList().reversed.toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        SectionTitle('Sedang OTW (${otw.length})'),
        if (otw.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Belum ada pelanggan yang menuju lokasi.'),
            ),
          ),
        for (final p in otw) _kartu(p),
        if (riwayat.isNotEmpty) const SectionTitle('Selesai / batal / kedaluwarsa'),
        for (final p in riwayat) _kartu(p),
      ],
    );
  }

  Widget _kartu(Pesanan p) {
    final sibuk = _sibuk.contains(p.id);
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(p.kodeBooking,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )),
                if (p.isOffline) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.unguLembut,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Offline',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.unguOffline,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                StatusChip.pesanan(p.status),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    p.nikLast4 != null && p.nikLast4!.isNotEmpty
                        ? '${p.namaPelanggan} • NIK ••••${p.nikLast4}'
                        : p.namaPelanggan,
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                if (p.sedangOtw) LiveCountdownBadge(pesanan: p),
              ],
            ),
            Text(
              p.isOffline
                  ? 'Antrean warga offline (${p.alasanOffline ?? '-'}) • ${Fmt.jam(p.createdAt)}'
                  : 'Memesan pukul ${Fmt.jam(p.createdAt)} • batas ${Fmt.jam(p.kedaluwarsaAt)}',
              style: theme.textTheme.bodySmall,
            ),
            if (p.sedangOtw) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: sibuk ? null : () => _ambil(p),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Tandai Sudah Ambil'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.merahBatal,
                  side: const BorderSide(color: AppTheme.merahBatal),
                ),
                onPressed: sibuk ? null : () => _batal(p),
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('Tolak / Batalkan'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
