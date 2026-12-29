import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../config/app_theme.dart';
import '../models/pangkalan.dart';
import '../services/foto_service.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/peta_widgets.dart';

class PangkalanFormScreen extends StatefulWidget {
  final Pangkalan? pangkalan;
  const PangkalanFormScreen({super.key, this.pangkalan});

  @override
  State<PangkalanFormScreen> createState() => _PangkalanFormScreenState();
}

class _PangkalanFormScreenState extends State<PangkalanFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nama;
  late final TextEditingController _alamat;
  late bool _aktif;
  LatLng? _titik;
  FotoTerpilih? _fotoBaru;
  bool _hapusFoto = false;
  bool _saving = false;

  bool get _edit => widget.pangkalan != null;

  @override
  void initState() {
    super.initState();
    _nama = TextEditingController(text: widget.pangkalan?.namaPangkalan ?? '');
    _alamat = TextEditingController(text: widget.pangkalan?.alamat ?? '');
    _aktif = widget.pangkalan?.statusAktif ?? true;
    _titik = widget.pangkalan?.titik;
  }

  @override
  void dispose() {
    _nama.dispose();
    _alamat.dispose();
    super.dispose();
  }

  Future<void> _aturLokasi() async {
    final hasil = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => PilihLokasiScreen(awal: _titik)),
    );
    if (hasil != null && mounted) setState(() => _titik = hasil);
  }

  Future<void> _pilihFoto() async {
    try {
      final f = await FotoService.pilihDariGaleri();
      if (f != null && mounted) {
        setState(() {
          _fotoBaru = f;
          _hapusFoto = false;
        });
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    }
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    String? pesanFoto;
    try {
      final id = await SupabaseService.instance.simpanPangkalan(
        id: widget.pangkalan?.id,
        nama: _nama.text,
        alamat: _alamat.text,
        aktif: _aktif,
        latitude: _titik?.latitude,
        longitude: _titik?.longitude,
      );

      try {
        final lama = widget.pangkalan?.fotoPath;
        if (_fotoBaru != null) {
          await FotoService.ganti(
              pangkalanId: id, foto: _fotoBaru!, fotoLama: lama);
        } else if (_hapusFoto && lama != null) {
          await FotoService.hapus(pangkalanId: id, fotoLama: lama);
        }
      } catch (e) {
        pesanFoto = friendlyError(e);
      }

      if (!mounted) return;
      if (pesanFoto != null) {
        showSnack(context,
            'Data tersimpan, tetapi foto gagal diunggah: $pesanFoto',
            isError: true);
      }
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _previewFoto() {
    final child = _fotoBaru != null
        ? Image.memory(
            _fotoBaru!.bytes,
            height: 185,
            width: double.infinity,
            fit: BoxFit.cover,
          )
        : PangkalanFoto(
            url: _hapusFoto ? null : widget.pangkalan?.fotoUrl,
            height: 185,
            width: double.infinity,
            radius: 0,
          );

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.latar,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.garisHalus),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _sectionCard({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 19, color: AppTheme.hijauTabung),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.teksUtama,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final adaFoto =
        _fotoBaru != null || (!_hapusFoto && widget.pangkalan?.fotoPath != null);
    return Scaffold(
      appBar: AppBar(title: Text(_edit ? 'Ubah pangkalan' : 'Tambah pangkalan')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionCard(
                  icon: Icons.photo_camera_outlined,
                  title: 'Foto tempat',
                  children: [
                    _previewFoto(),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _saving ? null : _pilihFoto,
                            icon: const Icon(Icons.photo_library_outlined,
                                size: 19),
                            label: Text(adaFoto ? 'Ganti foto' : 'Pilih foto'),
                          ),
                        ),
                        if (adaFoto) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: AppTheme.merahBatal),
                              onPressed: _saving
                                  ? null
                                  : () => setState(() {
                                        _fotoBaru = null;
                                        _hapusFoto = true;
                                      }),
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 19),
                              label: const Text('Hapus'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                _sectionCard(
                  icon: Icons.storefront_outlined,
                  title: 'Informasi pangkalan',
                  children: [
                    TextFormField(
                      controller: _nama,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nama pangkalan',
                        prefixIcon: Icon(Icons.storefront_outlined),
                      ),
                      validator: (v) {
                        final s = (v ?? '').trim();
                        if (s.isEmpty) return 'Nama pangkalan wajib diisi';
                        if (s.length < 3) return 'Minimal 3 karakter';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _alamat,
                      minLines: 2,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Alamat lengkap',
                        prefixIcon: Icon(Icons.place_outlined),
                        alignLabelWithHint: true,
                      ),
                      validator: (v) {
                        if ((v ?? '').trim().length < 5) {
                          return 'Alamat wajib diisi (minimal 5 karakter)';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
                _sectionCard(
                  icon: Icons.map_outlined,
                  title: 'Lokasi di peta',
                  children: [
                    if (_titik != null) ...[
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.garisHalus),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: MiniPeta(titik: _titik!, height: 155),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Lat ${_titik!.latitude.toStringAsFixed(6)}, Lng ${_titik!.longitude.toStringAsFixed(6)}',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppTheme.teksSekunder),
                      ),
                    ] else
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.jinggaLembut,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: AppTheme.jinggaApi.withValues(alpha: 0.25)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline_rounded,
                                size: 18, color: AppTheme.jinggaApi),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Lokasi belum diatur. Pangkalan tanpa lokasi tidak tampil di peta.',
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: AppTheme.jinggaApi),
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
                            onPressed: _saving ? null : _aturLokasi,
                            icon: const Icon(Icons.edit_location_alt_outlined,
                                size: 19),
                            label: Text(
                                _titik == null ? 'Atur lokasi' : 'Ubah lokasi'),
                          ),
                        ),
                        if (_titik != null) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: AppTheme.merahBatal),
                              onPressed: _saving
                                  ? null
                                  : () => setState(() => _titik = null),
                              icon: const Icon(Icons.location_off_outlined,
                                  size: 19),
                              label: const Text('Kosongkan'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                Card(
                  margin: const EdgeInsets.only(bottom: 18),
                  child: SwitchListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    title: const Text(
                      'Pangkalan aktif',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                        'Pangkalan nonaktif tidak muncul bagi pelanggan.'),
                    value: _aktif,
                    onChanged: (v) => setState(() => _aktif = v),
                  ),
                ),
                FilledButton.icon(
                  onPressed: _saving ? null : _simpan,
                  icon: _saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Colors.white))
                      : const Icon(Icons.save_rounded),
                  label: const Text('Simpan pangkalan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
