import 'package:material_ui/material_ui.dart';

import '../config/app_theme.dart';
import '../models/batch_pengiriman.dart';
import '../models/laporan_penyimpangan.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/common_widgets.dart';
import '../widgets/v4_widgets.dart';

class AdminAuditTab extends StatefulWidget {
  final VoidCallback? onChanged;
  const AdminAuditTab({super.key, this.onChanged});

  @override
  State<AdminAuditTab> createState() => _AdminAuditTabState();
}

class _AdminAuditTabState extends State<AdminAuditTab> {
  final _svc = SupabaseService.instance;
  bool _loading = true;
  String? _error;
  List<BatchPengiriman> _batches = [];
  List<LaporanPenyimpangan> _laporan = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait([
        _svc.listBatchAdmin(),
        _svc.listLaporanAdmin(),
      ]);
      if (mounted) {
        setState(() {
          _batches = res[0] as List<BatchPengiriman>;
          _laporan = res[1] as List<LaporanPenyimpangan>;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = friendlyError(e);
          _loading = false;
        });
      }
    }
  }

  Future<void> _selesaikanBatch(BatchPengiriman b) async {
    final ok = await confirmDialog(
      context,
      title: 'Tandai audit selesai?',
      message:
          'Batch ${b.kodeBatch} (${b.namaPangkalan ?? '-'}) memiliki selisih ${b.selisih} tabung. '
          'Pastikan sudah diverifikasi dengan nota pengantar.',
      confirmLabel: 'Tandai Selesai',
    );
    if (!ok) return;
    try {
      await _svc.verifikasiBatchAdmin(
        batchId: b.id,
        statusBaru: 'selesai',
        catatan: 'Diverifikasi oleh Admin',
      );
      widget.onChanged?.call();
      await _load();
      if (mounted) showSnack(context, 'Audit batch ditandai selesai.');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    }
  }

  Future<void> _prosesLaporan(
      LaporanPenyimpangan l, String statusBaru) async {
    try {
      await _svc.prosesLaporanAdmin(
        laporanId: l.id,
        statusBaru: statusBaru,
      );
      widget.onChanged?.call();
      await _load();
      if (mounted) showSnack(context, 'Status laporan diperbarui.');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    final perluAudit = _batches.where((b) => b.perluAudit).toList();
    final batchLain = _batches.where((b) => !b.perluAudit).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (perluAudit.isNotEmpty) ...[
            InfoBanner(
              icon: Icons.warning_amber_rounded,
              color: AppTheme.merahBatal,
              text:
                  'Ada ${perluAudit.length} batch dengan selisih stok atau keterlambatan retur yang perlu diaudit.',
            ),
            const SizedBox(height: 8),
          ],
          SectionTitle('Laporan Penyimpangan Warga (${_laporan.length})'),
          if (_laporan.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Belum ada laporan penyimpangan dari warga.'),
              ),
            ),
          for (final l in _laporan) _kartuLaporan(l),
          SectionTitle('Batch Perlu Audit (${perluAudit.length})'),
          if (perluAudit.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Semua batch rekonsiliasi dalam kondisi seimbang.'),
              ),
            ),
          for (final b in perluAudit) _kartuBatch(b, showAction: true),
          if (batchLain.isNotEmpty) ...[
            SectionTitle('Semua Batch Terbaru (${batchLain.length})'),
            for (final b in batchLain.take(20)) _kartuBatch(b),
          ],
        ],
      ),
    );
  }

  Widget _kartuLaporan(LaporanPenyimpangan l) {
    final baru = l.status == 'baru';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.namaPangkalan ?? 'Pangkalan',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
                StatusChip(
                  label: l.status == 'baru'
                      ? 'Baru'
                      : (l.status == 'ditinjau' ? 'Ditinjau' : 'Selesai'),
                  color: baru
                      ? AppTheme.merahBatal
                      : (l.status == 'ditinjau'
                          ? AppTheme.jinggaApi
                          : AppTheme.hijauTabung),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${LaporanPenyimpangan.labelKategori(l.kategori)} • ${Fmt.tanggalSingkat(l.createdAt)}',
              style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.teksSekunder,
                  fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(l.deskripsi, style: const TextStyle(fontSize: 13.5)),
            if (l.status != 'selesai') ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  if (baru)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _prosesLaporan(l, 'ditinjau'),
                        child: const Text('Tinjau'),
                      ),
                    ),
                  if (baru) const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _prosesLaporan(l, 'selesai'),
                      child: const Text('Tandai Selesai'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _kartuBatch(BatchPengiriman b, {bool showAction = false}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${b.kodeBatch} • ${b.namaPangkalan ?? '-'}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 14.5),
                  ),
                ),
                BatchStatusChip(b.status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Awal: ${b.stokAwal} • Online: ${b.terjualOnline} • Offline: ${b.terjualOffline} • '
              'Retur: ${b.returPenyalur} • Rusak: ${b.tabungRusak} • Selisih: ${b.selisih}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: b.selisih != 0 ? FontWeight.w700 : FontWeight.w400,
                color: b.selisih != 0
                    ? AppTheme.merahBatal
                    : AppTheme.teksSekunder,
              ),
            ),
            if (b.catatanRetur != null && b.catatanRetur!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Catatan: ${b.catatanRetur}',
                  style: const TextStyle(
                      fontSize: 12, color: AppTheme.teksSekunder)),
            ],
            if (b.fotoBuktiUrl != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  b.fotoBuktiUrl!,
                  height: 120,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ],
            if (showAction) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () => _selesaikanBatch(b),
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Tandai Audit Selesai'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
