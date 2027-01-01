import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../config/app_theme.dart';
import '../models/jadwal.dart';
import '../models/pangkalan.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/common_widgets.dart';

/// Agen mengelola jadwal pembagian gas rutin & siklus pengantaran 3 hari.
class JadwalAgenScreen extends StatefulWidget {
  final Pangkalan pangkalan;
  final bool tampilAppBar;
  const JadwalAgenScreen({
    super.key,
    required this.pangkalan,
    this.tampilAppBar = true,
  });

  @override
  State<JadwalAgenScreen> createState() => _JadwalAgenScreenState();
}

class _JadwalAgenScreenState extends State<JadwalAgenScreen> {
  final _svc = SupabaseService.instance;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<Jadwal> _jadwal = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _svc.listJadwalPangkalan(widget.pangkalan.id);
      if (!mounted) return;
      setState(() {
        _jadwal = data;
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

  Future<void> _formJadwal([Jadwal? j]) async {
    final hasil = await showDialog<_JadwalInput>(
      context: context,
      builder: (_) => _JadwalDialog(awal: j),
    );
    if (hasil == null) return;
    try {
      await _svc.simpanJadwal(
        id: j?.id,
        pangkalanId: widget.pangkalan.id,
        hari: hasil.hari,
        jamMulai: hasil.jamMulai,
        jamSelesai: hasil.jamSelesai,
        catatan: hasil.catatan,
      );
      if (mounted) showSnack(context, 'Jadwal disimpan.');
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    }
  }

  Future<void> _aturSiklus3Hari() async {
    final hasil = await showDialog<_SiklusInput>(
      context: context,
      builder: (_) => const _Siklus3HariDialog(),
    );
    if (hasil == null) return;
    setState(() => _busy = true);
    try {
      // Buat 3 titik hari dalam seminggu dengan jeda 3 hari (siklus gas 3 hari).
      final hariList = <int>{};
      var h = hasil.hariMulai;
      for (var i = 0; i < 2; i++) {
        hariList.add(h);
        h = ((h - 1 + 3) % 7) + 1;
      }
      final catatan = hasil.jumlahStok > 0
          ? 'Siklus 3 hari • Restock ${hasil.jumlahStok} tabung'
          : 'Siklus 3 hari';
      for (final hari in hariList) {
        await _svc.simpanJadwal(
          pangkalanId: widget.pangkalan.id,
          hari: hari,
          jamMulai: hasil.jamMulai,
          jamSelesai: hasil.jamSelesai,
          catatan: catatan,
        );
      }
      if (mounted) {
        showSnack(
          context,
          'Jadwal siklus 3 hari ditambahkan (${hariList.map((e) => Jadwal.namaHari[e - 1]).join(' & ')}).',
        );
      }
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _hapus(Jadwal j) async {
    final ok = await confirmDialog(
      context,
      title: 'Hapus jadwal?',
      message: '${j.hariLengkap} ${j.rentangJam} akan dihapus.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok) return;
    try {
      await _svc.hapusJadwal(j.id);
      if (mounted) showSnack(context, 'Jadwal dihapus.');
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.tampilAppBar
          ? AppBar(title: const Text('Jadwal & siklus 3 hari'))
          : null,
      backgroundColor: widget.tampilAppBar ? null : Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : () => _formJadwal(),
        icon: const Icon(Icons.add_alarm_rounded),
        label: const Text('Tambah hari'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  children: [
                    Card(
                      color: AppTheme.hijauLembut,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(
                          color: AppTheme.hijauTabung.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.autorenew_rounded,
                                    color: AppTheme.hijauTua),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Pola Siklus Gas 3 Hari',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.hijauTua,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Stok gas berlaku 3 hari setelah diterima, lalu pengantar mengisi ulang sesuai jumlah yang Anda atur.',
                              style: TextStyle(
                                  fontSize: 12.5, color: AppTheme.teksUtama),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: _busy ? null : _aturSiklus3Hari,
                              icon: const Icon(Icons.event_repeat_rounded,
                                  size: 18),
                              label: const Text('Atur cepat siklus 3 hari'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SectionTitle('Daftar jadwal aktif (${_jadwal.length})'),
                    if (_jadwal.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'Belum ada jadwal. Gunakan tombol "Atur cepat siklus 3 hari" atau "Tambah hari" di bawah.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else
                      for (final j in _jadwal)
                        Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppTheme.hijauTabung.withValues(alpha: 0.12),
                              child: Text(
                                j.hariSingkat,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.hijauTabung,
                                ),
                              ),
                            ),
                            title: Text(
                              '${j.hariLengkap}, ${j.rentangJam}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle:
                                (j.catatan == null) ? null : Text(j.catatan!),
                            onTap: () => _formJadwal(j),
                            trailing: IconButton(
                              tooltip: 'Hapus',
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: AppTheme.merahBatal),
                              onPressed: () => _hapus(j),
                            ),
                          ),
                        ),
                  ],
                ),
    );
  }
}

/// Widget ringkas jadwal & siklus 3 hari yang tertanam langsung di tab Sesi Agen.
class JadwalRingkasSection extends StatefulWidget {
  final Pangkalan pangkalan;
  const JadwalRingkasSection({super.key, required this.pangkalan});

  @override
  State<JadwalRingkasSection> createState() => _JadwalRingkasSectionState();
}

class _JadwalRingkasSectionState extends State<JadwalRingkasSection> {
  final _svc = SupabaseService.instance;
  bool _loading = true;
  List<Jadwal> _jadwal = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await _svc.listJadwalPangkalan(widget.pangkalan.id);
      if (mounted) {
        setState(() {
          _jadwal = data;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _bukaKelola() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => JadwalAgenScreen(pangkalan: widget.pangkalan),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.garisHalus),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.hijauLembut,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.event_repeat_rounded,
                      size: 20, color: AppTheme.hijauTua),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Jadwal & Siklus 3 Hari',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Stok 3 hari • restock sesuai target agen',
                        style: TextStyle(
                            fontSize: 11.5, color: AppTheme.teksSekunder),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _bukaKelola,
                  child: const Text('Atur'),
                ),
              ],
            ),
            const Divider(height: 20),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Center(
                    child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))),
              )
            else if (_jadwal.isEmpty)
              const Text(
                'Belum ada jadwal pembagian. Ketuk "Atur" untuk menjadwalkan siklus 3 hari.',
                style: TextStyle(fontSize: 13, color: AppTheme.teksSekunder),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final j in _jadwal)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppTheme.latar,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.garisHalus),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            j.hariSingkat,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.hijauTua,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            j.rentangJam,
                            style: const TextStyle(
                                fontSize: 12, color: AppTheme.teksUtama),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _JadwalInput {
  final int hari;
  final String jamMulai;
  final String jamSelesai;
  final String? catatan;
  const _JadwalInput(this.hari, this.jamMulai, this.jamSelesai, this.catatan);
}

class _SiklusInput {
  final int hariMulai;
  final String jamMulai;
  final String jamSelesai;
  final int jumlahStok;
  const _SiklusInput(
      this.hariMulai, this.jamMulai, this.jamSelesai, this.jumlahStok);
}

class _Siklus3HariDialog extends StatefulWidget {
  const _Siklus3HariDialog();

  @override
  State<_Siklus3HariDialog> createState() => _Siklus3HariDialogState();
}

class _Siklus3HariDialogState extends State<_Siklus3HariDialog> {
  int _hariMulai = DateTime.now().weekday;
  TimeOfDay _mulai = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _selesai = const TimeOfDay(hour: 12, minute: 0);
  final _stok = TextEditingController(text: '100');
  String? _galat;

  static String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _stok.dispose();
    super.dispose();
  }

  Future<void> _pilihJam(bool mulai) async {
    final t = await showTimePicker(
      context: context,
      initialTime: mulai ? _mulai : _selesai,
    );
    if (t == null || !mounted) return;
    setState(() {
      if (mulai) {
        _mulai = t;
      } else {
        _selesai = t;
      }
      _galat = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hariBerikut = ((_hariMulai - 1 + 3) % 7) + 1;
    return AlertDialog(
      title: const Text('Atur Siklus Gas 3 Hari'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Hari mulai pengantaran',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 1; i <= 7; i++)
                  ChoiceChip(
                    label: Text(Jadwal.namaHari[i - 1].substring(0, 3)),
                    selected: _hariMulai == i,
                    selectedColor: AppTheme.hijauTabung,
                    backgroundColor: Colors.white,
                    checkmarkColor: Colors.white,
                    side: BorderSide(
                      color: _hariMulai == i
                          ? AppTheme.hijauTabung
                          : AppTheme.garisHalus,
                    ),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _hariMulai == i
                          ? Colors.white
                          : AppTheme.teksUtama,
                    ),
                    onSelected: (_) => setState(() => _hariMulai = i),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Otomatis dijadwalkan: ${Jadwal.namaHari[_hariMulai - 1]} & ${Jadwal.namaHari[hariBerikut - 1]}',
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.hijauTua),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _stok,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Target jumlah restock (tabung)',
                prefixIcon: Icon(Icons.propane_tank_outlined),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_rounded),
              title: const Text('Jam mulai'),
              trailing: Text(_fmt(_mulai),
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
              onTap: () => _pilihJam(true),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_send_rounded),
              title: const Text('Jam selesai'),
              trailing: Text(_fmt(_selesai),
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
              onTap: () => _pilihJam(false),
            ),
            if (_galat != null)
              Text(_galat!,
                  style: const TextStyle(color: AppTheme.merahBatal)),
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
            final m = _mulai.hour * 60 + _mulai.minute;
            final s = _selesai.hour * 60 + _selesai.minute;
            if (s <= m) {
              setState(() => _galat = 'Jam selesai harus setelah jam mulai.');
              return;
            }
            Navigator.of(context).pop(_SiklusInput(
              _hariMulai,
              '${_fmt(_mulai)}:00',
              '${_fmt(_selesai)}:00',
              int.tryParse(_stok.text.trim()) ?? 0,
            ));
          },
          child: const Text('Terapkan'),
        ),
      ],
    );
  }
}

class _JadwalDialog extends StatefulWidget {
  final Jadwal? awal;
  const _JadwalDialog({this.awal});

  @override
  State<_JadwalDialog> createState() => _JadwalDialogState();
}

class _JadwalDialogState extends State<_JadwalDialog> {
  late int _hari;
  late TimeOfDay _mulai;
  late TimeOfDay _selesai;
  late final TextEditingController _catatan;
  String? _galat;

  static TimeOfDay _parse(String hhmm) {
    final p = hhmm.split(':');
    return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
  }

  static String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    final a = widget.awal;
    _hari = a?.hari ?? 1;
    _mulai = a == null ? const TimeOfDay(hour: 9, minute: 0) : _parse(a.jamMulai);
    _selesai =
        a == null ? const TimeOfDay(hour: 12, minute: 0) : _parse(a.jamSelesai);
    _catatan = TextEditingController(text: a?.catatan ?? '');
  }

  @override
  void dispose() {
    _catatan.dispose();
    super.dispose();
  }

  Future<void> _pilihJam(bool mulai) async {
    final t = await showTimePicker(
      context: context,
      initialTime: mulai ? _mulai : _selesai,
    );
    if (t == null || !mounted) return;
    setState(() {
      if (mulai) {
        _mulai = t;
      } else {
        _selesai = t;
      }
      _galat = null;
    });
  }

  void _simpan() {
    final m = _mulai.hour * 60 + _mulai.minute;
    final s = _selesai.hour * 60 + _selesai.minute;
    if (s <= m) {
      setState(() => _galat = 'Jam selesai harus setelah jam mulai.');
      return;
    }
    Navigator.of(context).pop(_JadwalInput(
      _hari,
      '${_fmt(_mulai)}:00',
      '${_fmt(_selesai)}:00',
      _catatan.text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.awal == null ? 'Tambah jadwal' : 'Ubah jadwal'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Pilih hari',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 1; i <= 7; i++)
                  ChoiceChip(
                    label: Text(Jadwal.namaHari[i - 1].substring(0, 3)),
                    selected: _hari == i,
                    selectedColor: AppTheme.hijauTabung,
                    backgroundColor: Colors.white,
                    checkmarkColor: Colors.white,
                    side: BorderSide(
                      color: _hari == i
                          ? AppTheme.hijauTabung
                          : AppTheme.garisHalus,
                    ),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _hari == i
                          ? Colors.white
                          : AppTheme.teksUtama,
                    ),
                    onSelected: (_) => setState(() => _hari = i),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_rounded),
              title: const Text('Jam mulai'),
              trailing: Text(_fmt(_mulai),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              onTap: () => _pilihJam(true),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_send_rounded),
              title: const Text('Jam selesai'),
              trailing: Text(_fmt(_selesai),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              onTap: () => _pilihJam(false),
            ),
            TextField(
              controller: _catatan,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Catatan / jumlah stok (opsional)',
                hintText: 'mis. Restock 100 tabung, bawa KTP',
              ),
            ),
            if (_galat != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(_galat!,
                    style: const TextStyle(color: AppTheme.merahBatal)),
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
          style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
          onPressed: _simpan,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
