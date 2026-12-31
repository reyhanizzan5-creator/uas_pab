import 'package:material_ui/material_ui.dart';
import '../config/app_theme.dart';
import '../models/pesanan.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import 'common_widgets.dart';
import 'v4_widgets.dart';

/// Daftar pesanan satu sesi distribusi untuk layar Agen.
/// Menampilkan pesanan Sedang OTW dalam grid 3 kolom horizontal + pencarian
/// nomor booking & filter urutan (terendah ↔ tertinggi).
class PesananAgenList extends StatefulWidget {
  final List<Pesanan> pesanan;
  const PesananAgenList({super.key, required this.pesanan});

  @override
  State<PesananAgenList> createState() => _PesananAgenListState();
}

class _PesananAgenListState extends State<PesananAgenList> {
  final _svc = SupabaseService.instance;
  final Set<String> _sibuk = {};
  String _cariNomor = '';
  bool _urutTerendah = true; // true: terendah -> tertinggi

  int _ekstrakAngka(String kode) {
    final digits = kode.replaceAll(RegExp(r'\D'), '');
    return int.tryParse(digits) ?? 0;
  }

  String _kodePendek(String kode) {
    final trimmed = kode.trim();
    if (trimmed.contains('-')) {
      return trimmed.split('-').last;
    }
    return trimmed;
  }

  String _namaSingkat(String nama) {
    final bagian = nama.trim().split(RegExp(r'\s+'));
    return bagian.isEmpty ? nama : bagian.first;
  }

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

  void _tampilDetail(Pesanan p) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final sibuk = _sibuk.contains(p.id);
        final theme = Theme.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      p.kodeBooking,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (p.isOffline) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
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
                const SizedBox(height: 12),
                Text(
                  p.nikLast4 != null && p.nikLast4!.isNotEmpty
                      ? '${p.namaPelanggan} • NIK ••••${p.nikLast4}'
                      : p.namaPelanggan,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        p.isOffline
                            ? 'Antrean warga offline (${p.alasanOffline ?? '-'}) • ${Fmt.jam(p.createdAt)}'
                            : 'Memesan pukul ${Fmt.jam(p.createdAt)} • batas ${Fmt.jam(p.kedaluwarsaAt)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    if (p.sedangOtw) LiveCountdownBadge(pesanan: p),
                  ],
                ),
                if (p.sedangOtw) ...[
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: sibuk
                        ? null
                        : () {
                            Navigator.of(ctx).pop();
                            _ambil(p);
                          },
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Tandai Sudah Ambil'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.merahBatal,
                      side: const BorderSide(color: AppTheme.merahBatal),
                    ),
                    onPressed: sibuk
                        ? null
                        : () {
                            Navigator.of(ctx).pop();
                            _batal(p);
                          },
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Tolak / Batalkan'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  List<Pesanan> _filterDanUrut(List<Pesanan> sumber) {
    final kata = _cariNomor.trim().toLowerCase();
    final hasil = sumber.where((p) {
      if (kata.isEmpty) return true;
      return p.kodeBooking.toLowerCase().contains(kata) ||
          _ekstrakAngka(p.kodeBooking).toString().contains(kata);
    }).toList();
    hasil.sort((a, b) {
      final na = _ekstrakAngka(a.kodeBooking);
      final nb = _ekstrakAngka(b.kodeBooking);
      return _urutTerendah ? na.compareTo(nb) : nb.compareTo(na);
    });
    return hasil;
  }

  @override
  Widget build(BuildContext context) {
    final otw = _filterDanUrut(widget.pesanan.where((p) => p.sedangOtw).toList());
    final riwayat =
        _filterDanUrut(widget.pesanan.where((p) => !p.sedangOtw).toList());

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        // Bar pencarian nomor & filter urutan terendah <-> tertinggi
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _cariNomor = v),
                decoration: InputDecoration(
                  hintText: 'Cari nomor (mis. 012)',
                  prefixIcon: const Icon(Icons.search_rounded),
                  isDense: true,
                  suffixIcon: _cariNomor.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () => setState(() => _cariNomor = ''),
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
                onTap: () => setState(() => _urutTerendah = !_urutTerendah),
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
                        _urutTerendah
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        size: 18,
                        color: AppTheme.hijauTabung,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _urutTerendah ? '1→9' : '9→1',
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
        SectionTitle('Sedang OTW (${otw.length})'),
        if (otw.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _cariNomor.trim().isEmpty
                    ? 'Belum ada pelanggan yang menuju lokasi.'
                    : 'Nomor pesanan "$_cariNomor" tidak ditemukan.',
              ),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: otw.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              mainAxisExtent: 108,
            ),
            itemBuilder: (context, i) => _kartuGrid(otw[i]),
          ),
        if (riwayat.isNotEmpty) ...[
          SectionTitle('Selesai / batal / kedaluwarsa (${riwayat.length})'),
          for (final p in riwayat) _kartuRiwayat(p),
        ],
      ],
    );
  }

  Widget _kartuGrid(Pesanan p) {
    final sibuk = _sibuk.contains(p.id);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: p.isOffline
              ? AppTheme.unguOffline.withValues(alpha: 0.45)
              : AppTheme.hijauTabung.withValues(alpha: 0.35),
        ),
      ),
      child: InkWell(
        onTap: sibuk ? null : () => _tampilDetail(p),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      '#${_kodePendek(p.kodeBooking)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.hijauTua,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (p.isOffline) ...[
                    const SizedBox(width: 3),
                    const Icon(Icons.diversity_3_rounded,
                        size: 13, color: AppTheme.unguOffline),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                _namaSingkat(p.namaPelanggan),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.teksUtama,
                ),
              ),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: LiveCountdownBadge(pesanan: p),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kartuRiwayat(Pesanan p) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => _tampilDetail(p),
        dense: true,
        title: Row(
          children: [
            Text(p.kodeBooking,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                )),
            if (p.isOffline) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: AppTheme.unguLembut,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Offline',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.unguOffline,
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(
          p.nikLast4 != null && p.nikLast4!.isNotEmpty
              ? '${p.namaPelanggan} • ••••${p.nikLast4} • ${Fmt.jam(p.createdAt)}'
              : '${p.namaPelanggan} • ${Fmt.jam(p.createdAt)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: StatusChip.pesanan(p.status),
      ),
    );
  }
}
