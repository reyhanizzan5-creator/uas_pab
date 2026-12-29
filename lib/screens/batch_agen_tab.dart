import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';
import '../models/batch_pengiriman.dart';
import '../models/pangkalan.dart';
import '../services/foto_service.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/common_widgets.dart';
import '../widgets/v4_widgets.dart';

class BatchAgenTab extends StatefulWidget {
  final Pangkalan pangkalan;
  const BatchAgenTab({super.key, required this.pangkalan});

  @override
  State<BatchAgenTab> createState() => _BatchAgenTabState();
}

class _BatchAgenTabState extends State<BatchAgenTab> {
  final _svc = SupabaseService.instance;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<BatchPengiriman> _batches = [];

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
      final list = await _svc.listBatchAgen(widget.pangkalan.id);
      if (mounted) {
        setState(() {
          _batches = list;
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

  Future<void> _terimaBatchBaru() async {
    final stokCtrl = TextEditingController(text: '50');
    final hariCtrl = TextEditingController(text: '3');
    final catatanCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Catat Batch Gas Masuk'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Setiap kiriman gas memiliki masa berlaku (mis. 3 hari). '
                  'Di akhir masa, sisa/tabung kosong wajib direkonsiliasi & dikembalikan ke pengantar.',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.teksSekunder),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: stokCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Jumlah tabung diterima',
                    prefixIcon: Icon(Icons.propane_tank_outlined),
                  ),
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    if (n == null || n <= 0) return 'Masukkan angka > 0';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: hariCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Masa berlaku (hari)',
                    hintText: 'Contoh: 3',
                    prefixIcon: Icon(Icons.date_range_outlined),
                  ),
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    if (n == null || n < 1 || n > 14) return '1 - 14 hari';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: catatanCtrl,
                  decoration: const InputDecoration(
                    labelText: 'No. surat jalan / catatan (opsional)',
                    prefixIcon: Icon(Icons.receipt_long_outlined),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await _svc.buatBatchPengiriman(
        stokAwal: int.parse(stokCtrl.text),
        masaBerlakuHari: int.parse(hariCtrl.text),
        catatan: catatanCtrl.text,
      );
      if (mounted) showSnack(context, 'Batch pengiriman gas dicatat.');
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _tutupDanRetur(BatchPengiriman b) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RekonsiliasiBatchDialog(
        pangkalanId: widget.pangkalan.id,
        batch: b,
      ),
    );
    if (res == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,

      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: _busy ? null : _terimaBatchBaru,
        icon: const Icon(Icons.add_box_outlined),
        label: const Text('Catat batch gas masuk'),
      ),
      body: _isi(),
    );
  }

  void _lebihDetail() => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.fact_check_outlined,
              color: AppTheme.hijauTabung),
          title: const Text('Anti-Penyelewengan'),
          content: const Text(
            'Setiap tabung wajib tercatat — terjual ke warga (online/offline), '
            'rusak, atau dikembalikan ke pengantar. Selisih ≠ 0 otomatis '
            'ditandai Perlu Audit oleh Admin.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      );

  Widget _isi() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    final aktif = _batches.where((b) => b.aktif).toList();
    final riwayat = _batches.where((b) => !b.aktif).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Batch & retur',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              TextButton.icon(
                onPressed: _lebihDetail,
                icon: const Icon(Icons.info_outline_rounded, size: 18),
                label: const Text('Lebih detail'),
              ),
            ],
          ),
          if (aktif.isNotEmpty) ...[
            SectionTitle('Batch Berjalan (${aktif.length})'),
            for (final b in aktif) _kartuBatch(b),
          ],
          if (riwayat.isNotEmpty) ...[
            SectionTitle('Riwayat & Rekonsiliasi (${riwayat.length})'),
            for (final b in riwayat) _kartuBatch(b),
          ],
          if (_batches.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: EmptyState(
                icon: Icons.local_shipping_outlined,
                title: 'Belum ada batch pengiriman',
                message:
                    'Catat kiriman tabung dari pengantar agar stok & masa berlaku terpantau rapi.',
              ),
            ),
        ],
      ),
    );
  }

  Widget _kartuBatch(BatchPengiriman b) {
    final lewat = b.sudahLewatMasa;
    final sisaHari = b.sisaMasa().inHours;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    b.kodeBatch,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 15.5),
                  ),
                ),
                BatchStatusChip(b.status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Masuk: ${Fmt.tanggalSingkat(b.tanggalDatang)} • '
              'Batas retur: ${Fmt.tanggalSingkat(b.batasAkhir)}',
              style: TextStyle(
                fontSize: 12,
                color: lewat ? AppTheme.merahBatal : AppTheme.teksSekunder,
                fontWeight: lewat ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
            if (b.aktif) ...[
              const SizedBox(height: 4),
              Text(
                lewat
                    ? 'Masa berlaku habis! Segera tutup & kembalikan sisa ke pengantar.'
                    : 'Sisa masa berlaku: ±${(sisaHari / 24).ceil()} hari ($sisaHari jam)',
                style: TextStyle(
                  fontSize: 12,
                  color: lewat ? AppTheme.merahBatal : AppTheme.hijauTabung,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const Divider(),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _angka('Stok awal', b.stokAwal),
                _angka('Online', b.terjualOnline, AppTheme.hijauTabung),
                _angka('Offline', b.terjualOffline, AppTheme.unguOffline),
                _angka('Retur', b.returPenyalur, AppTheme.biruPosisi),
                _angka('Kosong', b.tabungKosongKembali),
                _angka('Rusak', b.tabungRusak, AppTheme.jinggaApi),
                if (!b.aktif)
                  _angka(
                    'Selisih',
                    b.selisih,
                    b.selisih == 0 ? AppTheme.hijauTabung : AppTheme.merahBatal,
                  ),
              ],
            ),
            if (b.aktif) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor:
                      lewat ? AppTheme.merahBatal : AppTheme.hijauTua,
                  side: BorderSide(
                      color: lewat ? AppTheme.merahBatal : AppTheme.hijauTabung),
                ),
                onPressed: () => _tutupDanRetur(b),
                icon: const Icon(Icons.assignment_turned_in_outlined),
                label: const Text('Tutup Batch & Rekonsiliasi Retur'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _angka(String label, int val, [Color? color]) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style:
                  const TextStyle(fontSize: 11, color: AppTheme.teksSekunder)),
          Text(
            '$val',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color ?? AppTheme.teksUtama,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      );
}

class _RekonsiliasiBatchDialog extends StatefulWidget {
  final String pangkalanId;
  final BatchPengiriman batch;
  const _RekonsiliasiBatchDialog({
    required this.pangkalanId,
    required this.batch,
  });

  @override
  State<_RekonsiliasiBatchDialog> createState() =>
      _RekonsiliasiBatchDialogState();
}

class _RekonsiliasiBatchDialogState extends State<_RekonsiliasiBatchDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _retur;
  late final TextEditingController _kosong;
  final _rusak = TextEditingController(text: '0');
  final _catatan = TextEditingController();
  FotoTerpilih? _buktiFoto;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _retur = TextEditingController(text: '${widget.batch.sisaBelumTerjual}');
    _kosong = TextEditingController(text: '${widget.batch.totalTerjual}');
  }

  @override
  void dispose() {
    _retur.dispose();
    _kosong.dispose();
    _rusak.dispose();
    _catatan.dispose();
    super.dispose();
  }

  int get _selisihPreview {
    final r = int.tryParse(_retur.text) ?? 0;
    final rus = int.tryParse(_rusak.text) ?? 0;
    return widget.batch.stokAwal - (widget.batch.totalTerjual + r + rus);
  }

  Future<void> _pilihFotoBukti() async {
    try {
      final f = await FotoService.pilihDariGaleri();
      if (f != null && mounted) setState(() => _buktiFoto = f);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    }
  }

  Future<void> _kirim() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      String? path;
      if (_buktiFoto != null) {
        path = await SupabaseService.instance.uploadBuktiRetur(
          widget.pangkalanId,
          widget.batch.id,
          _buktiFoto!.bytes,
          _buktiFoto!.ext,
          _buktiFoto!.contentType,
        );
      }
      final hasil = await SupabaseService.instance.tutupBatchRekonsiliasi(
        batchId: widget.batch.id,
        returPenyalur: int.parse(_retur.text),
        tabungKosongKembali: int.parse(_kosong.text),
        tabungRusak: int.parse(_rusak.text),
        catatanRetur: _catatan.text,
        fotoBuktiPath: path,
      );
      if (!mounted) return;
      showSnack(
        context,
        hasil.selisih == 0
            ? 'Batch selesai direkonsiliasi (stok cocok).'
            : 'Batch ditutup dengan selisih ${hasil.selisih} tabung — masuk antrean audit Admin.',
        isError: hasil.selisih != 0,
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selisih = _selisihPreview;
    return AlertDialog(
      title: Text('Rekonsiliasi ${widget.batch.kodeBatch}'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Stok awal: ${widget.batch.stokAwal} • Terjual: ${widget.batch.totalTerjual} '
                '(Online ${widget.batch.terjualOnline}, Offline ${widget.batch.terjualOffline})',
                style: const TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _retur,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                    labelText: 'Tabung isi diretur ke pengantar'),
                onChanged: (_) => setState(() {}),
                validator: (v) =>
                    int.tryParse(v ?? '') == null ? 'Wajib angka' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _kosong,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                    labelText: 'Tabung kosong dikembalikan'),
                validator: (v) =>
                    int.tryParse(v ?? '') == null ? 'Wajib angka' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _rusak,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration:
                    const InputDecoration(labelText: 'Tabung rusak / bocor'),
                onChanged: (_) => setState(() {}),
                validator: (v) =>
                    int.tryParse(v ?? '') == null ? 'Wajib angka' : null,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: selisih == 0
                      ? AppTheme.hijauLembut
                      : AppTheme.merahLembut,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  selisih == 0
                      ? 'Selisih: 0 tabung (seimbang & aman)'
                      : 'Peringatan selisih: $selisih tabung (otomatis ditandai Perlu Audit)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: selisih == 0
                        ? AppTheme.hijauTua
                        : AppTheme.merahBatal,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _catatan,
                decoration: const InputDecoration(
                    labelText: 'Catatan retur / nama sopir pengantar'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _saving ? null : _pilihFotoBukti,
                icon: const Icon(Icons.camera_alt_outlined),
                label: Text(_buktiFoto == null
                    ? 'Unggah foto nota retur'
                    : 'Foto dipilih ✓'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
          onPressed: _saving ? null : _kirim,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Text('Tutup Batch'),
        ),
      ],
    );
  }
}
