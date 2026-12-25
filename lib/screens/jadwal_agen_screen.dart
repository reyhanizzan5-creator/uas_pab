import 'package:material_ui/material_ui.dart';

import '../config/app_theme.dart';
import '../models/jadwal.dart';
import '../models/pangkalan.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/common_widgets.dart';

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
          ? AppBar(title: const Text('Jadwal rutin pembagian'))
          : null,
      backgroundColor: widget.tampilAppBar ? null : Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _formJadwal(),
        icon: const Icon(Icons.add_alarm_rounded),
        label: const Text('Tambah jadwal'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : _jadwal.isEmpty
                  ? const EmptyState(
                      icon: Icons.event_busy_outlined,
                      title: 'Belum ada jadwal',
                      message:
                          'Tambahkan hari dan jam pembagian gas agar pelanggan tahu kapan harus datang.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      itemCount: _jadwal.length,
                      itemBuilder: (context, i) {
                        final j = _jadwal[i];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppTheme.hijauTabung.withValues(alpha: 0.12),
                              child: Text(j.hariSingkat,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.hijauTabung)),
                            ),
                            title: Text('${j.hariLengkap}, ${j.rentangJam}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            subtitle: (j.catatan == null)
                                ? null
                                : Text(j.catatan!),
                            onTap: () => _formJadwal(j),
                            trailing: IconButton(
                              tooltip: 'Hapus',
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: AppTheme.merahBatal),
                              onPressed: () => _hapus(j),
                            ),
                          ),
                        );
                      },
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
          children: [
            DropdownButtonFormField<int>(
              initialValue: _hari,
              decoration: const InputDecoration(labelText: 'Hari'),
              items: [
                for (var i = 1; i <= 7; i++)
                  DropdownMenuItem(value: i, child: Text(Jadwal.namaHari[i - 1])),
              ],
              onChanged: (v) => setState(() => _hari = v ?? _hari),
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
                labelText: 'Catatan (opsional)',
                hintText: 'mis. Stok 100 tabung, bawa KTP',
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
