import 'package:material_ui/material_ui.dart';

import '../config/app_config.dart';
import '../config/app_theme.dart';
import '../models/pangkalan.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/v4_widgets.dart';

class LaporPenyimpanganScreen extends StatefulWidget {
  final Pangkalan pangkalan;
  const LaporPenyimpanganScreen({super.key, required this.pangkalan});

  @override
  State<LaporPenyimpanganScreen> createState() =>
      _LaporPenyimpanganScreenState();
}

class _LaporPenyimpanganScreenState extends State<LaporPenyimpanganScreen> {
  final _formKey = GlobalKey<FormState>();
  final _deskripsi = TextEditingController();
  String _kategori = 'jual_ke_toko';
  bool _sending = false;

  static const _opsi = [
    ('jual_ke_toko', 'Dijual ke toko / pengecer'),
    ('harga_di_atas_het', 'Harga di atas HET (Rp ${AppConfig.hetAcuanRupiah})'),
    ('tutup_saat_jadwal', 'Tutup saat jadwal pembagian'),
    ('lainnya', 'Pelanggaran / kendala lain'),
  ];

  @override
  void dispose() {
    _deskripsi.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      await SupabaseService.instance.laporPenyimpangan(
        agenId: widget.pangkalan.id,
        kategori: _kategori,
        deskripsi: _deskripsi.text,
      );
      if (!mounted) return;
      showSnack(context,
          'Laporan terkirim secara rahasia ke Admin untuk ditindaklanjuti.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lapor Penyimpangan')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            InfoBanner(
              icon: Icons.security_rounded,
              color: AppTheme.jinggaApi,
              text:
                  'Laporan ini hanya terlihat oleh Admin pengawas dan tidak ditampilkan ke publik. '
                  'Pangkalan yang Anda laporkan tidak akan melihat identitas Anda.',
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.storefront_rounded,
                    color: AppTheme.hijauTabung),
                title: Text(widget.pangkalan.namaPangkalan,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(widget.pangkalan.alamat),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _kategori,
              decoration: const InputDecoration(
                labelText: 'Jenis penyimpangan',
                prefixIcon: Icon(Icons.report_problem_outlined),
              ),
              items: [
                for (final o in _opsi)
                  DropdownMenuItem(value: o.$1, child: Text(o.$2)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _kategori = v);
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _deskripsi,
              maxLines: 5,
              minLines: 4,
              decoration: const InputDecoration(
                labelText: 'Kronologi / detail kejadian',
                hintText:
                    'Contoh: Pukul 10.00 terlihat beberapa tabung dimuat ke toko sebelah dengan harga di atas HET.',
                alignLabelWithHint: true,
              ),
              validator: (v) {
                final s = (v ?? '').trim();
                if (s.length < 15) {
                  return 'Mohon jelaskan minimal 15 karakter agar mudah diverifikasi.';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.jinggaApi,
              ),
              onPressed: _sending ? null : _kirim,
              icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded),
              label: const Text('Kirim Laporan ke Admin'),
            ),
          ],
        ),
      ),
    );
  }
}
